USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.usp_GetAllUsersWithRoles
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        u.UserId,
        u.Username,
        u.Email,
        u.FullName,
        r.RoleName,
        u.BranchId,
        b.BranchCode,
        b.BranchName,
        u.IsActive,
        u.FailedLoginCount,
        u.LockedUntilUtc,
        u.LastLoginAtUtc,
        ISNULL(m.IsEnabled, 0) AS MfaEnabled,
        u.CreatedAtUtc
    FROM dbo.Users u
    INNER JOIN dbo.Roles r ON u.PrimaryRoleId = r.RoleId
    LEFT JOIN dbo.Branches b ON u.BranchId = b.BranchId
    LEFT JOIN dbo.UserMfa m ON u.UserId = m.UserId
    ORDER BY u.UserId;
END;
GO

