USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.usp_AssignUserRole
    @TargetUserId   INT,
    @RoleName       VARCHAR(50),
    @ActorUserId    INT,
    @StatusCode     INT OUTPUT,
    @StatusMessage  VARCHAR(255) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @RoleId INT = (SELECT RoleId FROM dbo.Roles WHERE RoleName = @RoleName);
    IF @RoleId IS NULL
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Role not found.';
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

        UPDATE dbo.Users SET PrimaryRoleId = @RoleId WHERE UserId = @TargetUserId;

        DELETE FROM dbo.UserRoles WHERE UserId = @TargetUserId;
        INSERT INTO dbo.UserRoles (UserId, RoleId) VALUES (@TargetUserId, @RoleId);

        INSERT INTO dbo.AuditEvents (ActorUserId, ActionCode, EntityType, EntityId, Outcome, DetailsJson)
        VALUES (@ActorUserId, 'ROLE.ASSIGNED', 'User', CAST(@TargetUserId AS VARCHAR(50)), 'Success',
                CONCAT('{"role":"', @RoleName, '"}'));

        COMMIT TRANSACTION;
        SET @StatusCode = 0;
        SET @StatusMessage = 'Role assigned successfully.';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @StatusCode = 2;
        SET @StatusMessage = ERROR_MESSAGE();
    END CATCH
END;
GO

