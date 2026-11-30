USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.usp_DisableMfa
    @TargetUserId   INT,
    @ActorUserId    INT,
    @StatusCode     INT OUTPUT,
    @StatusMessage  VARCHAR(255) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        UPDATE dbo.UserMfa
        SET IsEnabled = 0,
            SecretEncrypted = NULL,
            LastAcceptedTimeStep = 0,
            FailedAttemptCount = 0,
            LockedUntilUtc = NULL,
            UpdatedAtUtc = SYSUTCDATETIME()
        WHERE UserId = @TargetUserId;

        DELETE FROM dbo.MfaRecoveryCodes WHERE UserId = @TargetUserId AND ConsumedAtUtc IS NULL;

        INSERT INTO dbo.AuditEvents (ActorUserId, ActionCode, EntityType, EntityId, Outcome)
        VALUES (@ActorUserId, 'MFA.DISABLED', 'User', CAST(@TargetUserId AS VARCHAR(50)), 'Success');

        COMMIT TRANSACTION;
        SET @StatusCode = 0;
        SET @StatusMessage = 'MFA disabled.';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @StatusCode = 2;
        SET @StatusMessage = ERROR_MESSAGE();
    END CATCH
END;
GO

