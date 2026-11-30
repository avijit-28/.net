USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.usp_UpdateMfaTimeStep
    @UserId    INT,
    @TimeStep  BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    UPDATE dbo.UserMfa
    SET LastAcceptedTimeStep = @TimeStep,
        FailedAttemptCount = 0,
        LockedUntilUtc = NULL,
        UpdatedAtUtc = SYSUTCDATETIME()
    WHERE UserId = @UserId AND LastAcceptedTimeStep < @TimeStep;

    INSERT INTO dbo.AuditEvents (ActorUserId, ActionCode, EntityType, EntityId, Outcome)
    VALUES (@UserId, 'MFA.VERIFIED', 'User', CAST(@UserId AS VARCHAR(50)), 'Success');
END;
GO

