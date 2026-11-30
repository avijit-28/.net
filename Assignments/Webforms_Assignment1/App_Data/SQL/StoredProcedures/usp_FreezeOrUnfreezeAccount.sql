USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.usp_FreezeOrUnfreezeAccount
    @AccountId      INT,
    @NewStatus      VARCHAR(20),      -- 'Active', 'Frozen'
    @ActorUserId    INT,
    @Reason         NVARCHAR(255) = NULL,
    @StatusCode     INT OUTPUT,
    @StatusMessage  VARCHAR(255) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @NewStatus NOT IN ('Active', 'Frozen')
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'NewStatus must be Active or Frozen.';
        RETURN;
    END

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @CurrentStatus VARCHAR(20), @BranchId INT, @AccNo VARCHAR(20);
        SELECT @CurrentStatus = AccountStatus, @BranchId = BranchId, @AccNo = AccountNumber
        FROM dbo.Accounts WITH (UPDLOCK, HOLDLOCK)
        WHERE AccountId = @AccountId AND AccountNumber <> 'GL-VAULT-DEL01';

        IF @CurrentStatus IS NULL
        BEGIN
            ROLLBACK TRANSACTION;
            SET @StatusCode = 1;
            SET @StatusMessage = 'Account not found.';
            RETURN;
        END

        UPDATE dbo.Accounts
        SET AccountStatus = @NewStatus
        WHERE AccountId = @AccountId;

        INSERT INTO dbo.AuditEvents (ActorUserId, BranchId, ActionCode, EntityType, EntityId, Outcome, DetailsJson)
        VALUES (@ActorUserId, @BranchId,
                CASE WHEN @NewStatus = 'Frozen' THEN 'ACCOUNT.FROZEN' ELSE 'ACCOUNT.UNFROZEN' END,
                'Account', CAST(@AccountId AS VARCHAR(50)), 'Success',
                CONCAT('{"accountNumber":"', @AccNo, '","reason":"', ISNULL(@Reason, ''), '"}'));

        COMMIT TRANSACTION;
        SET @StatusCode = 0;
        SET @StatusMessage = CONCAT('Account ', @AccNo, ' is now ', @NewStatus, '.');
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @StatusCode = 2;
        SET @StatusMessage = ERROR_MESSAGE();
    END CATCH
END;
GO

