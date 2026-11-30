USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.usp_ReverseTransaction
    @TransactionId            BIGINT,
    @ActorUserId              INT,
    @Reason                   NVARCHAR(255) = NULL,
    @SourceIp                 VARCHAR(45) = NULL,
    @ReversalTransactionId    BIGINT OUTPUT,
    @StatusCode               INT OUTPUT,
    @StatusMessage            VARCHAR(255) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @ReversalTransactionId = NULL;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @SourceAccountId INT, @TargetAccountId INT, @TxnType VARCHAR(20),
                @Amount DECIMAL(19,4), @Currency VARCHAR(10), @TxnStatus VARCHAR(30),
                @InitiatedBy INT, @BranchId INT, @RefNo VARCHAR(50), @AlreadyReversed BIGINT;

        SELECT @SourceAccountId = SourceAccountId,
               @TargetAccountId = TargetAccountId,
               @TxnType = TxnType,
               @Amount = Amount,
               @Currency = Currency,
               @TxnStatus = TransactionStatus,
               @InitiatedBy = InitiatedByUserId,
               @BranchId = BranchId,
               @RefNo = ReferenceNo,
               @AlreadyReversed = ReversedByTransactionId
        FROM dbo.TransactionHeaders WITH (UPDLOCK, HOLDLOCK)
        WHERE TransactionId = @TransactionId;

        IF @TxnStatus IS NULL
        BEGIN
            ROLLBACK TRANSACTION;
            SET @StatusCode = 1;
            SET @StatusMessage = 'Transaction not found.';
            RETURN;
        END

        IF @TxnStatus <> 'Posted' OR @AlreadyReversed IS NOT NULL
        BEGIN
            ROLLBACK TRANSACTION;
            SET @StatusCode = 1;
            SET @StatusMessage = 'Only Posted, unreversed transactions can be reversed.';
            RETURN;
        END

        IF @InitiatedBy IS NOT NULL AND @InitiatedBy = @ActorUserId
        BEGIN
            ROLLBACK TRANSACTION;
            SET @StatusCode = 1;
            SET @StatusMessage = 'Maker-Checker Violation: Initiator cannot reverse their own transaction.';
            RETURN;
        END

        -- Deterministic ascending AccountId lock
        DECLARE @GlAccountId INT = (SELECT TOP 1 AccountId FROM dbo.Accounts WHERE AccountNumber = 'GL-VAULT-DEL01');
        DECLARE @FirstLockId INT = CASE WHEN @TargetAccountId IS NOT NULL AND @TargetAccountId < @SourceAccountId THEN @TargetAccountId ELSE @SourceAccountId END;
        DECLARE @SecondLockId INT = CASE WHEN @TargetAccountId IS NOT NULL AND @TargetAccountId < @SourceAccountId THEN @SourceAccountId ELSE @TargetAccountId END;
        DECLARE @Dummy INT;

        SELECT @Dummy = AccountId FROM dbo.Accounts WITH (UPDLOCK, HOLDLOCK) WHERE AccountId = @FirstLockId;
        IF @SecondLockId IS NOT NULL AND @SecondLockId <> @FirstLockId
            SELECT @Dummy = AccountId FROM dbo.Accounts WITH (UPDLOCK, HOLDLOCK) WHERE AccountId = @SecondLockId;
        IF @TxnType IN ('Deposit', 'Withdrawal') AND @GlAccountId IS NOT NULL
            SELECT @Dummy = AccountId FROM dbo.Accounts WITH (UPDLOCK, HOLDLOCK) WHERE AccountId = @GlAccountId;

        DECLARE @RevRefNo VARCHAR(50) = CONCAT('REV-', @RefNo);

        INSERT INTO dbo.TransactionHeaders (
            ReferenceNo, BranchId, SourceAccountId, TargetAccountId, TxnType, Amount, Currency,
            TransactionStatus, ApprovalStatus, RiskStatus, InitiatedByUserId, ApprovedByUserId,
            Remarks, CompletedAtUtc
        )
        VALUES (
            @RevRefNo, @BranchId, @SourceAccountId, @TargetAccountId, 'Reversal', @Amount, @Currency,
            'Posted', 'Reversed', 'Normal', @ActorUserId, @ActorUserId,
            COALESCE(@Reason, CONCAT('Reversal of ', @RefNo)), SYSUTCDATETIME()
        );

        SET @ReversalTransactionId = SCOPE_IDENTITY();

        -- Compensating balance updates & inverted ledger entries
        IF @TxnType = 'Deposit'
        BEGIN
            UPDATE dbo.Accounts
            SET Balance = Balance - CAST(@Amount AS DECIMAL(18,2)),
                AvailableBalance = ISNULL(AvailableBalance, Balance) - @Amount
            WHERE AccountId = @SourceAccountId;

            INSERT INTO dbo.LedgerEntries (TransactionId, AccountId, DebitAmount, CreditAmount, EntrySequence)
            VALUES (@ReversalTransactionId, @SourceAccountId, @Amount, 0, 1);

            IF @GlAccountId IS NOT NULL
                INSERT INTO dbo.LedgerEntries (TransactionId, AccountId, DebitAmount, CreditAmount, EntrySequence)
                VALUES (@ReversalTransactionId, @GlAccountId, 0, @Amount, 2);
        END
        ELSE IF @TxnType = 'Withdrawal'
        BEGIN
            UPDATE dbo.Accounts
            SET Balance = Balance + CAST(@Amount AS DECIMAL(18,2)),
                AvailableBalance = ISNULL(AvailableBalance, Balance) + @Amount
            WHERE AccountId = @SourceAccountId;

            IF @GlAccountId IS NOT NULL
                INSERT INTO dbo.LedgerEntries (TransactionId, AccountId, DebitAmount, CreditAmount, EntrySequence)
                VALUES (@ReversalTransactionId, @GlAccountId, @Amount, 0, 1);

            INSERT INTO dbo.LedgerEntries (TransactionId, AccountId, DebitAmount, CreditAmount, EntrySequence)
            VALUES (@ReversalTransactionId, @SourceAccountId, 0, @Amount, 2);
        END
        ELSE IF @TxnType = 'Transfer'
        BEGIN
            UPDATE dbo.Accounts
            SET Balance = Balance + CAST(@Amount AS DECIMAL(18,2)),
                AvailableBalance = ISNULL(AvailableBalance, Balance) + @Amount
            WHERE AccountId = @SourceAccountId;

            UPDATE dbo.Accounts
            SET Balance = Balance - CAST(@Amount AS DECIMAL(18,2)),
                AvailableBalance = ISNULL(AvailableBalance, Balance) - @Amount
            WHERE AccountId = @TargetAccountId;

            INSERT INTO dbo.LedgerEntries (TransactionId, AccountId, DebitAmount, CreditAmount, EntrySequence)
            VALUES (@ReversalTransactionId, @TargetAccountId, @Amount, 0, 1),
                   (@ReversalTransactionId, @SourceAccountId, 0, @Amount, 2);
        END

        UPDATE dbo.TransactionHeaders
        SET TransactionStatus = 'Reversed',
            ApprovalStatus = 'Reversed',
            ReversedByTransactionId = @ReversalTransactionId
        WHERE TransactionId = @TransactionId;

        INSERT INTO dbo.TransactionApprovals (TransactionId, ActorUserId, Decision, Reason)
        VALUES (@TransactionId, @ActorUserId, 'Reverse', @Reason);

        INSERT INTO dbo.AuditEvents (ActorUserId, BranchId, ActionCode, EntityType, EntityId, Outcome, SourceIp, DetailsJson)
        VALUES (@ActorUserId, @BranchId, 'TXN.REVERSED', 'TransactionHeader', CAST(@TransactionId AS VARCHAR(50)),
                'Success', @SourceIp, CONCAT('{"ref":"', @RefNo, '","reversalRef":"', @RevRefNo, '"}'));

        COMMIT TRANSACTION;
        SET @StatusCode = 0;
        SET @StatusMessage = CONCAT('Transaction ', @RefNo, ' reversed via ', @RevRefNo, '.');
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @StatusCode = 2;
        SET @StatusMessage = ERROR_MESSAGE();
    END CATCH
END;
GO

