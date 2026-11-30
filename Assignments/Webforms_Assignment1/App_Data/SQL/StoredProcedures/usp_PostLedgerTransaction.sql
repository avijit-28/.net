USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.usp_PostLedgerTransaction
    @SourceAccountId     INT,
    @TargetAccountId     INT = NULL,
    @TxnType             VARCHAR(20),       -- 'Deposit', 'Withdrawal', 'Transfer'
    @Amount              DECIMAL(19,4),
    @Currency            VARCHAR(10) = 'INR',
    @Remarks             NVARCHAR(255) = NULL,
    @InitiatedByUserId   INT,
    @IdempotencyKey      VARCHAR(100) = NULL,
    @RequestFingerprint  VARCHAR(128) = NULL,
    @SourceIp            VARCHAR(45) = NULL,
    @TransactionId       BIGINT OUTPUT,
    @ReferenceNo         VARCHAR(50) OUTPUT,
    @StatusCode          INT OUTPUT,        -- 0 = Success, 1 = Business Rule Violation, 2 = Error
    @StatusMessage       VARCHAR(255) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @TransactionId = NULL;
    SET @ReferenceNo = '';

    IF @Amount <= 0
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Amount must be strictly greater than zero.';
        RETURN;
    END

    IF @TxnType NOT IN ('Deposit', 'Withdrawal', 'Transfer')
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Invalid transaction type.';
        RETURN;
    END

    IF @TxnType = 'Transfer' AND (@TargetAccountId IS NULL OR @TargetAccountId = @SourceAccountId)
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Transfer requires a valid distinct target account.';
        RETURN;
    END

    -- Idempotency Replay Check
    IF @IdempotencyKey IS NOT NULL AND @InitiatedByUserId IS NOT NULL
    BEGIN
        DECLARE @ExistingTxnId BIGINT, @ExistingRef VARCHAR(50), @ExistingFp VARCHAR(128), @ExistingStatus VARCHAR(30);
        SELECT @ExistingTxnId = TransactionId,
               @ExistingRef = ReferenceNo,
               @ExistingFp = RequestFingerprint,
               @ExistingStatus = TransactionStatus
        FROM dbo.TransactionHeaders
        WHERE InitiatedByUserId = @InitiatedByUserId AND IdempotencyKey = @IdempotencyKey;

        IF @ExistingTxnId IS NOT NULL
        BEGIN
            IF @RequestFingerprint IS NOT NULL AND @ExistingFp IS NOT NULL AND @RequestFingerprint <> @ExistingFp
            BEGIN
                SET @StatusCode = 1;
                SET @StatusMessage = 'Idempotency conflict: key reused with different request parameters.';
                RETURN;
            END

            SET @TransactionId = @ExistingTxnId;
            SET @ReferenceNo = @ExistingRef;
            SET @StatusCode = 0;
            SET @StatusMessage = CONCAT('Idempotent replay: ', @ExistingRef, ' (', @ExistingStatus, ').');
            RETURN;
        END
    END

    DECLARE @GlAccountId INT = (SELECT TOP 1 AccountId FROM dbo.Accounts WHERE AccountNumber = 'GL-VAULT-DEL01');

    BEGIN TRY
        BEGIN TRANSACTION;

        -- Deterministic ascending AccountId locking to prevent deadlocks
        DECLARE @FirstLockId INT, @SecondLockId INT;
        IF @TargetAccountId IS NOT NULL AND @TargetAccountId < @SourceAccountId
        BEGIN
            SET @FirstLockId = @TargetAccountId;
            SET @SecondLockId = @SourceAccountId;
        END
        ELSE
        BEGIN
            SET @FirstLockId = @SourceAccountId;
            SET @SecondLockId = @TargetAccountId;
        END

        DECLARE @LockDummy INT;
        SELECT @LockDummy = AccountId FROM dbo.Accounts WITH (UPDLOCK, HOLDLOCK) WHERE AccountId = @FirstLockId;
        IF @SecondLockId IS NOT NULL AND @SecondLockId <> @FirstLockId
            SELECT @LockDummy = AccountId FROM dbo.Accounts WITH (UPDLOCK, HOLDLOCK) WHERE AccountId = @SecondLockId;
        IF @TxnType IN ('Deposit', 'Withdrawal') AND @GlAccountId IS NOT NULL
            SELECT @LockDummy = AccountId FROM dbo.Accounts WITH (UPDLOCK, HOLDLOCK) WHERE AccountId = @GlAccountId;

        -- Fetch Source Account
        DECLARE @SrcBalance DECIMAL(19,4), @SrcLimit DECIMAL(19,4), @SrcStatus VARCHAR(20), @SrcBranchId INT, @SrcAccNo VARCHAR(20);
        SELECT @SrcBalance = CAST(Balance AS DECIMAL(19,4)),
               @SrcLimit = CAST(DailyWithdrawalLimit AS DECIMAL(19,4)),
               @SrcStatus = AccountStatus,
               @SrcBranchId = BranchId,
               @SrcAccNo = AccountNumber
        FROM dbo.Accounts
        WHERE AccountId = @SourceAccountId;

        IF @SrcStatus IS NULL
        BEGIN
            ROLLBACK TRANSACTION;
            SET @StatusCode = 1;
            SET @StatusMessage = 'Source account not found.';
            RETURN;
        END

        IF @SrcStatus <> 'Active' OR @SrcAccNo = 'GL-VAULT-DEL01'
        BEGIN
            ROLLBACK TRANSACTION;
            SET @StatusCode = 1;
            SET @StatusMessage = CONCAT('Source account is ', @SrcStatus, ' and cannot transact.');
            RETURN;
        END

        -- Fetch Target Account if Transfer
        IF @TxnType = 'Transfer'
        BEGIN
            DECLARE @TgtStatus VARCHAR(20), @TgtAccNo VARCHAR(20);
            SELECT @TgtStatus = AccountStatus, @TgtAccNo = AccountNumber
            FROM dbo.Accounts
            WHERE AccountId = @TargetAccountId;

            IF @TgtStatus IS NULL OR @TgtStatus <> 'Active' OR @TgtAccNo = 'GL-VAULT-DEL01'
            BEGIN
                ROLLBACK TRANSACTION;
                SET @StatusCode = 1;
                SET @StatusMessage = 'Target account is missing or not Active.';
                RETURN;
            END
        END

        -- Balance & Daily Limit checks for Debits
        IF @TxnType IN ('Withdrawal', 'Transfer')
        BEGIN
            DECLARE @TodayUsed DECIMAL(19,4) = 0;
            SELECT @TodayUsed = ISNULL(SUM(Amount), 0)
            FROM dbo.TransactionHeaders
            WHERE SourceAccountId = @SourceAccountId
              AND TxnType IN ('Withdrawal', 'Transfer')
              AND TransactionStatus IN ('Posted', 'PendingApproval')
              AND CAST(CreatedAtUtc AS DATE) = CAST(SYSUTCDATETIME() AS DATE);

            IF (@TodayUsed + @Amount) > @SrcLimit
            BEGIN
                ROLLBACK TRANSACTION;
                SET @StatusCode = 1;
                SET @StatusMessage = 'Daily withdrawal/transfer limit exceeded.';
                RETURN;
            END

            IF @SrcBalance < @Amount
            BEGIN
                ROLLBACK TRANSACTION;
                SET @StatusCode = 1;
                SET @StatusMessage = 'Insufficient balance.';
                RETURN;
            END
        END

        -- High-Value AML / Maker-Checker Threshold (> 50,000)
        DECLARE @IsHighValue BIT = CASE WHEN @Amount > 50000.0000 THEN 1 ELSE 0 END;
        DECLARE @TxnStatus VARCHAR(30) = CASE WHEN @IsHighValue = 1 THEN 'PendingApproval' ELSE 'Posted' END;
        DECLARE @AppStatus VARCHAR(30) = CASE WHEN @IsHighValue = 1 THEN 'Flagged' ELSE 'Posted' END;
        DECLARE @RiskStatus VARCHAR(30) = CASE WHEN @IsHighValue = 1 THEN 'Flagged' ELSE 'Normal' END;

        SET @ReferenceNo = CONCAT('VP-', FORMAT(SYSUTCDATETIME(), 'yyyyMMddHHmmss'), '-', RIGHT(CAST(ABS(CHECKSUM(NEWID())) AS VARCHAR(20)), 4));

        INSERT INTO dbo.TransactionHeaders (
            ReferenceNo, IdempotencyKey, RequestFingerprint, BranchId, SourceAccountId, TargetAccountId,
            TxnType, Amount, Currency, TransactionStatus, ApprovalStatus, RiskStatus,
            InitiatedByUserId, Remarks, CompletedAtUtc
        )
        VALUES (
            @ReferenceNo, @IdempotencyKey, @RequestFingerprint, @SrcBranchId, @SourceAccountId, @TargetAccountId,
            @TxnType, @Amount, @Currency, @TxnStatus, @AppStatus, @RiskStatus,
            @InitiatedByUserId, @Remarks, CASE WHEN @IsHighValue = 0 THEN SYSUTCDATETIME() ELSE NULL END
        );

        SET @TransactionId = SCOPE_IDENTITY();

        IF @IsHighValue = 1
        BEGIN
            INSERT INTO dbo.RiskCases (TransactionId, RiskReason, CaseStatus)
            VALUES (@TransactionId, N'High-value transaction exceeding 50,000 INR requires maker-checker approval.', 'Open');
        END
        ELSE
        BEGIN
            -- Post Double-Entry Ledger & Update Account Balances
            IF @TxnType = 'Deposit'
            BEGIN
                UPDATE dbo.Accounts
                SET Balance = Balance + CAST(@Amount AS DECIMAL(18,2)),
                    AvailableBalance = ISNULL(AvailableBalance, Balance) + @Amount
                WHERE AccountId = @SourceAccountId;

                IF @GlAccountId IS NOT NULL
                    INSERT INTO dbo.LedgerEntries (TransactionId, AccountId, DebitAmount, CreditAmount, EntrySequence)
                    VALUES (@TransactionId, @GlAccountId, @Amount, 0, 1);

                INSERT INTO dbo.LedgerEntries (TransactionId, AccountId, DebitAmount, CreditAmount, EntrySequence)
                VALUES (@TransactionId, @SourceAccountId, 0, @Amount, 2);
            END
            ELSE IF @TxnType = 'Withdrawal'
            BEGIN
                UPDATE dbo.Accounts
                SET Balance = Balance - CAST(@Amount AS DECIMAL(18,2)),
                    AvailableBalance = ISNULL(AvailableBalance, Balance) - @Amount
                WHERE AccountId = @SourceAccountId;

                INSERT INTO dbo.LedgerEntries (TransactionId, AccountId, DebitAmount, CreditAmount, EntrySequence)
                VALUES (@TransactionId, @SourceAccountId, @Amount, 0, 1);

                IF @GlAccountId IS NOT NULL
                    INSERT INTO dbo.LedgerEntries (TransactionId, AccountId, DebitAmount, CreditAmount, EntrySequence)
                    VALUES (@TransactionId, @GlAccountId, 0, @Amount, 2);
            END
            ELSE IF @TxnType = 'Transfer'
            BEGIN
                UPDATE dbo.Accounts
                SET Balance = Balance - CAST(@Amount AS DECIMAL(18,2)),
                    AvailableBalance = ISNULL(AvailableBalance, Balance) - @Amount
                WHERE AccountId = @SourceAccountId;

                UPDATE dbo.Accounts
                SET Balance = Balance + CAST(@Amount AS DECIMAL(18,2)),
                    AvailableBalance = ISNULL(AvailableBalance, Balance) + @Amount
                WHERE AccountId = @TargetAccountId;

                INSERT INTO dbo.LedgerEntries (TransactionId, AccountId, DebitAmount, CreditAmount, EntrySequence)
                VALUES (@TransactionId, @SourceAccountId, @Amount, 0, 1),
                       (@TransactionId, @TargetAccountId, 0, @Amount, 2);
            END
        END

        INSERT INTO dbo.AuditEvents (ActorUserId, BranchId, ActionCode, EntityType, EntityId, Outcome, SourceIp, DetailsJson)
        VALUES (@InitiatedByUserId, @SrcBranchId,
                CASE WHEN @IsHighValue = 1 THEN 'TXN.FLAGGED_FOR_APPROVAL' ELSE 'TXN.POSTED' END,
                'TransactionHeader', CAST(@TransactionId AS VARCHAR(50)), 'Success', @SourceIp,
                CONCAT('{"ref":"', @ReferenceNo, '","type":"', @TxnType, '","amount":', @Amount, '}'));

        COMMIT TRANSACTION;
        SET @StatusCode = 0;
        SET @StatusMessage = CASE WHEN @IsHighValue = 1
                                  THEN CONCAT('Transaction ', @ReferenceNo, ' flagged for Supervisor approval.')
                                  ELSE CONCAT('Transaction ', @ReferenceNo, ' posted successfully.') END;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @StatusCode = 2;
        SET @StatusMessage = ERROR_MESSAGE();
    END CATCH
END;
GO

