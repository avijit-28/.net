USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.usp_RecordMfaFailure
    @UserId          INT,
    @MaxAttempts     INT = 5,
    @LockoutMinutes  INT = 10
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    UPDATE dbo.UserMfa
    SET FailedAttemptCount = FailedAttemptCount + 1,
        LockedUntilUtc = CASE WHEN FailedAttemptCount + 1 >= @MaxAttempts
                              THEN DATEADD(MINUTE, @LockoutMinutes, SYSUTCDATETIME())
                              ELSE LockedUntilUtc END,
        UpdatedAtUtc = SYSUTCDATETIME()
    WHERE UserId = @UserId;

    INSERT INTO dbo.AuditEvents (ActorUserId, ActionCode, EntityType, EntityId, Outcome, ReasonCode)
    VALUES (@UserId, 'MFA.FAILED', 'User', CAST(@UserId AS VARCHAR(50)), 'Failure', 'INVALID_TOTP');
END;
GO

