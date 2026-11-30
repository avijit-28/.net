USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.usp_GetUserMfaState
    @UserId  INT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        m.UserId,
        m.IsEnabled,
        m.SecretEncrypted,
        m.LastAcceptedTimeStep,
        m.EnabledAtUtc,
        m.UpdatedAtUtc,
        m.FailedAttemptCount,
        m.LockedUntilUtc,
        (SELECT TOP 1 ChallengeId FROM dbo.MfaEnrollmentChallenges c
         WHERE c.UserId = m.UserId AND c.ConsumedAtUtc IS NULL AND c.ExpiresAtUtc > SYSUTCDATETIME()
         ORDER BY c.ExpiresAtUtc DESC) AS PendingChallengeId,
        (SELECT TOP 1 SecretEncrypted FROM dbo.MfaEnrollmentChallenges c
         WHERE c.UserId = m.UserId AND c.ConsumedAtUtc IS NULL AND c.ExpiresAtUtc > SYSUTCDATETIME()
         ORDER BY c.ExpiresAtUtc DESC) AS PendingSecretEncrypted
    FROM dbo.UserMfa m
    WHERE m.UserId = @UserId;
END;
GO

