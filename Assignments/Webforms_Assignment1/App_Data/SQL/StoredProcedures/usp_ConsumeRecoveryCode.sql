USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.usp_ConsumeRecoveryCode
    @UserId      INT,
    @CodeHash    VARCHAR(128),
    @IsConsumed  BIT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @IsConsumed = 0;

    DECLARE @RecoveryCodeId BIGINT;
    SELECT TOP 1 @RecoveryCodeId = RecoveryCodeId
    FROM dbo.MfaRecoveryCodes WITH (UPDLOCK, HOLDLOCK)
    WHERE UserId = @UserId AND CodeHash = @CodeHash AND ConsumedAtUtc IS NULL;

    IF @RecoveryCodeId IS NOT NULL
    BEGIN
        UPDATE dbo.MfaRecoveryCodes
        SET ConsumedAtUtc = SYSUTCDATETIME()
        WHERE RecoveryCodeId = @RecoveryCodeId;

        UPDATE dbo.UserMfa
        SET FailedAttemptCount = 0,
            LockedUntilUtc = NULL,
            UpdatedAtUtc = SYSUTCDATETIME()
        WHERE UserId = @UserId;

        INSERT INTO dbo.AuditEvents (ActorUserId, ActionCode, EntityType, EntityId, Outcome)
        VALUES (@UserId, 'MFA.RECOVERY_CODE_USED', 'User', CAST(@UserId AS VARCHAR(50)), 'Success');

        SET @IsConsumed = 1;
    END
END;
GO

