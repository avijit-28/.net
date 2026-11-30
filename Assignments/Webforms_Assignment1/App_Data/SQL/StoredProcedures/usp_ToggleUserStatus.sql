USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.usp_ToggleUserStatus
    @TargetUserId   INT,
    @IsActive       BIT,
    @ActorUserId    INT,
    @StatusCode     INT OUTPUT,
    @StatusMessage  VARCHAR(255) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @TargetUserId = @ActorUserId AND @IsActive = 0
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Administrators cannot disable their own account.';
        RETURN;
    END

    IF NOT EXISTS (SELECT 1 FROM dbo.Users WHERE UserId = @TargetUserId)
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Target user not found.';
        RETURN;
    END

    BEGIN TRY
        BEGIN TRANSACTION;

        UPDATE dbo.Users
        SET IsActive = @IsActive,
            FailedLoginCount = CASE WHEN @IsActive = 1 THEN 0 ELSE FailedLoginCount END,
            LockedUntilUtc = CASE WHEN @IsActive = 1 THEN NULL ELSE LockedUntilUtc END
        WHERE UserId = @TargetUserId;

        INSERT INTO dbo.AuditEvents (ActorUserId, ActionCode, EntityType, EntityId, Outcome)
        VALUES (@ActorUserId, CASE WHEN @IsActive = 1 THEN 'USER.ENABLED' ELSE 'USER.DISABLED' END,
                'User', CAST(@TargetUserId AS VARCHAR(50)), 'Success');

        COMMIT TRANSACTION;
        SET @StatusCode = 0;
        SET @StatusMessage = CASE WHEN @IsActive = 1 THEN 'User enabled.' ELSE 'User disabled.' END;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @StatusCode = 2;
        SET @StatusMessage = ERROR_MESSAGE();
    END CATCH
END;
GO

