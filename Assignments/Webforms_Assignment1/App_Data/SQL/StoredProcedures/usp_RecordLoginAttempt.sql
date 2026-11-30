USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.usp_RecordLoginAttempt
    @UserId          INT,
    @IsSuccess       BIT,
    @MaxAttempts     INT = 5,
    @LockoutMinutes  INT = 15,
    @SourceIp        VARCHAR(45) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF @IsSuccess = 1
        BEGIN
            UPDATE dbo.Users
            SET FailedLoginCount = 0,
                LockedUntilUtc = NULL,
                LastLoginAtUtc = SYSUTCDATETIME()
            WHERE UserId = @UserId;

            INSERT INTO dbo.AuditEvents (ActorUserId, ActionCode, EntityType, EntityId, Outcome, SourceIp)
            VALUES (@UserId, 'AUTH.LOGIN_SUCCESS', 'User', CAST(@UserId AS VARCHAR(50)), 'Success', @SourceIp);
        END
        ELSE
        BEGIN
            DECLARE @NewCount INT;
            UPDATE dbo.Users
            SET FailedLoginCount = FailedLoginCount + 1,
                @NewCount = FailedLoginCount + 1,
                LockedUntilUtc = CASE WHEN FailedLoginCount + 1 >= @MaxAttempts
                                      THEN DATEADD(MINUTE, @LockoutMinutes, SYSUTCDATETIME())
                                      ELSE LockedUntilUtc END
            WHERE UserId = @UserId;

            INSERT INTO dbo.AuditEvents (ActorUserId, ActionCode, EntityType, EntityId, Outcome, ReasonCode, SourceIp)
            VALUES (@UserId,
                    CASE WHEN @NewCount >= @MaxAttempts THEN 'AUTH.ACCOUNT_LOCKED' ELSE 'AUTH.LOGIN_FAILED' END,
                    'User', CAST(@UserId AS VARCHAR(50)), 'Failure', 'INVALID_CREDENTIALS', @SourceIp);
        END

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

