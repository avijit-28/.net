-- =========================================================================================
-- LAB EXAM: Core Branch Teller & Intra-Bank Fund Transfer Ledger (VaultPulse WebForms)
-- SUB: ASP.NET Webform | Marks: 100
-- SCRIPT: Database Schema & Mandatory Stored Procedures
-- =========================================================================================

USE master;
GO

IF NOT EXISTS (SELECT 1 FROM sys.databases WHERE name = 'VaultPulseDB')
BEGIN
    CREATE DATABASE VaultPulseDB;
END
GO

USE VaultPulseDB;
GO

-- -----------------------------------------------------------------------------------------
-- 1. DROP EXISTING CONSTRAINTS & TABLES (Clean idempotent creation)
-- -----------------------------------------------------------------------------------------
IF OBJECT_ID('dbo.Transactions', 'U') IS NOT NULL DROP TABLE dbo.Transactions;
IF OBJECT_ID('dbo.Accounts', 'U') IS NOT NULL DROP TABLE dbo.Accounts;
IF OBJECT_ID('dbo.Customers', 'U') IS NOT NULL DROP TABLE dbo.Customers;
GO

-- -----------------------------------------------------------------------------------------
-- 2. CREATE NORMALIZED TABLES WITH PK, FK, & CHECK CONSTRAINTS
-- -----------------------------------------------------------------------------------------

-- Table 1: Customers
CREATE TABLE dbo.Customers (
    CustomerId INT IDENTITY(101, 1) PRIMARY KEY,
    FullName NVARCHAR(100) NOT NULL,
    PANNumber VARCHAR(10) NOT NULL UNIQUE,
    MobileNo VARCHAR(15) NOT NULL,
    KYCStatus VARCHAR(20) NOT NULL DEFAULT 'Verified' 
        CONSTRAINT CHK_Customers_KYCStatus CHECK (KYCStatus IN ('Verified', 'Pending', 'Rejected')),
    CreatedAt DATETIME NOT NULL DEFAULT GETDATE()
);
GO

-- Table 2: Accounts
CREATE TABLE dbo.Accounts (
    AccountId INT IDENTITY(1, 1) PRIMARY KEY,
    AccountNumber VARCHAR(20) NOT NULL UNIQUE,
    CustomerId INT NOT NULL 
        CONSTRAINT FK_Accounts_Customers FOREIGN KEY REFERENCES dbo.Customers(CustomerId),
    AccountType VARCHAR(20) NOT NULL 
        CONSTRAINT CHK_Accounts_AccountType CHECK (AccountType IN ('Savings', 'Current')),
    Balance DECIMAL(18, 2) NOT NULL DEFAULT 0.00,
    DailyWithdrawalLimit DECIMAL(18, 2) NOT NULL DEFAULT 50000.00,
    AccountStatus VARCHAR(20) NOT NULL DEFAULT 'Active' 
        CONSTRAINT CHK_Accounts_AccountStatus CHECK (AccountStatus IN ('Active', 'Frozen', 'Closed')),
    CONSTRAINT CHK_Accounts_Balance CHECK (Balance >= 0.00)
);
GO

-- Table 3: Transactions (Immutable Ledger)
CREATE TABLE dbo.Transactions (
    TxnId INT IDENTITY(1001, 1) PRIMARY KEY,
    ReferenceNo VARCHAR(50) NOT NULL UNIQUE,
    AccountId INT NOT NULL 
        CONSTRAINT FK_Transactions_SourceAccount FOREIGN KEY REFERENCES dbo.Accounts(AccountId),
    TargetAccountId INT NULL 
        CONSTRAINT FK_Transactions_TargetAccount FOREIGN KEY REFERENCES dbo.Accounts(AccountId),
    TxnType VARCHAR(20) NOT NULL 
        CONSTRAINT CHK_Transactions_TxnType CHECK (TxnType IN ('Deposit', 'Withdrawal', 'Transfer')),
    Amount DECIMAL(18, 2) NOT NULL 
        CONSTRAINT CHK_Transactions_Amount CHECK (Amount > 0.00),
    ClosingBalance DECIMAL(18, 2) NOT NULL,
    TxnDate DATETIME NOT NULL DEFAULT GETDATE(),
    ApprovalStatus VARCHAR(20) NOT NULL DEFAULT 'Posted' 
        CONSTRAINT CHK_Transactions_ApprovalStatus CHECK (ApprovalStatus IN ('Posted', 'Flagged', 'Reversed')),
    Remarks NVARCHAR(255) NULL
);
GO

-- Indexes for performance & quick ledger filtering
CREATE NONCLUSTERED INDEX IX_Transactions_AccountId ON dbo.Transactions(AccountId, TxnDate DESC);
CREATE NONCLUSTERED INDEX IX_Transactions_ReferenceNo ON dbo.Transactions(ReferenceNo);
CREATE NONCLUSTERED INDEX IX_Transactions_ApprovalStatus ON dbo.Transactions(ApprovalStatus);
GO

-- -----------------------------------------------------------------------------------------
-- 3. STORED PROCEDURE 1: usp_ProcessTransaction (Atomic ACID Banking Engine)
-- -----------------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE dbo.usp_ProcessTransaction
    @SourceAccountId INT,
    @TargetAccountId INT = NULL,
    @TxnType VARCHAR(20),       -- 'Deposit', 'Withdrawal', 'Transfer'
    @Amount DECIMAL(18, 2),
    @Remarks NVARCHAR(255) = NULL,
    @ReferenceNo VARCHAR(50) OUTPUT,
    @StatusCode INT OUTPUT,     -- 0 = Success, 1 = Business Rule Violation, 2 = System/Concurrency Error
    @StatusMessage VARCHAR(255) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    
    SET @ReferenceNo = '';

    -- Initial parameter checks
    IF @Amount <= 0.00
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Validation Error: Amount must be strictly greater than zero.';
        RETURN;
    END

    IF @TxnType NOT IN ('Deposit', 'Withdrawal', 'Transfer')
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Validation Error: Invalid transaction type specified.';
        RETURN;
    END

    IF @TxnType = 'Transfer' AND (@TargetAccountId IS NULL OR @TargetAccountId = @SourceAccountId)
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Validation Error: Target account must be selected and cannot be identical to source account.';
        RETURN;
    END

    BEGIN TRY
        BEGIN TRANSACTION;

        -- Step A: Fetch & Lock Source Account using UPDLOCK, HOLDLOCK
        DECLARE @SourceAccType VARCHAR(20),
                @SourceBalance DECIMAL(18, 2),
                @SourceDailyLimit DECIMAL(18, 2),
                @SourceStatus VARCHAR(20),
                @SourceAccNo VARCHAR(20);

        SELECT 
            @SourceAccType = AccountType,
            @SourceBalance = Balance,
            @SourceDailyLimit = DailyWithdrawalLimit,
            @SourceStatus = AccountStatus,
            @SourceAccNo = AccountNumber
        FROM dbo.Accounts WITH (UPDLOCK, HOLDLOCK)
        WHERE AccountId = @SourceAccountId;

        IF @SourceStatus IS NULL
        BEGIN
            SET @StatusCode = 1;
            SET @StatusMessage = 'Source account does not exist.';
            ROLLBACK TRANSACTION;
            RETURN;
        END

        IF @SourceStatus <> 'Active'
        BEGIN
            SET @StatusCode = 1;
            SET @StatusMessage = 'Source account (' + @SourceAccNo + ') is ' + @SourceStatus + '. Operations are blocked.';
            ROLLBACK TRANSACTION;
            RETURN;
        END

        -- Step B: Fetch & Lock Target Account (for Transfers)
        DECLARE @TargetBalance DECIMAL(18, 2),
                @TargetStatus VARCHAR(20),
                @TargetAccNo VARCHAR(20);

        IF @TxnType = 'Transfer'
        BEGIN
            SELECT 
                @TargetBalance = Balance,
                @TargetStatus = AccountStatus,
                @TargetAccNo = AccountNumber
            FROM dbo.Accounts WITH (UPDLOCK, HOLDLOCK)
            WHERE AccountId = @TargetAccountId;

            IF @TargetStatus IS NULL
            BEGIN
                SET @StatusCode = 1;
                SET @StatusMessage = 'Target beneficiary account does not exist.';
                ROLLBACK TRANSACTION;
                RETURN;
            END

            IF @TargetStatus <> 'Active'
            BEGIN
                SET @StatusCode = 1;
                SET @StatusMessage = 'Target account (' + @TargetAccNo + ') is ' + @TargetStatus + '. Transfers are not permitted.';
                ROLLBACK TRANSACTION;
                RETURN;
            END
        END

        -- Step C: Business Rules for Debits (Withdrawal & Transfer)
        IF @TxnType IN ('Withdrawal', 'Transfer')
        BEGIN
            -- 1. Daily Withdrawal Limit Validation
            DECLARE @TodayUtilized DECIMAL(18, 2) = 0.00;
            SELECT @TodayUtilized = ISNULL(SUM(Amount), 0.00)
            FROM dbo.Transactions WITH (NOLOCK)
            WHERE AccountId = @SourceAccountId
              AND TxnType IN ('Withdrawal', 'Transfer')
              AND ApprovalStatus IN ('Posted', 'Flagged')
              AND CAST(TxnDate AS DATE) = CAST(GETDATE() AS DATE);

            IF (@TodayUtilized + @Amount) > @SourceDailyLimit
            BEGIN
                SET @StatusCode = 1;
                SET @StatusMessage = 'Daily Limit Exceeded: Daily limit is ₹' + CONVERT(VARCHAR(20), @SourceDailyLimit, 1) + 
                                     ' (Today utilized: ₹' + CONVERT(VARCHAR(20), @TodayUtilized, 1) + 
                                     ', Attempted: ₹' + CONVERT(VARCHAR(20), @Amount, 1) + ').';
                ROLLBACK TRANSACTION;
                RETURN;
            END

            -- 2. Minimum Balance Validation (₹1,000 for Savings, ₹0 for Current)
            DECLARE @MinRequiredBalance DECIMAL(18, 2) = CASE WHEN @SourceAccType = 'Savings' THEN 1000.00 ELSE 0.00 END;

            IF (@SourceBalance - @Amount) < @MinRequiredBalance
            BEGIN
                SET @StatusCode = 1;
                SET @StatusMessage = 'Insufficient Funds: Current balance is ₹' + CONVERT(VARCHAR(20), @SourceBalance, 1) + 
                                     '. Maintaining minimum balance of ₹' + CONVERT(VARCHAR(20), @MinRequiredBalance, 1) + 
                                     ' is mandatory for ' + @SourceAccType + ' account.';
                ROLLBACK TRANSACTION;
                RETURN;
            END
        END

        -- Step D: Atomic Balance Updates
        DECLARE @NewSourceBalance DECIMAL(18, 2);
        IF @TxnType = 'Deposit'
            SET @NewSourceBalance = @SourceBalance + @Amount;
        ELSE
            SET @NewSourceBalance = @SourceBalance - @Amount;

        UPDATE dbo.Accounts
        SET Balance = @NewSourceBalance
        WHERE AccountId = @SourceAccountId;

        IF @TxnType = 'Transfer'
        BEGIN
            UPDATE dbo.Accounts
            SET Balance = Balance + @Amount
            WHERE AccountId = @TargetAccountId;
        END

        -- Step E: High-Value Transaction Flagging (> ₹50,000)
        DECLARE @ApprovalStatus VARCHAR(20) = 'Posted';
        IF @Amount > 50000.00
        BEGIN
            SET @ApprovalStatus = 'Flagged';
            SET @Remarks = ISNULL(@Remarks + ' | ', '') + 'High-value transaction (> ₹50,000) flagged for supervisor review.';
        END

        -- Step F: Unique Reference Number Generation
        SET @ReferenceNo = 'TXN-' + CONVERT(VARCHAR(8), GETDATE(), 112) + '-' + 
                           RIGHT('00' + CAST(DATEPART(HOUR, GETDATE()) AS VARCHAR(2)), 2) +
                           RIGHT('00' + CAST(DATEPART(MINUTE, GETDATE()) AS VARCHAR(2)), 2) +
                           RIGHT('00' + CAST(DATEPART(SECOND, GETDATE()) AS VARCHAR(2)), 2) + '-' +
                           RIGHT(CAST(ABS(CHECKSUM(NEWID())) AS VARCHAR(10)), 4);

        -- Step G: Ledger Entry Insertion
        INSERT INTO dbo.Transactions (
            ReferenceNo,
            AccountId,
            TargetAccountId,
            TxnType,
            Amount,
            ClosingBalance,
            TxnDate,
            ApprovalStatus,
            Remarks
        )
        VALUES (
            @ReferenceNo,
            @SourceAccountId,
            @TargetAccountId,
            @TxnType,
            @Amount,
            @NewSourceBalance,
            GETDATE(),
            @ApprovalStatus,
            @Remarks
        );

        COMMIT TRANSACTION;

        SET @StatusCode = 0;
        IF @ApprovalStatus = 'Flagged'
            SET @StatusMessage = 'Success: Transaction processed and FLAGGED for supervisor approval (Ref: ' + @ReferenceNo + ').';
        ELSE
            SET @StatusMessage = 'Success: Transaction posted successfully (Ref: ' + @ReferenceNo + '). Closing Balance: ₹' + CONVERT(VARCHAR(20), @NewSourceBalance, 1);

    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        SET @StatusCode = 2;
        SET @StatusMessage = 'Database Error: ' + ERROR_MESSAGE();
    END CATCH
END;
GO

-- -----------------------------------------------------------------------------------------
-- 4. STORED PROCEDURE 2: usp_GetTransactions (Paginated, Sorted & Filtered Ledger)
-- -----------------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE dbo.usp_GetTransactions
    @AccountNumber VARCHAR(20) = NULL,
    @TxnType VARCHAR(20) = NULL,
    @ApprovalStatus VARCHAR(20) = NULL,
    @StartDate DATETIME = NULL,
    @EndDate DATETIME = NULL,
    @ReferenceNo VARCHAR(50) = NULL,
    @SortExpression VARCHAR(50) = 'TxnDate DESC'
AS
BEGIN
    SET NOCOUNT ON;

    SELECT 
        t.TxnId,
        t.ReferenceNo,
        t.AccountId,
        sa.AccountNumber AS SourceAccountNumber,
        c.FullName AS CustomerName,
        t.TargetAccountId,
        ta.AccountNumber AS TargetAccountNumber,
        t.TxnType,
        t.Amount,
        t.ClosingBalance,
        t.TxnDate,
        t.ApprovalStatus,
        ISNULL(t.Remarks, '-') AS Remarks
    FROM dbo.Transactions t
    INNER JOIN dbo.Accounts sa ON t.AccountId = sa.AccountId
    INNER JOIN dbo.Customers c ON sa.CustomerId = c.CustomerId
    LEFT JOIN dbo.Accounts ta ON t.TargetAccountId = ta.AccountId
    WHERE (@AccountNumber IS NULL OR sa.AccountNumber LIKE '%' + @AccountNumber + '%' OR ta.AccountNumber LIKE '%' + @AccountNumber + '%')
      AND (@TxnType IS NULL OR @TxnType = 'All' OR t.TxnType = @TxnType)
      AND (@ApprovalStatus IS NULL OR @ApprovalStatus = 'All' OR t.ApprovalStatus = @ApprovalStatus)
      AND (@StartDate IS NULL OR t.TxnDate >= @StartDate)
      AND (@EndDate IS NULL OR t.TxnDate <= DATEADD(DAY, 1, @EndDate))
      AND (@ReferenceNo IS NULL OR t.ReferenceNo LIKE '%' + @ReferenceNo + '%')
    ORDER BY 
        CASE WHEN @SortExpression = 'TxnDate ASC' THEN t.TxnDate END ASC,
        CASE WHEN @SortExpression = 'TxnDate DESC' OR @SortExpression IS NULL THEN t.TxnDate END DESC,
        CASE WHEN @SortExpression = 'Amount ASC' THEN t.Amount END ASC,
        CASE WHEN @SortExpression = 'Amount DESC' THEN t.Amount END DESC,
        CASE WHEN @SortExpression = 'ReferenceNo ASC' THEN t.ReferenceNo END ASC,
        CASE WHEN @SortExpression = 'ReferenceNo DESC' THEN t.ReferenceNo END DESC;
END;
GO

-- -----------------------------------------------------------------------------------------
-- 5. STORED PROCEDURE 3: usp_UpdateTransactionReview (Supervisor Review & Compensating Reversal)
-- -----------------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE dbo.usp_UpdateTransactionReview
    @TxnId INT,
    @NewApprovalStatus VARCHAR(20), -- 'Posted', 'Reversed', 'Flagged'
    @NewRemarks NVARCHAR(255),
    @StatusCode INT OUTPUT,
    @StatusMessage VARCHAR(255) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @NewApprovalStatus NOT IN ('Posted', 'Reversed', 'Flagged')
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Invalid approval status provided.';
        RETURN;
    END

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @CurrentStatus VARCHAR(20),
                @TxnType VARCHAR(20),
                @Amount DECIMAL(18, 2),
                @SourceAccountId INT,
                @TargetAccountId INT,
                @RefNo VARCHAR(50);

        SELECT 
            @CurrentStatus = ApprovalStatus,
            @TxnType = TxnType,
            @Amount = Amount,
            @SourceAccountId = AccountId,
            @TargetAccountId = TargetAccountId,
            @RefNo = ReferenceNo
        FROM dbo.Transactions WITH (UPDLOCK, HOLDLOCK)
        WHERE TxnId = @TxnId;

        IF @CurrentStatus IS NULL
        BEGIN
            SET @StatusCode = 1;
            SET @StatusMessage = 'Transaction not found in ledger.';
            ROLLBACK TRANSACTION;
            RETURN;
        END

        IF @CurrentStatus = @NewApprovalStatus
        BEGIN
            -- Simple remarks update without status transition
            UPDATE dbo.Transactions
            SET Remarks = @NewRemarks
            WHERE TxnId = @TxnId;

            COMMIT TRANSACTION;
            SET @StatusCode = 0;
            SET @StatusMessage = 'Remarks updated successfully.';
            RETURN;
        END

        -- Compensating Balance Restoration if transitioning to 'Reversed'
        IF @NewApprovalStatus = 'Reversed'
        BEGIN
            IF @CurrentStatus = 'Reversed'
            BEGIN
                SET @StatusCode = 1;
                SET @StatusMessage = 'Transaction is already reversed.';
                ROLLBACK TRANSACTION;
                RETURN;
            END

            -- Reverse Deposit -> Deduct from Source Account
            IF @TxnType = 'Deposit'
            BEGIN
                UPDATE dbo.Accounts
                SET Balance = Balance - @Amount
                WHERE AccountId = @SourceAccountId;
            END
            -- Reverse Withdrawal -> Refund back to Source Account
            ELSE IF @TxnType = 'Withdrawal'
            BEGIN
                UPDATE dbo.Accounts
                SET Balance = Balance + @Amount
                WHERE AccountId = @SourceAccountId;
            END
            -- Reverse Transfer -> Refund Source Account, Deduct Target Account
            ELSE IF @TxnType = 'Transfer'
            BEGIN
                UPDATE dbo.Accounts
                SET Balance = Balance + @Amount
                WHERE AccountId = @SourceAccountId;

                UPDATE dbo.Accounts
                SET Balance = Balance - @Amount
                WHERE AccountId = @TargetAccountId;
            END
        END

        -- Update the ledger row
        UPDATE dbo.Transactions
        SET ApprovalStatus = @NewApprovalStatus,
            Remarks = @NewRemarks
        WHERE TxnId = @TxnId;

        COMMIT TRANSACTION;

        SET @StatusCode = 0;
        SET @StatusMessage = 'Supervisor review applied: Transaction ' + @RefNo + ' updated to ' + @NewApprovalStatus + '.';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        SET @StatusCode = 2;
        SET @StatusMessage = 'Review update error: ' + ERROR_MESSAGE();
    END CATCH
END;
GO

-- -----------------------------------------------------------------------------------------
-- 6. STORED PROCEDURE 4: usp_DeleteOrVoidTransaction (Void Unposted / Block Posted Delete)
-- -----------------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE dbo.usp_DeleteOrVoidTransaction
    @TxnId INT,
    @StatusCode INT OUTPUT,
    @StatusMessage VARCHAR(255) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @ApprovalStatus VARCHAR(20),
            @RefNo VARCHAR(50);

    SELECT 
        @ApprovalStatus = ApprovalStatus,
        @RefNo = ReferenceNo
    FROM dbo.Transactions
    WHERE TxnId = @TxnId;

    IF @ApprovalStatus IS NULL
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Transaction record not found.';
        RETURN;
    END

    -- Business Rule: Financial Audit records that are 'Posted' MUST NEVER be deleted!
    IF @ApprovalStatus = 'Posted'
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Financial Audit Violation: Posted transaction records (' + @RefNo + ') are immutable and cannot be deleted. Use Supervisor Reverse to compensate.';
        RETURN;
    END

    -- If Flagged or Reversed, safely void / delete the entry
    DELETE FROM dbo.Transactions
    WHERE TxnId = @TxnId;

    SET @StatusCode = 0;
    SET @StatusMessage = 'Transaction ' + @RefNo + ' has been safely voided from active ledger.';
END;
GO

-- -----------------------------------------------------------------------------------------
-- 7. STORED PROCEDURE 5: usp_GetBranchSummary (KPI Metric Banner)
-- -----------------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE dbo.usp_GetBranchSummary
AS
BEGIN
    SET NOCOUNT ON;

    SELECT 
        ISNULL(SUM(CASE WHEN TxnType = 'Deposit' AND ApprovalStatus = 'Posted' THEN Amount ELSE 0 END), 0.00) AS TotalDeposits,
        ISNULL(SUM(CASE WHEN TxnType IN ('Withdrawal', 'Transfer') AND ApprovalStatus = 'Posted' THEN Amount ELSE 0 END), 0.00) AS TotalWithdrawals,
        ISNULL(SUM(CASE WHEN ApprovalStatus = 'Flagged' THEN 1 ELSE 0 END), 0) AS FlaggedCount,
        (SELECT COUNT(1) FROM dbo.Accounts WHERE AccountStatus = 'Active') AS ActiveAccountsCount
    FROM dbo.Transactions;
END;
GO

-- -----------------------------------------------------------------------------------------
-- 8. HELPER PROCEDURE: usp_GetAccountsForTeller (Dropdown population with balance info)
-- -----------------------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE dbo.usp_GetAccountsForTeller
AS
BEGIN
    SET NOCOUNT ON;

    SELECT 
        a.AccountId,
        a.AccountNumber,
        a.AccountType,
        a.Balance,
        a.DailyWithdrawalLimit,
        a.AccountStatus,
        c.FullName AS CustomerName,
        c.PANNumber,
        -- Calculate remaining daily limit
        (a.DailyWithdrawalLimit - ISNULL((
            SELECT SUM(t.Amount)
            FROM dbo.Transactions t
            WHERE t.AccountId = a.AccountId
              AND t.TxnType IN ('Withdrawal', 'Transfer')
              AND t.ApprovalStatus IN ('Posted', 'Flagged')
              AND CAST(t.TxnDate AS DATE) = CAST(GETDATE() AS DATE)
        ), 0.00)) AS RemainingDailyLimit
    FROM dbo.Accounts a
    INNER JOIN dbo.Customers c ON a.CustomerId = c.CustomerId
    WHERE a.AccountStatus = 'Active'
    ORDER BY a.AccountNumber;
END;
GO

-- -----------------------------------------------------------------------------------------
-- 9. SEED INITIAL SAMPLE DATA (Customers, Accounts, Baseline Transactions)
-- -----------------------------------------------------------------------------------------

-- Seed Customers
INSERT INTO dbo.Customers (FullName, PANNumber, MobileNo, KYCStatus)
VALUES 
('Rajesh Kumar Sharma', 'ABCPS1234F', '9876543210', 'Verified'),
('Priya Sundaram',       'XYZPS5678K', '9811223344', 'Verified'),
('Amitav Sen Gupta',     'BNMPS9012M', '9822334455', 'Verified'),
('Sunita Mehra',         'QWEPS3456L', '9833445566', 'Pending');

-- Seed Accounts
-- Rajesh (Customer 101): Savings (Balance 45,000) & Current (Balance 1,20,000)
INSERT INTO dbo.Accounts (AccountNumber, CustomerId, AccountType, Balance, DailyWithdrawalLimit, AccountStatus)
VALUES 
('SB-1001-2026', 101, 'Savings', 45000.00, 50000.00, 'Active'),
('CA-2001-2026', 101, 'Current', 120000.00, 200000.00, 'Active');

-- Priya (Customer 102): Savings (Balance 28,500)
INSERT INTO dbo.Accounts (AccountNumber, CustomerId, AccountType, Balance, DailyWithdrawalLimit, AccountStatus)
VALUES 
('SB-1002-2026', 102, 'Savings', 28500.00, 50000.00, 'Active');

-- Amitav (Customer 103): Current (Balance 75,000)
INSERT INTO dbo.Accounts (AccountNumber, CustomerId, AccountType, Balance, DailyWithdrawalLimit, AccountStatus)
VALUES 
('CA-2002-2026', 103, 'Current', 75000.00, 150000.00, 'Active');

-- Sunita (Customer 104): Frozen Account for edge case testing (Balance 10,000)
INSERT INTO dbo.Accounts (AccountNumber, CustomerId, AccountType, Balance, DailyWithdrawalLimit, AccountStatus)
VALUES 
('SB-1003-2026', 104, 'Savings', 10000.00, 25000.00, 'Frozen');

-- Seed Initial Transactions (Audit Ledger)
INSERT INTO dbo.Transactions (ReferenceNo, AccountId, TargetAccountId, TxnType, Amount, ClosingBalance, TxnDate, ApprovalStatus, Remarks)
VALUES 
('TXN-20261130-1001', 1, NULL, 'Deposit', 25000.00, 45000.00, DATEADD(HOUR, -5, GETDATE()), 'Posted', 'Branch Cash Deposit'),
('TXN-20261130-1002', 3, NULL, 'Deposit', 15000.00, 28500.00, DATEADD(HOUR, -4, GETDATE()), 'Posted', 'Cheque Clearance Deposit'),
('TXN-20261130-1003', 1, 3,    'Transfer', 5000.00, 40000.00, DATEADD(HOUR, -3, GETDATE()), 'Posted', 'Intra-Bank Transfer for Vendor Pay'),
('TXN-20261130-1004', 2, NULL, 'Deposit', 75000.00, 120000.00, DATEADD(HOUR, -2, GETDATE()), 'Flagged', 'High-value transaction (> ₹50,000) flagged for supervisor review.'),
('TXN-20261130-1005', 4, NULL, 'Withdrawal', 10000.00, 75000.00, DATEADD(HOUR, -1, GETDATE()), 'Posted', 'ATM Cash Withdrawal');
GO
