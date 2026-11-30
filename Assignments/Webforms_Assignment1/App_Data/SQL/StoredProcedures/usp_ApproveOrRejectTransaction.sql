USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.usp_ApproveOrRejectTransaction
    @TransactionId  BIGINT,
    @ActorUserId    INT,
    @Decision       VARCHAR(20),      -- 'Approve', 'Reject'
    @Reason         NVARCHAR(255) = NULL,
    @SourceIp       VARCHAR(45) = NULL,
    @StatusCode     INT OUTPUT,
    @StatusMessage  VARCHAR(255) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @Decision NOT IN ('Approve', 'Reject')
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Decision must be Approve or Reject.';
        RETURN;
    END

    DECLARE @GlAccountId INT = (SELECT TOP 1 AccountId FROM dbo.Accounts WHERE AccountNumber = 'GL-VAULT-DEL01');

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @SourceAccountId INT, @TargetAccountId INT, @TxnType VARCHAR(20),
                @Amount DECIMAL(19,4), @TxnStatus VARCHAR(30), @InitiatedBy INT,
                @BranchId INT, @RefNo VARCHAR(50);

        SELECT @SourceAccountId = SourceAccountId,
               @TargetAccountId = TargetAccountId,
               @TxnType = TxnType,
               @Amount = Amount,
               @TxnStatus = TransactionStatus,
               @InitiatedBy = InitiatedByUserId,
               @BranchId = BranchId,
               @RefNo = ReferenceNo
        FROM dbo.TransactionHeaders WITH (UPDLOCK, HOLDLOCK)
        WHERE TransactionId = @TransactionId;

        IF @TxnStatus IS NULL
        BEGIN
            ROLLBACK TRANSACTION;
            SET @StatusCode = 1;
            SET @StatusMessage = 'Transaction not found.';
            RETURN;
        END

        IF @TxnStatus <> 'PendingApproval'
        BEGIN
            ROLLBACK TRANSACTION;
            SET @StatusCode = 1;
            SET @StatusMessage = CONCAT('Transaction is already in state: ', @TxnStatus);
            RETURN;
        END

        -- Maker-Checker Enforcement
        IF @InitiatedBy IS NOT NULL AND @InitiatedBy = @ActorUserId
        BEGIN
            ROLLBACK TRANSACTION;
            SET @StatusCode = 1;
            SET @StatusMessage = 'Maker-Checker Violation: Initiator cannot approve or reject their own transaction.';
            RETURN;
        END

        IF @Decision = 'Reject'
        BEGIN
            UPDATE dbo.TransactionHeaders
            SET TransactionStatus = 'Rejected',
                ApprovalStatus = 'Rejected',
                RiskStatus = 'Rejected',
                ApprovedByUserId = @ActorUserId,
                CompletedAtUtc = SYSUTCDATETIME()
            WHERE TransactionId = @TransactionId;

            UPDATE dbo.RiskCases
            SET CaseStatus = 'Rejected',
                AssignedToUserId = @ActorUserId,
                ResolutionNotes = @Reason,
                ResolvedAtUtc = SYSUTCDATETIME()
            WHERE TransactionId = @TransactionId AND CaseStatus = 'Open';
        END
        ELSE
        BEGIN
            -- Deterministic ascending AccountId lock
            DECLARE @FirstLockId INT = CASE WHEN @TargetAccountId IS NOT NULL AND @TargetAccountId < @SourceAccountId THEN @TargetAccountId ELSE @SourceAccountId END;
            DECLARE @SecondLockId INT = CASE WHEN @TargetAccountId IS NOT NULL AND @TargetAccountId < @SourceAccountId THEN @SourceAccountId ELSE @TargetAccountId END;
            DECLARE @Dummy INT;

            SELECT @Dummy = AccountId FROM dbo.Accounts WITH (UPDLOCK, HOLDLOCK) WHERE AccountId = @FirstLockId;
            IF @SecondLockId IS NOT NULL AND @SecondLockId <> @FirstLockId
                SELECT @Dummy = AccountId FROM dbo.Accounts WITH (UPDLOCK, HOLDLOCK) WHERE AccountId = @SecondLockId;
            IF @TxnType IN ('Deposit', 'Withdrawal') AND @GlAccountId IS NOT NULL
                SELECT @Dummy = AccountId FROM dbo.Accounts WITH (UPDLOCK, HOLDLOCK) WHERE AccountId = @GlAccountId;

            DECLARE @SrcBal DECIMAL(19,4), @SrcStat VARCHAR(20);
            SELECT @SrcBal = CAST(Balance AS DECIMAL(19,4)), @SrcStat = AccountStatus
            FROM dbo.Accounts WHERE AccountId = @SourceAccountId;

            IF @SrcStat <> 'Active'
            BEGIN
                ROLLBACK TRANSACTION;
                SET @StatusCode = 1;
                SET @StatusMessage = 'Source account is no longer Active.';
                RETURN;
            END

            IF @TxnType IN ('Withdrawal', 'Transfer') AND @SrcBal < @Amount
            BEGIN
                ROLLBACK TRANSACTION;
                SET @StatusCode = 1;
                SET @StatusMessage = 'Insufficient balance at approval time.';
                RETURN;
            END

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

            UPDATE dbo.TransactionHeaders
            SET TransactionStatus = 'Posted',
                ApprovalStatus = 'Approved',
                RiskStatus = 'Cleared',
                ApprovedByUserId = @ActorUserId,
                CompletedAtUtc = SYSUTCDATETIME()
            WHERE TransactionId = @TransactionId;

            UPDATE dbo.RiskCases
            SET CaseStatus = 'Resolved',
                AssignedToUserId = @ActorUserId,
                ResolutionNotes = @Reason,
                ResolvedAtUtc = SYSUTCDATETIME()
            WHERE TransactionId = @TransactionId AND CaseStatus = 'Open';
        END

        INSERT INTO dbo.TransactionApprovals (TransactionId, ActorUserId, Decision, Reason)
        VALUES (@TransactionId, @ActorUserId, @Decision, @Reason);

        INSERT INTO dbo.AuditEvents (ActorUserId, BranchId, ActionCode, EntityType, EntityId, Outcome, SourceIp, DetailsJson)
        VALUES (@ActorUserId, @BranchId,
                CASE WHEN @Decision = 'Approve' THEN 'TXN.APPROVED' ELSE 'TXN.REJECTED' END,
                'TransactionHeader', CAST(@TransactionId AS VARCHAR(50)), 'Success', @SourceIp,
                CONCAT('{"ref":"', @RefNo, '","decision":"', @Decision, '"}'));

        COMMIT TRANSACTION;
        SET @StatusCode = 0;
        SET @StatusMessage = CONCAT('Transaction ', @RefNo, ' ', LOWER(@Decision), 'd.');
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @StatusCode = 2;
        SET @StatusMessage = ERROR_MESSAGE();
    END CATCH
END;
GO

