USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.usp_SaveRecoveryCodes
    @UserId      INT,
    @CodeHashes  NVARCHAR(MAX) -- Comma-separated SHA-256 hashes
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        DELETE FROM dbo.MfaRecoveryCodes WHERE UserId = @UserId AND ConsumedAtUtc IS NULL;

        INSERT INTO dbo.MfaRecoveryCodes (UserId, CodeHash)
        SELECT @UserId, LTRIM(RTRIM(value))
        FROM STRING_SPLIT(@CodeHashes, ',')
        WHERE LTRIM(RTRIM(value)) <> '';

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

