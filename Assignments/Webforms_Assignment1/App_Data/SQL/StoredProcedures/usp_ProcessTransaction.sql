USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- =============================================================================================================

CREATE OR ALTER PROCEDURE dbo.usp_ProcessTransaction
    @SourceAccountId INT,
    @TargetAccountId INT = NULL,
    @TxnType VARCHAR(20),       -- 'Deposit', 'Withdrawal', 'Transfer'
    @Amount DECIMAL(18, 2),
    @Remarks NVARCHAR(255) = NULL,
    @ReferenceNo VARCHAR(50) OUTPUT,
    @StatusCode INT OUTPUT,     -- 0 = Success, 1 = Business Rule Violation, 2 = Database Error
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


