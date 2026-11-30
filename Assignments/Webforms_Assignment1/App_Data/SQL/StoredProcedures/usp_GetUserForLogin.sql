USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.usp_GetUserForLogin
    @Username  VARCHAR(80)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT TOP 1
        u.UserId,
        u.Username,
        u.Email,
        u.FullName,
        u.PasswordHash,
        u.PasswordSalt,
        u.PrimaryRoleId,
        r.RoleName,
        u.BranchId,
        b.BranchCode,
        b.BranchName,
        u.IsActive,
        u.FailedLoginCount,
        u.LockedUntilUtc,
        u.LastLoginAtUtc,
        u.MustChangePassword,
        ISNULL(m.IsEnabled, 0) AS MfaEnabled
    FROM dbo.Users u
    INNER JOIN dbo.Roles r ON u.PrimaryRoleId = r.RoleId
    LEFT JOIN dbo.Branches b ON u.BranchId = b.BranchId
    LEFT JOIN dbo.UserMfa m ON u.UserId = m.UserId
    WHERE u.Username = @Username OR u.Email = @Username;
END;
GO

