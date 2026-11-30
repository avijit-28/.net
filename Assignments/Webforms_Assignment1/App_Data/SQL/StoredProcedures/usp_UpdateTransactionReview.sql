USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

--====================================================================================================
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

        -- Agar status same hai, to sirf Remarks update karo
        IF @CurrentStatus = @NewApprovalStatus
        BEGIN
            UPDATE dbo.Transactions
            SET Remarks = @NewRemarks
            WHERE TxnId = @TxnId;

            COMMIT TRANSACTION;
            SET @StatusCode = 0;
            SET @StatusMessage = 'Remarks updated successfully.';
            RETURN;
        END

        -- Compensating Balance Restoration agar 'Reversed' kiya gaya:
        IF @NewApprovalStatus = 'Reversed'
        BEGIN
            IF @CurrentStatus = 'Reversed'
            BEGIN
                SET @StatusCode = 1;
                SET @StatusMessage = 'Transaction is already reversed.';
                ROLLBACK TRANSACTION;
                RETURN;
            END

            -- Reverse Deposit -> Account se wapas deduct karo
            IF @TxnType = 'Deposit'
            BEGIN
                UPDATE dbo.Accounts
                SET Balance = Balance - @Amount
                WHERE AccountId = @SourceAccountId;
            END
            -- Reverse Withdrawal -> Account me wapas refund karo
            ELSE IF @TxnType = 'Withdrawal'
            BEGIN
                UPDATE dbo.Accounts
                SET Balance = Balance + @Amount
                WHERE AccountId = @SourceAccountId;
            END
            -- Reverse Transfer -> Source ko refund karo, Target se wapas deduct karo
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

        -- Ledger row update karo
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


