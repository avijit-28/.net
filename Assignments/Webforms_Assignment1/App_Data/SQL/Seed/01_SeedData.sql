USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- Seed Branches
IF NOT EXISTS (SELECT 1 FROM dbo.Branches WHERE BranchCode = 'DEL-01')
    INSERT INTO dbo.Branches (BranchCode, BranchName, City, IsActive) VALUES ('DEL-01', N'Connaught Place Main', N'New Delhi', 1);

IF NOT EXISTS (SELECT 1 FROM dbo.Branches WHERE BranchCode = 'MUM-01')
    INSERT INTO dbo.Branches (BranchCode, BranchName, City, IsActive) VALUES ('MUM-01', N'Nariman Point Corporate', N'Mumbai', 1);
GO

DECLARE @DefaultBranchId INT = (SELECT TOP 1 BranchId FROM dbo.Branches WHERE BranchCode = 'DEL-01');
UPDATE dbo.Customers SET BranchId = @DefaultBranchId WHERE BranchId IS NULL;
UPDATE dbo.Accounts SET BranchId = @DefaultBranchId WHERE BranchId IS NULL;
UPDATE dbo.Accounts SET AvailableBalance = CAST(Balance AS DECIMAL(19,4)) WHERE AvailableBalance IS NULL;
GO

-- Seed Roles
MERGE dbo.Roles AS target
USING (VALUES
    ('Customer',      N'Retail banking customer with self-service read/transfer access'),
    ('Teller',        N'Front-office teller handling branch deposits, withdrawals, transfers'),
    ('Supervisor',    N'Branch supervisor for maker-checker approvals and reversals'),
    ('BranchManager', N'Branch manager overseeing branch operations, freezes, and reports'),
    ('Auditor',       N'Read-only compliance auditor across audit logs and reconciliations'),
    ('SecurityAdmin', N'Security administrator managing users, roles, and MFA policy'),
    ('SystemAdmin',   N'Full system administrator')
) AS src (RoleName, Description)
ON target.RoleName = src.RoleName
WHEN NOT MATCHED THEN
    INSERT (RoleName, Description) VALUES (src.RoleName, src.Description);
GO

-- Seed Permissions
MERGE dbo.Permissions AS target
USING (VALUES
    ('ACCOUNT.READ',          N'Read own or permitted account details'),
    ('ACCOUNT.READ_BRANCH',   N'Read accounts belonging to assigned branch'),
    ('ACCOUNT.CREATE',        N'Create new customer accounts'),
    ('ACCOUNT.FREEZE',        N'Freeze an active account'),
    ('ACCOUNT.UNFREEZE',      N'Unfreeze a frozen account'),
    ('TXN.DEPOSIT.INITIATE',  N'Initiate cash/clearing deposit'),
    ('TXN.WITHDRAW.INITIATE', N'Initiate cash withdrawal'),
    ('TXN.TRANSFER.INITIATE', N'Initiate account-to-account transfer'),
    ('TXN.READ_BRANCH',       N'Read transactions for assigned branch'),
    ('TXN.READ_ALL',          N'Read transactions across all branches'),
    ('TXN.APPROVE',           N'Approve pending/flagged transactions (maker-checker)'),
    ('TXN.REJECT',            N'Reject pending/flagged transactions'),
    ('TXN.REVERSE',           N'Reverse posted transactions with compensating entry'),
    ('TXN.VOID_UNPOSTED',     N'Void unposted/flagged transactions'),
    ('REPORT.BRANCH.READ',    N'Read branch reconciliation and summary reports'),
    ('AUDIT.READ',            N'Read immutable audit event logs'),
    ('USER.CREATE',           N'Create new staff or customer user accounts'),
    ('USER.DISABLE',          N'Enable or disable user accounts'),
    ('ROLE.ASSIGN',           N'Assign roles to users'),
    ('SECURITY.CONFIGURE',    N'Configure security, lockout, and MFA settings')
) AS src (PermissionCode, Description)
ON target.PermissionCode = src.PermissionCode
WHEN NOT MATCHED THEN
    INSERT (PermissionCode, Description) VALUES (src.PermissionCode, src.Description);
GO

-- Seed RolePermissions
;WITH RolePermMap (RoleName, PermissionCode) AS (
    SELECT 'Customer', 'ACCOUNT.READ' UNION ALL
    SELECT 'Customer', 'TXN.TRANSFER.INITIATE' UNION ALL
    SELECT 'Teller', 'ACCOUNT.READ' UNION ALL
    SELECT 'Teller', 'ACCOUNT.READ_BRANCH' UNION ALL
    SELECT 'Teller', 'ACCOUNT.CREATE' UNION ALL
    SELECT 'Teller', 'TXN.DEPOSIT.INITIATE' UNION ALL
    SELECT 'Teller', 'TXN.WITHDRAW.INITIATE' UNION ALL
    SELECT 'Teller', 'TXN.TRANSFER.INITIATE' UNION ALL
    SELECT 'Teller', 'TXN.READ_BRANCH' UNION ALL
    SELECT 'Supervisor', 'ACCOUNT.READ' UNION ALL
    SELECT 'Supervisor', 'ACCOUNT.READ_BRANCH' UNION ALL
    SELECT 'Supervisor', 'ACCOUNT.FREEZE' UNION ALL
    SELECT 'Supervisor', 'ACCOUNT.UNFREEZE' UNION ALL
    SELECT 'Supervisor', 'TXN.READ_BRANCH' UNION ALL
    SELECT 'Supervisor', 'TXN.APPROVE' UNION ALL
    SELECT 'Supervisor', 'TXN.REJECT' UNION ALL
    SELECT 'Supervisor', 'TXN.REVERSE' UNION ALL
    SELECT 'Supervisor', 'TXN.VOID_UNPOSTED' UNION ALL
    SELECT 'Supervisor', 'REPORT.BRANCH.READ' UNION ALL
    SELECT 'BranchManager', 'ACCOUNT.READ' UNION ALL
    SELECT 'BranchManager', 'ACCOUNT.READ_BRANCH' UNION ALL
    SELECT 'BranchManager', 'ACCOUNT.CREATE' UNION ALL
    SELECT 'BranchManager', 'ACCOUNT.FREEZE' UNION ALL
    SELECT 'BranchManager', 'ACCOUNT.UNFREEZE' UNION ALL
    SELECT 'BranchManager', 'TXN.READ_BRANCH' UNION ALL
    SELECT 'BranchManager', 'TXN.APPROVE' UNION ALL
    SELECT 'BranchManager', 'TXN.REJECT' UNION ALL
    SELECT 'BranchManager', 'TXN.REVERSE' UNION ALL
    SELECT 'BranchManager', 'TXN.VOID_UNPOSTED' UNION ALL
    SELECT 'BranchManager', 'REPORT.BRANCH.READ' UNION ALL
    SELECT 'BranchManager', 'AUDIT.READ' UNION ALL
    SELECT 'Auditor', 'ACCOUNT.READ' UNION ALL
    SELECT 'Auditor', 'ACCOUNT.READ_BRANCH' UNION ALL
    SELECT 'Auditor', 'TXN.READ_BRANCH' UNION ALL
    SELECT 'Auditor', 'TXN.READ_ALL' UNION ALL
    SELECT 'Auditor', 'REPORT.BRANCH.READ' UNION ALL
    SELECT 'Auditor', 'AUDIT.READ' UNION ALL
    SELECT 'SecurityAdmin', 'USER.CREATE' UNION ALL
    SELECT 'SecurityAdmin', 'USER.DISABLE' UNION ALL
    SELECT 'SecurityAdmin', 'ROLE.ASSIGN' UNION ALL
    SELECT 'SecurityAdmin', 'SECURITY.CONFIGURE' UNION ALL
    SELECT 'SecurityAdmin', 'AUDIT.READ' UNION ALL
    SELECT 'SystemAdmin', PermissionCode FROM dbo.Permissions
)
INSERT INTO dbo.RolePermissions (RoleId, PermissionId)
SELECT r.RoleId, p.PermissionId
FROM RolePermMap m
INNER JOIN dbo.Roles r ON r.RoleName = m.RoleName
INNER JOIN dbo.Permissions p ON p.PermissionCode = m.PermissionCode
WHERE NOT EXISTS (
    SELECT 1 FROM dbo.RolePermissions rp WHERE rp.RoleId = r.RoleId AND rp.PermissionId = p.PermissionId
);
GO

-- Seed Internal Vault GL Customer & Account
DECLARE @DelBranchId INT = (SELECT BranchId FROM dbo.Branches WHERE BranchCode = 'DEL-01');
IF NOT EXISTS (SELECT 1 FROM dbo.Customers WHERE PANNumber = 'SYSGL0001A')
BEGIN
    IF COLUMNPROPERTY(OBJECT_ID('dbo.Customers'), 'CustomerId', 'IsIdentity') = 1
        INSERT INTO dbo.Customers (FullName, PANNumber, MobileNo, KYCStatus, CreatedAt, BranchId)
        VALUES (N'VaultPulse Internal Cash GL', 'SYSGL0001A', '0000000000', 'Verified', GETDATE(), @DelBranchId);
    ELSE
        INSERT INTO dbo.Customers (CustomerId, FullName, PANNumber, MobileNo, KYCStatus, CreatedAt, BranchId)
        VALUES (999, N'VaultPulse Internal Cash GL', 'SYSGL0001A', '0000000000', 'Verified', GETDATE(), @DelBranchId);
END

DECLARE @GlCustId INT = (SELECT TOP 1 CustomerId FROM dbo.Customers WHERE PANNumber = 'SYSGL0001A');
IF NOT EXISTS (SELECT 1 FROM dbo.Accounts WHERE AccountNumber = 'GL-VAULT-DEL01')
BEGIN
    IF COLUMNPROPERTY(OBJECT_ID('dbo.Accounts'), 'AccountId', 'IsIdentity') = 1
        INSERT INTO dbo.Accounts (AccountNumber, CustomerId, AccountType, Balance, DailyWithdrawalLimit, AccountStatus, BranchId, AvailableBalance)
        VALUES ('GL-VAULT-DEL01', @GlCustId, 'Current', 0.00, 999999999.00, 'Active', @DelBranchId, 0.0000);
    ELSE
        INSERT INTO dbo.Accounts (AccountId, AccountNumber, CustomerId, AccountType, Balance, DailyWithdrawalLimit, AccountStatus, BranchId, AvailableBalance)
        VALUES (999, 'GL-VAULT-DEL01', @GlCustId, 'Current', 0.00, 999999999.00, 'Active', @DelBranchId, 0.0000);
END
GO

-- Seed Demo Users
DECLARE @DelId INT = (SELECT BranchId FROM dbo.Branches WHERE BranchCode = 'DEL-01');
DECLARE @MumId INT = (SELECT BranchId FROM dbo.Branches WHERE BranchCode = 'MUM-01');

;WITH DemoUsers (Username, Email, FullName, RoleName, BranchId) AS (
    SELECT 'teller1',     'teller1@vaultpulse.local',     N'Aarav Sharma (Teller)',         'Teller',        @DelId UNION ALL
    SELECT 'supervisor1', 'supervisor1@vaultpulse.local', N'Priya Verma (Supervisor)',      'Supervisor',    @DelId UNION ALL
    SELECT 'manager1',    'manager1@vaultpulse.local',    N'Rohan Mehta (Branch Manager)',  'BranchManager', @DelId UNION ALL
    SELECT 'auditor1',    'auditor1@vaultpulse.local',    N'Neha Kapoor (Auditor)',         'Auditor',       @DelId UNION ALL
    SELECT 'secadmin1',   'secadmin1@vaultpulse.local',   N'Vikram Nair (Security Admin)',  'SecurityAdmin', @MumId UNION ALL
    SELECT 'customer1',   'customer1@vaultpulse.local',   N'Ananya Iyer (Customer)',        'Customer',      @DelId
)
INSERT INTO dbo.Users (Username, Email, FullName, PasswordHash, PasswordSalt, PrimaryRoleId, BranchId, IsActive, MustChangePassword)
SELECT d.Username, d.Email, d.FullName, 'SEED_PENDING', 'SEED_PENDING', r.RoleId, d.BranchId, 1, 0
FROM DemoUsers d
INNER JOIN dbo.Roles r ON r.RoleName = d.RoleName
WHERE NOT EXISTS (SELECT 1 FROM dbo.Users u WHERE u.Username = d.Username);

INSERT INTO dbo.UserRoles (UserId, RoleId)
SELECT u.UserId, u.PrimaryRoleId
FROM dbo.Users u
WHERE NOT EXISTS (SELECT 1 FROM dbo.UserRoles ur WHERE ur.UserId = u.UserId AND ur.RoleId = u.PrimaryRoleId);

INSERT INTO dbo.UserBranches (UserId, BranchId, IsPrimary)
SELECT u.UserId, u.BranchId, 1
FROM dbo.Users u
WHERE u.BranchId IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM dbo.UserBranches ub WHERE ub.UserId = u.UserId AND ub.BranchId = u.BranchId);

INSERT INTO dbo.UserMfa (UserId, IsEnabled)
SELECT u.UserId, 0
FROM dbo.Users u
WHERE NOT EXISTS (SELECT 1 FROM dbo.UserMfa m WHERE m.UserId = u.UserId);
GO
