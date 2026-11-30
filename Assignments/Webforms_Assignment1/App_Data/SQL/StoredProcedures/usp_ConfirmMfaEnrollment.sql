USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.usp_ConfirmMfaEnrollment
    @UserId        INT,
    @ChallengeId   UNIQUEIDENTIFIER,
    @TimeStep      BIGINT,
    @StatusCode    INT OUTPUT,
    @StatusMessage VARCHAR(255) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @SecretEncrypted NVARCHAR(512), @ExpiresAtUtc DATETIME2(3), @ConsumedAtUtc DATETIME2(3);

    SELECT @SecretEncrypted = SecretEncrypted,
           @ExpiresAtUtc = ExpiresAtUtc,
           @ConsumedAtUtc = ConsumedAtUtc
    FROM dbo.MfaEnrollmentChallenges
    WHERE ChallengeId = @ChallengeId AND UserId = @UserId;

    IF @SecretEncrypted IS NULL OR @ConsumedAtUtc IS NOT NULL OR @ExpiresAtUtc < SYSUTCDATETIME()
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Enrollment challenge is invalid or expired.';
        RETURN;
    END

    BEGIN TRY
        BEGIN TRANSACTION;

        UPDATE dbo.MfaEnrollmentChallenges
        SET ConsumedAtUtc = SYSUTCDATETIME()
        WHERE ChallengeId = @ChallengeId;

        MERGE dbo.UserMfa AS target
        USING (SELECT @UserId AS UserId) AS src
        ON target.UserId = src.UserId
        WHEN MATCHED THEN
            UPDATE SET IsEnabled = 1,
                       SecretEncrypted = @SecretEncrypted,
                       LastAcceptedTimeStep = @TimeStep,
                       EnabledAtUtc = COALESCE(EnabledAtUtc, SYSUTCDATETIME()),
                       UpdatedAtUtc = SYSUTCDATETIME(),
                       FailedAttemptCount = 0,
                       LockedUntilUtc = NULL
        WHEN NOT MATCHED THEN
            INSERT (UserId, IsEnabled, SecretEncrypted, LastAcceptedTimeStep, EnabledAtUtc, UpdatedAtUtc)
            VALUES (@UserId, 1, @SecretEncrypted, @TimeStep, SYSUTCDATETIME(), SYSUTCDATETIME());

        INSERT INTO dbo.AuditEvents (ActorUserId, ActionCode, EntityType, EntityId, Outcome)
        VALUES (@UserId, 'MFA.ENROLLED', 'User', CAST(@UserId AS VARCHAR(50)), 'Success');

        COMMIT TRANSACTION;
        SET @StatusCode = 0;
        SET @StatusMessage = 'MFA enabled successfully.';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @StatusCode = 2;
        SET @StatusMessage = ERROR_MESSAGE();
    END CATCH
END;
GO

