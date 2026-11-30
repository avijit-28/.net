USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- =================================================================================================
-- 7. MFA STORED PROCEDURES
-- =================================================================================================

CREATE OR ALTER PROCEDURE dbo.usp_BeginMfaEnrollment
    @UserId           INT,
    @ChallengeId      UNIQUEIDENTIFIER,
    @SecretEncrypted  NVARCHAR(512),
    @ExpiresAtUtc     DATETIME2(3)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        UPDATE dbo.MfaEnrollmentChallenges
        SET ConsumedAtUtc = SYSUTCDATETIME()
        WHERE UserId = @UserId AND ConsumedAtUtc IS NULL;

        INSERT INTO dbo.MfaEnrollmentChallenges (ChallengeId, UserId, SecretEncrypted, ExpiresAtUtc)
        VALUES (@ChallengeId, @UserId, @SecretEncrypted, @ExpiresAtUtc);

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO


