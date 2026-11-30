USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- =================================================================================================
-- 6. AUTHENTICATION, USER & RBAC STORED PROCEDURES
-- =================================================================================================

CREATE OR ALTER PROCEDURE dbo.usp_RegisterUser
    @Username            VARCHAR(80),
    @Email               VARCHAR(150),
    @FullName            NVARCHAR(120),
    @PasswordHash        VARCHAR(256),
    @PasswordSalt        VARCHAR(128),
    @RoleName            VARCHAR(50),
    @BranchCode          VARCHAR(20) = 'DEL-01',
    @MustChangePassword  BIT = 0,
    @ActorUserId         INT = NULL,
    @NewUserId           INT OUTPUT,
    @StatusCode          INT OUTPUT,
    @StatusMessage       VARCHAR(255) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @NewUserId = NULL;

    DECLARE @RoleId INT = (SELECT RoleId FROM dbo.Roles WHERE RoleName = @RoleName);
    IF @RoleId IS NULL
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Invalid role specified.';
        RETURN;
    END

    DECLARE @BranchId INT = (SELECT BranchId FROM dbo.Branches WHERE BranchCode = @BranchCode AND IsActive = 1);
    IF @BranchId IS NULL
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Invalid or inactive branch code.';
        RETURN;
    END

    IF EXISTS (SELECT 1 FROM dbo.Users WHERE Username = @Username)
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Username already exists.';
        RETURN;
    END

    IF EXISTS (SELECT 1 FROM dbo.Users WHERE Email = @Email)
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Email already exists.';
        RETURN;
    END

    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO dbo.Users (Username, Email, FullName, PasswordHash, PasswordSalt, PrimaryRoleId, BranchId, IsActive, MustChangePassword)
        VALUES (@Username, @Email, @FullName, @PasswordHash, @PasswordSalt, @RoleId, @BranchId, 1, @MustChangePassword);

        SET @NewUserId = SCOPE_IDENTITY();

        INSERT INTO dbo.UserRoles (UserId, RoleId) VALUES (@NewUserId, @RoleId);
        INSERT INTO dbo.UserBranches (UserId, BranchId, IsPrimary) VALUES (@NewUserId, @BranchId, 1);
        INSERT INTO dbo.UserMfa (UserId, IsEnabled) VALUES (@NewUserId, 0);

        INSERT INTO dbo.AuditEvents (ActorUserId, ActorRoleSnapshot, BranchId, ActionCode, EntityType, EntityId, Outcome, DetailsJson)
        VALUES (@ActorUserId, @RoleName, @BranchId, 'USER.CREATED', 'User', CAST(@NewUserId AS VARCHAR(50)), 'Success',
                CONCAT('{"username":"', @Username, '","role":"', @RoleName, '"}'));

        COMMIT TRANSACTION;
        SET @StatusCode = 0;
        SET @StatusMessage = 'User registered successfully.';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @StatusCode = 2;
        SET @StatusMessage = ERROR_MESSAGE();
    END CATCH
END;
GO


