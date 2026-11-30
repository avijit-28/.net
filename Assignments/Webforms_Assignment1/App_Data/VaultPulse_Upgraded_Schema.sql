-- =================================================================================================
-- VaultPulseDB Upgraded Enterprise Schema & Stored Procedures
-- Idempotent migration script for SQL Server
-- =================================================================================================
USE VaultPulseDB;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

-- =================================================================================================
-- 1. CORE SECURITY, BRANCH & RBAC TABLES
-- =================================================================================================

IF OBJECT_ID('dbo.Branches', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.Branches (
        BranchId      INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Branches PRIMARY KEY,
        BranchCode    VARCHAR(20)       NOT NULL CONSTRAINT UQ_Branches_BranchCode UNIQUE,
        BranchName    NVARCHAR(120)     NOT NULL,
        City          NVARCHAR(80)      NOT NULL,
        IsActive      BIT               NOT NULL CONSTRAINT DF_Branches_IsActive DEFAULT (1),
        CreatedAtUtc  DATETIME2(3)      NOT NULL CONSTRAINT DF_Branches_CreatedAtUtc DEFAULT (SYSUTCDATETIME())
    );
END
GO

IF OBJECT_ID('dbo.Roles', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.Roles (
        RoleId       INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Roles PRIMARY KEY,
        RoleName     VARCHAR(50)       NOT NULL CONSTRAINT UQ_Roles_RoleName UNIQUE,
        Description  NVARCHAR(255)     NULL
    );
END
GO

IF OBJECT_ID('dbo.Users', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.Users (
        UserId              INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Users PRIMARY KEY,
        Username            VARCHAR(80)       NOT NULL CONSTRAINT UQ_Users_Username UNIQUE,
        Email               VARCHAR(150)      NOT NULL CONSTRAINT UQ_Users_Email UNIQUE,
        FullName            NVARCHAR(120)     NOT NULL,
        PasswordHash        VARCHAR(256)      NOT NULL,
        PasswordSalt        VARCHAR(128)      NOT NULL,
        PrimaryRoleId       INT               NOT NULL CONSTRAINT FK_Users_Roles FOREIGN KEY REFERENCES dbo.Roles(RoleId),
        BranchId            INT               NULL     CONSTRAINT FK_Users_Branches FOREIGN KEY REFERENCES dbo.Branches(BranchId),
        IsActive            BIT               NOT NULL CONSTRAINT DF_Users_IsActive DEFAULT (1),
        FailedLoginCount    INT               NOT NULL CONSTRAINT DF_Users_FailedLoginCount DEFAULT (0),
        LockedUntilUtc      DATETIME2(3)      NULL,
        LastLoginAtUtc      DATETIME2(3)      NULL,
        MustChangePassword  BIT               NOT NULL CONSTRAINT DF_Users_MustChangePassword DEFAULT (0),
        CreatedAtUtc        DATETIME2(3)      NOT NULL CONSTRAINT DF_Users_CreatedAtUtc DEFAULT (SYSUTCDATETIME())
    );
END
GO

IF OBJECT_ID('dbo.Permissions', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.Permissions (
        PermissionId    INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Permissions PRIMARY KEY,
        PermissionCode  VARCHAR(60)       NOT NULL CONSTRAINT UQ_Permissions_Code UNIQUE,
        Description     NVARCHAR(255)     NULL
    );
END
GO

IF OBJECT_ID('dbo.RolePermissions', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.RolePermissions (
        RoleId        INT NOT NULL CONSTRAINT FK_RolePermissions_Roles FOREIGN KEY REFERENCES dbo.Roles(RoleId),
        PermissionId  INT NOT NULL CONSTRAINT FK_RolePermissions_Permissions FOREIGN KEY REFERENCES dbo.Permissions(PermissionId),
        CONSTRAINT PK_RolePermissions PRIMARY KEY (RoleId, PermissionId)
    );
END
GO

IF OBJECT_ID('dbo.UserRoles', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.UserRoles (
        UserId         INT          NOT NULL CONSTRAINT FK_UserRoles_Users FOREIGN KEY REFERENCES dbo.Users(UserId),
        RoleId         INT          NOT NULL CONSTRAINT FK_UserRoles_Roles FOREIGN KEY REFERENCES dbo.Roles(RoleId),
        AssignedAtUtc  DATETIME2(3) NOT NULL CONSTRAINT DF_UserRoles_AssignedAtUtc DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT PK_UserRoles PRIMARY KEY (UserId, RoleId)
    );
END
GO

IF OBJECT_ID('dbo.UserBranches', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.UserBranches (
        UserId     INT NOT NULL CONSTRAINT FK_UserBranches_Users FOREIGN KEY REFERENCES dbo.Users(UserId),
        BranchId   INT NOT NULL CONSTRAINT FK_UserBranches_Branches FOREIGN KEY REFERENCES dbo.Branches(BranchId),
        IsPrimary  BIT NOT NULL CONSTRAINT DF_UserBranches_IsPrimary DEFAULT (0),
        CONSTRAINT PK_UserBranches PRIMARY KEY (UserId, BranchId)
    );
END
GO

-- =================================================================================================
-- 2. MFA TABLES (TOTP + RECOVERY CODES + ENROLLMENT CHALLENGES)
-- =================================================================================================

IF OBJECT_ID('dbo.UserMfa', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.UserMfa (
        UserId                INT           NOT NULL CONSTRAINT PK_UserMfa PRIMARY KEY
                                            CONSTRAINT FK_UserMfa_Users FOREIGN KEY REFERENCES dbo.Users(UserId),
        IsEnabled             BIT           NOT NULL CONSTRAINT DF_UserMfa_IsEnabled DEFAULT (0),
        SecretEncrypted       NVARCHAR(512) NULL,
        LastAcceptedTimeStep  BIGINT        NOT NULL CONSTRAINT DF_UserMfa_LastTimeStep DEFAULT (0),
        EnabledAtUtc          DATETIME2(3)  NULL,
        UpdatedAtUtc          DATETIME2(3)  NOT NULL CONSTRAINT DF_UserMfa_UpdatedAtUtc DEFAULT (SYSUTCDATETIME()),
        FailedAttemptCount    INT           NOT NULL CONSTRAINT DF_UserMfa_FailedAttemptCount DEFAULT (0),
        LockedUntilUtc        DATETIME2(3)  NULL
    );
END
GO

IF OBJECT_ID('dbo.MfaRecoveryCodes', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.MfaRecoveryCodes (
        RecoveryCodeId  BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_MfaRecoveryCodes PRIMARY KEY,
        UserId          INT                  NOT NULL CONSTRAINT FK_MfaRecoveryCodes_Users FOREIGN KEY REFERENCES dbo.Users(UserId),
        CodeHash        VARCHAR(128)         NOT NULL,
        CreatedAtUtc    DATETIME2(3)         NOT NULL CONSTRAINT DF_MfaRecoveryCodes_CreatedAtUtc DEFAULT (SYSUTCDATETIME()),
        ConsumedAtUtc   DATETIME2(3)         NULL
    );
    CREATE INDEX IX_MfaRecoveryCodes_UserId ON dbo.MfaRecoveryCodes(UserId) INCLUDE (CodeHash, ConsumedAtUtc);
END
GO

IF OBJECT_ID('dbo.MfaEnrollmentChallenges', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.MfaEnrollmentChallenges (
        ChallengeId      UNIQUEIDENTIFIER NOT NULL CONSTRAINT PK_MfaEnrollmentChallenges PRIMARY KEY,
        UserId           INT              NOT NULL CONSTRAINT FK_MfaEnrollmentChallenges_Users FOREIGN KEY REFERENCES dbo.Users(UserId),
        SecretEncrypted  NVARCHAR(512)    NOT NULL,
        ExpiresAtUtc     DATETIME2(3)     NOT NULL,
        ConsumedAtUtc    DATETIME2(3)     NULL
    );
    CREATE INDEX IX_MfaEnrollmentChallenges_UserId ON dbo.MfaEnrollmentChallenges(UserId, ExpiresAtUtc);
END
GO

-- =================================================================================================
-- 3. EXTEND EXISTING CUSTOMERS & ACCOUNTS TABLES SAFELY
-- =================================================================================================

IF COL_LENGTH('dbo.Customers', 'BranchId') IS NULL
BEGIN
    ALTER TABLE dbo.Customers ADD BranchId INT NULL CONSTRAINT FK_Customers_Branches FOREIGN KEY REFERENCES dbo.Branches(BranchId);
END
GO

IF COL_LENGTH('dbo.Customers', 'UserId') IS NULL
BEGIN
    ALTER TABLE dbo.Customers ADD UserId INT NULL CONSTRAINT FK_Customers_Users FOREIGN KEY REFERENCES dbo.Users(UserId);
END
GO

IF COL_LENGTH('dbo.Accounts', 'BranchId') IS NULL
BEGIN
    ALTER TABLE dbo.Accounts ADD BranchId INT NULL CONSTRAINT FK_Accounts_Branches FOREIGN KEY REFERENCES dbo.Branches(BranchId);
END
GO

IF COL_LENGTH('dbo.Accounts', 'AvailableBalance') IS NULL
BEGIN
    ALTER TABLE dbo.Accounts ADD AvailableBalance DECIMAL(19,4) NULL;
END
GO

IF COL_LENGTH('dbo.Accounts', 'RowVersion') IS NULL
BEGIN
    ALTER TABLE dbo.Accounts ADD RowVersion ROWVERSION NOT NULL;
END
GO

-- =================================================================================================
-- 4. DOUBLE-ENTRY LEDGER, APPROVALS, AUDIT & RISK TABLES
-- =================================================================================================

IF OBJECT_ID('dbo.TransactionHeaders', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.TransactionHeaders (
        TransactionId            BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_TransactionHeaders PRIMARY KEY,
        ReferenceNo              VARCHAR(50)          NOT NULL CONSTRAINT UQ_TransactionHeaders_ReferenceNo UNIQUE,
        IdempotencyKey           VARCHAR(100)         NULL,
        RequestFingerprint       VARCHAR(128)         NULL,
        BranchId                 INT                  NULL     CONSTRAINT FK_TransactionHeaders_Branches FOREIGN KEY REFERENCES dbo.Branches(BranchId),
        SourceAccountId          INT                  NOT NULL CONSTRAINT FK_TransactionHeaders_SourceAccount FOREIGN KEY REFERENCES dbo.Accounts(AccountId),
        TargetAccountId          INT                  NULL     CONSTRAINT FK_TransactionHeaders_TargetAccount FOREIGN KEY REFERENCES dbo.Accounts(AccountId),
        TxnType                  VARCHAR(20)          NOT NULL,
        Amount                   DECIMAL(19,4)        NOT NULL,
        Currency                 VARCHAR(10)          NOT NULL CONSTRAINT DF_TransactionHeaders_Currency DEFAULT ('INR'),
        TransactionStatus        VARCHAR(30)          NOT NULL,
        ApprovalStatus           VARCHAR(30)          NOT NULL,
        RiskStatus               VARCHAR(30)          NOT NULL CONSTRAINT DF_TransactionHeaders_RiskStatus DEFAULT ('Normal'),
        InitiatedByUserId        INT                  NULL     CONSTRAINT FK_TransactionHeaders_InitiatedBy FOREIGN KEY REFERENCES dbo.Users(UserId),
        ApprovedByUserId         INT                  NULL     CONSTRAINT FK_TransactionHeaders_ApprovedBy FOREIGN KEY REFERENCES dbo.Users(UserId),
        ReversedByTransactionId  BIGINT               NULL,
        Remarks                  NVARCHAR(255)        NULL,
        CreatedAtUtc             DATETIME2(3)         NOT NULL CONSTRAINT DF_TransactionHeaders_CreatedAtUtc DEFAULT (SYSUTCDATETIME()),
        CompletedAtUtc           DATETIME2(3)         NULL
    );

    CREATE UNIQUE INDEX UX_TransactionHeaders_User_IdempotencyKey
        ON dbo.TransactionHeaders (InitiatedByUserId, IdempotencyKey)
        WHERE IdempotencyKey IS NOT NULL AND InitiatedByUserId IS NOT NULL;

    CREATE INDEX IX_TransactionHeaders_Branch_Created
        ON dbo.TransactionHeaders (BranchId, CreatedAtUtc DESC);
END
GO

IF OBJECT_ID('dbo.LedgerEntries', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.LedgerEntries (
        LedgerEntryId  BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_LedgerEntries PRIMARY KEY,
        TransactionId  BIGINT               NOT NULL CONSTRAINT FK_LedgerEntries_TransactionHeaders FOREIGN KEY REFERENCES dbo.TransactionHeaders(TransactionId),
        AccountId      INT                  NOT NULL CONSTRAINT FK_LedgerEntries_Accounts FOREIGN KEY REFERENCES dbo.Accounts(AccountId),
        DebitAmount    DECIMAL(19,4)        NOT NULL CONSTRAINT DF_LedgerEntries_Debit DEFAULT (0.0000),
        CreditAmount   DECIMAL(19,4)        NOT NULL CONSTRAINT DF_LedgerEntries_Credit DEFAULT (0.0000),
        EntrySequence  INT                  NOT NULL,
        CreatedAtUtc   DATETIME2(3)         NOT NULL CONSTRAINT DF_LedgerEntries_CreatedAtUtc DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT CK_LedgerEntries_NonNegative CHECK (DebitAmount >= 0 AND CreditAmount >= 0)
    );
    CREATE INDEX IX_LedgerEntries_TransactionId ON dbo.LedgerEntries(TransactionId);
    CREATE INDEX IX_LedgerEntries_AccountId ON dbo.LedgerEntries(AccountId);
END
GO

IF OBJECT_ID('dbo.TransactionApprovals', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.TransactionApprovals (
        ApprovalId     BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_TransactionApprovals PRIMARY KEY,
        TransactionId  BIGINT               NOT NULL CONSTRAINT FK_TransactionApprovals_TransactionHeaders FOREIGN KEY REFERENCES dbo.TransactionHeaders(TransactionId),
        ActorUserId    INT                  NOT NULL CONSTRAINT FK_TransactionApprovals_Users FOREIGN KEY REFERENCES dbo.Users(UserId),
        Decision       VARCHAR(20)          NOT NULL,
        Reason         NVARCHAR(255)        NULL,
        DecidedAtUtc   DATETIME2(3)         NOT NULL CONSTRAINT DF_TransactionApprovals_DecidedAtUtc DEFAULT (SYSUTCDATETIME())
    );
END
GO

IF OBJECT_ID('dbo.AuditEvents', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.AuditEvents (
        AuditEventId       BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_AuditEvents PRIMARY KEY,
        OccurredAtUtc      DATETIME2(3)         NOT NULL CONSTRAINT DF_AuditEvents_OccurredAtUtc DEFAULT (SYSUTCDATETIME()),
        ActorUserId        INT                  NULL,
        ActorRoleSnapshot  VARCHAR(100)         NULL,
        BranchId           INT                  NULL,
        ActionCode         VARCHAR(60)          NOT NULL,
        EntityType         VARCHAR(50)          NOT NULL,
        EntityId           VARCHAR(50)          NULL,
        CorrelationId      VARCHAR(64)          NULL,
        Outcome            VARCHAR(20)          NOT NULL,
        ReasonCode         VARCHAR(100)         NULL,
        SourceIp           VARCHAR(45)          NULL,
        DetailsJson        NVARCHAR(MAX)        NULL
    );
    CREATE INDEX IX_AuditEvents_OccurredAtUtc ON dbo.AuditEvents(OccurredAtUtc DESC);
    CREATE INDEX IX_AuditEvents_ActionCode ON dbo.AuditEvents(ActionCode, OccurredAtUtc DESC);
END
GO

IF OBJECT_ID('dbo.RiskCases', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.RiskCases (
        RiskCaseId        BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_RiskCases PRIMARY KEY,
        TransactionId     BIGINT               NOT NULL CONSTRAINT FK_RiskCases_TransactionHeaders FOREIGN KEY REFERENCES dbo.TransactionHeaders(TransactionId),
        RiskReason        NVARCHAR(255)        NOT NULL,
        CaseStatus        VARCHAR(30)          NOT NULL CONSTRAINT DF_RiskCases_CaseStatus DEFAULT ('Open'),
        AssignedToUserId  INT                  NULL     CONSTRAINT FK_RiskCases_AssignedTo FOREIGN KEY REFERENCES dbo.Users(UserId),
        ResolutionNotes   NVARCHAR(500)        NULL,
        CreatedAtUtc      DATETIME2(3)         NOT NULL CONSTRAINT DF_RiskCases_CreatedAtUtc DEFAULT (SYSUTCDATETIME()),
        ResolvedAtUtc     DATETIME2(3)         NULL
    );
    CREATE INDEX IX_RiskCases_TransactionId ON dbo.RiskCases(TransactionId);
END
GO

-- =================================================================================================
-- 5. SEED BRANCHES, ROLES, PERMISSIONS, ROLE-PERMISSION MAPPINGS, SYSTEM GL & DEMO USERS
-- =================================================================================================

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
    -- Customer
    SELECT 'Customer', 'ACCOUNT.READ' UNION ALL
    SELECT 'Customer', 'TXN.TRANSFER.INITIATE' UNION ALL
    -- Teller
    SELECT 'Teller', 'ACCOUNT.READ' UNION ALL
    SELECT 'Teller', 'ACCOUNT.READ_BRANCH' UNION ALL
    SELECT 'Teller', 'ACCOUNT.CREATE' UNION ALL
    SELECT 'Teller', 'TXN.DEPOSIT.INITIATE' UNION ALL
    SELECT 'Teller', 'TXN.WITHDRAW.INITIATE' UNION ALL
    SELECT 'Teller', 'TXN.TRANSFER.INITIATE' UNION ALL
    SELECT 'Teller', 'TXN.READ_BRANCH' UNION ALL
    -- Supervisor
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
    -- BranchManager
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
    -- Auditor
    SELECT 'Auditor', 'ACCOUNT.READ' UNION ALL
    SELECT 'Auditor', 'ACCOUNT.READ_BRANCH' UNION ALL
    SELECT 'Auditor', 'TXN.READ_BRANCH' UNION ALL
    SELECT 'Auditor', 'TXN.READ_ALL' UNION ALL
    SELECT 'Auditor', 'REPORT.BRANCH.READ' UNION ALL
    SELECT 'Auditor', 'AUDIT.READ' UNION ALL
    -- SecurityAdmin
    SELECT 'SecurityAdmin', 'USER.CREATE' UNION ALL
    SELECT 'SecurityAdmin', 'USER.DISABLE' UNION ALL
    SELECT 'SecurityAdmin', 'ROLE.ASSIGN' UNION ALL
    SELECT 'SecurityAdmin', 'SECURITY.CONFIGURE' UNION ALL
    SELECT 'SecurityAdmin', 'AUDIT.READ' UNION ALL
    -- SystemAdmin (all permissions)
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

-- Seed Internal Vault GL Customer & Account for strict balanced double-entry on Deposits/Withdrawals
DECLARE @DelBranchId INT = (SELECT BranchId FROM dbo.Branches WHERE BranchCode = 'DEL-01');
IF NOT EXISTS (SELECT 1 FROM dbo.Customers WHERE PANNumber = 'SYSGL0001A')
BEGIN
    -- Check if CustomerId is IDENTITY or manual
    IF COLUMNPROPERTY(OBJECT_ID('dbo.Customers'), 'CustomerId', 'IsIdentity') = 1
    BEGIN
        INSERT INTO dbo.Customers (FullName, PANNumber, MobileNo, KYCStatus, CreatedAt, BranchId)
        VALUES (N'VaultPulse Internal Cash GL', 'SYSGL0001A', '0000000000', 'Verified', GETDATE(), @DelBranchId);
    END
    ELSE
    BEGIN
        INSERT INTO dbo.Customers (CustomerId, FullName, PANNumber, MobileNo, KYCStatus, CreatedAt, BranchId)
        VALUES (999, N'VaultPulse Internal Cash GL', 'SYSGL0001A', '0000000000', 'Verified', GETDATE(), @DelBranchId);
    END
END

DECLARE @GlCustId INT = (SELECT TOP 1 CustomerId FROM dbo.Customers WHERE PANNumber = 'SYSGL0001A');
IF NOT EXISTS (SELECT 1 FROM dbo.Accounts WHERE AccountNumber = 'GL-VAULT-DEL01')
BEGIN
    IF COLUMNPROPERTY(OBJECT_ID('dbo.Accounts'), 'AccountId', 'IsIdentity') = 1
    BEGIN
        INSERT INTO dbo.Accounts (AccountNumber, CustomerId, AccountType, Balance, DailyWithdrawalLimit, AccountStatus, BranchId, AvailableBalance)
        VALUES ('GL-VAULT-DEL01', @GlCustId, 'Current', 0.00, 999999999.00, 'Active', @DelBranchId, 0.0000);
    END
    ELSE
    BEGIN
        INSERT INTO dbo.Accounts (AccountId, AccountNumber, CustomerId, AccountType, Balance, DailyWithdrawalLimit, AccountStatus, BranchId, AvailableBalance)
        VALUES (999, 'GL-VAULT-DEL01', @GlCustId, 'Current', 0.00, 999999999.00, 'Active', @DelBranchId, 0.0000);
    END
END
GO

-- Seed Demo Users (placeholder PasswordHash/Salt; @backend-auth / app startup or usp_RegisterUser can set real PBKDF2 hashes)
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

CREATE OR ALTER PROCEDURE dbo.usp_GetUserPermissions
    @UserId  INT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT DISTINCT p.PermissionCode
    FROM dbo.UserRoles ur
    INNER JOIN dbo.RolePermissions rp ON ur.RoleId = rp.RoleId
    INNER JOIN dbo.Permissions p ON rp.PermissionId = p.PermissionId
    WHERE ur.UserId = @UserId
    ORDER BY p.PermissionCode;
END;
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

CREATE OR ALTER PROCEDURE dbo.usp_GetUserMfaState
    @UserId  INT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        m.UserId,
        m.IsEnabled,
        m.SecretEncrypted,
        m.LastAcceptedTimeStep,
        m.EnabledAtUtc,
        m.UpdatedAtUtc,
        m.FailedAttemptCount,
        m.LockedUntilUtc,
        (SELECT TOP 1 ChallengeId FROM dbo.MfaEnrollmentChallenges c
         WHERE c.UserId = m.UserId AND c.ConsumedAtUtc IS NULL AND c.ExpiresAtUtc > SYSUTCDATETIME()
         ORDER BY c.ExpiresAtUtc DESC) AS PendingChallengeId,
        (SELECT TOP 1 SecretEncrypted FROM dbo.MfaEnrollmentChallenges c
         WHERE c.UserId = m.UserId AND c.ConsumedAtUtc IS NULL AND c.ExpiresAtUtc > SYSUTCDATETIME()
         ORDER BY c.ExpiresAtUtc DESC) AS PendingSecretEncrypted
    FROM dbo.UserMfa m
    WHERE m.UserId = @UserId;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_UpdateMfaTimeStep
    @UserId    INT,
    @TimeStep  BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    UPDATE dbo.UserMfa
    SET LastAcceptedTimeStep = @TimeStep,
        FailedAttemptCount = 0,
        LockedUntilUtc = NULL,
        UpdatedAtUtc = SYSUTCDATETIME()
    WHERE UserId = @UserId AND LastAcceptedTimeStep < @TimeStep;

    INSERT INTO dbo.AuditEvents (ActorUserId, ActionCode, EntityType, EntityId, Outcome)
    VALUES (@UserId, 'MFA.VERIFIED', 'User', CAST(@UserId AS VARCHAR(50)), 'Success');
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_RecordMfaFailure
    @UserId          INT,
    @MaxAttempts     INT = 5,
    @LockoutMinutes  INT = 10
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    UPDATE dbo.UserMfa
    SET FailedAttemptCount = FailedAttemptCount + 1,
        LockedUntilUtc = CASE WHEN FailedAttemptCount + 1 >= @MaxAttempts
                              THEN DATEADD(MINUTE, @LockoutMinutes, SYSUTCDATETIME())
                              ELSE LockedUntilUtc END,
        UpdatedAtUtc = SYSUTCDATETIME()
    WHERE UserId = @UserId;

    INSERT INTO dbo.AuditEvents (ActorUserId, ActionCode, EntityType, EntityId, Outcome, ReasonCode)
    VALUES (@UserId, 'MFA.FAILED', 'User', CAST(@UserId AS VARCHAR(50)), 'Failure', 'INVALID_TOTP');
END;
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

CREATE OR ALTER PROCEDURE dbo.usp_ConsumeRecoveryCode
    @UserId      INT,
    @CodeHash    VARCHAR(128),
    @IsConsumed  BIT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @IsConsumed = 0;

    DECLARE @RecoveryCodeId BIGINT;
    SELECT TOP 1 @RecoveryCodeId = RecoveryCodeId
    FROM dbo.MfaRecoveryCodes WITH (UPDLOCK, HOLDLOCK)
    WHERE UserId = @UserId AND CodeHash = @CodeHash AND ConsumedAtUtc IS NULL;

    IF @RecoveryCodeId IS NOT NULL
    BEGIN
        UPDATE dbo.MfaRecoveryCodes
        SET ConsumedAtUtc = SYSUTCDATETIME()
        WHERE RecoveryCodeId = @RecoveryCodeId;

        UPDATE dbo.UserMfa
        SET FailedAttemptCount = 0,
            LockedUntilUtc = NULL,
            UpdatedAtUtc = SYSUTCDATETIME()
        WHERE UserId = @UserId;

        INSERT INTO dbo.AuditEvents (ActorUserId, ActionCode, EntityType, EntityId, Outcome)
        VALUES (@UserId, 'MFA.RECOVERY_CODE_USED', 'User', CAST(@UserId AS VARCHAR(50)), 'Success');

        SET @IsConsumed = 1;
    END
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_DisableMfa
    @TargetUserId   INT,
    @ActorUserId    INT,
    @StatusCode     INT OUTPUT,
    @StatusMessage  VARCHAR(255) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        UPDATE dbo.UserMfa
        SET IsEnabled = 0,
            SecretEncrypted = NULL,
            LastAcceptedTimeStep = 0,
            FailedAttemptCount = 0,
            LockedUntilUtc = NULL,
            UpdatedAtUtc = SYSUTCDATETIME()
        WHERE UserId = @TargetUserId;

        DELETE FROM dbo.MfaRecoveryCodes WHERE UserId = @TargetUserId AND ConsumedAtUtc IS NULL;

        INSERT INTO dbo.AuditEvents (ActorUserId, ActionCode, EntityType, EntityId, Outcome)
        VALUES (@ActorUserId, 'MFA.DISABLED', 'User', CAST(@TargetUserId AS VARCHAR(50)), 'Success');

        COMMIT TRANSACTION;
        SET @StatusCode = 0;
        SET @StatusMessage = 'MFA disabled.';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @StatusCode = 2;
        SET @StatusMessage = ERROR_MESSAGE();
    END CATCH
END;
GO

-- =================================================================================================
-- 8. DOUBLE-ENTRY LEDGER, APPROVAL, AUDIT & ACCOUNT STORED PROCEDURES
-- =================================================================================================

CREATE OR ALTER PROCEDURE dbo.usp_LogAuditEvent
    @ActorUserId        INT = NULL,
    @ActorRoleSnapshot  VARCHAR(100) = NULL,
    @BranchId           INT = NULL,
    @ActionCode         VARCHAR(60),
    @EntityType         VARCHAR(50),
    @EntityId           VARCHAR(50) = NULL,
    @CorrelationId      VARCHAR(64) = NULL,
    @Outcome            VARCHAR(20),
    @ReasonCode         VARCHAR(100) = NULL,
    @SourceIp           VARCHAR(45) = NULL,
    @DetailsJson        NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO dbo.AuditEvents (
        ActorUserId, ActorRoleSnapshot, BranchId, ActionCode, EntityType,
        EntityId, CorrelationId, Outcome, ReasonCode, SourceIp, DetailsJson
    )
    VALUES (
        @ActorUserId, @ActorRoleSnapshot, @BranchId, @ActionCode, @EntityType,
        @EntityId, @CorrelationId, @Outcome, @ReasonCode, @SourceIp, @DetailsJson
    );
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_PostLedgerTransaction
    @SourceAccountId     INT,
    @TargetAccountId     INT = NULL,
    @TxnType             VARCHAR(20),       -- 'Deposit', 'Withdrawal', 'Transfer'
    @Amount              DECIMAL(19,4),
    @Currency            VARCHAR(10) = 'INR',
    @Remarks             NVARCHAR(255) = NULL,
    @InitiatedByUserId   INT,
    @IdempotencyKey      VARCHAR(100) = NULL,
    @RequestFingerprint  VARCHAR(128) = NULL,
    @SourceIp            VARCHAR(45) = NULL,
    @TransactionId       BIGINT OUTPUT,
    @ReferenceNo         VARCHAR(50) OUTPUT,
    @StatusCode          INT OUTPUT,        -- 0 = Success, 1 = Business Rule Violation, 2 = Error
    @StatusMessage       VARCHAR(255) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @TransactionId = NULL;
    SET @ReferenceNo = '';

    IF @Amount <= 0
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Amount must be strictly greater than zero.';
        RETURN;
    END

    IF @TxnType NOT IN ('Deposit', 'Withdrawal', 'Transfer')
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Invalid transaction type.';
        RETURN;
    END

    IF @TxnType = 'Transfer' AND (@TargetAccountId IS NULL OR @TargetAccountId = @SourceAccountId)
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Transfer requires a valid distinct target account.';
        RETURN;
    END

    -- Idempotency Replay Check
    IF @IdempotencyKey IS NOT NULL AND @InitiatedByUserId IS NOT NULL
    BEGIN
        DECLARE @ExistingTxnId BIGINT, @ExistingRef VARCHAR(50), @ExistingFp VARCHAR(128), @ExistingStatus VARCHAR(30);
        SELECT @ExistingTxnId = TransactionId,
               @ExistingRef = ReferenceNo,
               @ExistingFp = RequestFingerprint,
               @ExistingStatus = TransactionStatus
        FROM dbo.TransactionHeaders
        WHERE InitiatedByUserId = @InitiatedByUserId AND IdempotencyKey = @IdempotencyKey;

        IF @ExistingTxnId IS NOT NULL
        BEGIN
            IF @RequestFingerprint IS NOT NULL AND @ExistingFp IS NOT NULL AND @RequestFingerprint <> @ExistingFp
            BEGIN
                SET @StatusCode = 1;
                SET @StatusMessage = 'Idempotency conflict: key reused with different request parameters.';
                RETURN;
            END

            SET @TransactionId = @ExistingTxnId;
            SET @ReferenceNo = @ExistingRef;
            SET @StatusCode = 0;
            SET @StatusMessage = CONCAT('Idempotent replay: ', @ExistingRef, ' (', @ExistingStatus, ').');
            RETURN;
        END
    END

    DECLARE @GlAccountId INT = (SELECT TOP 1 AccountId FROM dbo.Accounts WHERE AccountNumber = 'GL-VAULT-DEL01');

    BEGIN TRY
        BEGIN TRANSACTION;

        -- Deterministic ascending AccountId locking to prevent deadlocks
        DECLARE @FirstLockId INT, @SecondLockId INT;
        IF @TargetAccountId IS NOT NULL AND @TargetAccountId < @SourceAccountId
        BEGIN
            SET @FirstLockId = @TargetAccountId;
            SET @SecondLockId = @SourceAccountId;
        END
        ELSE
        BEGIN
            SET @FirstLockId = @SourceAccountId;
            SET @SecondLockId = @TargetAccountId;
        END

        DECLARE @LockDummy INT;
        SELECT @LockDummy = AccountId FROM dbo.Accounts WITH (UPDLOCK, HOLDLOCK) WHERE AccountId = @FirstLockId;
        IF @SecondLockId IS NOT NULL AND @SecondLockId <> @FirstLockId
            SELECT @LockDummy = AccountId FROM dbo.Accounts WITH (UPDLOCK, HOLDLOCK) WHERE AccountId = @SecondLockId;
        IF @TxnType IN ('Deposit', 'Withdrawal') AND @GlAccountId IS NOT NULL
            SELECT @LockDummy = AccountId FROM dbo.Accounts WITH (UPDLOCK, HOLDLOCK) WHERE AccountId = @GlAccountId;

        -- Fetch Source Account
        DECLARE @SrcBalance DECIMAL(19,4), @SrcLimit DECIMAL(19,4), @SrcStatus VARCHAR(20), @SrcBranchId INT, @SrcAccNo VARCHAR(20);
        SELECT @SrcBalance = CAST(Balance AS DECIMAL(19,4)),
               @SrcLimit = CAST(DailyWithdrawalLimit AS DECIMAL(19,4)),
               @SrcStatus = AccountStatus,
               @SrcBranchId = BranchId,
               @SrcAccNo = AccountNumber
        FROM dbo.Accounts
        WHERE AccountId = @SourceAccountId;

        IF @SrcStatus IS NULL
        BEGIN
            ROLLBACK TRANSACTION;
            SET @StatusCode = 1;
            SET @StatusMessage = 'Source account not found.';
            RETURN;
        END

        IF @SrcStatus <> 'Active' OR @SrcAccNo = 'GL-VAULT-DEL01'
        BEGIN
            ROLLBACK TRANSACTION;
            SET @StatusCode = 1;
            SET @StatusMessage = CONCAT('Source account is ', @SrcStatus, ' and cannot transact.');
            RETURN;
        END

        -- Fetch Target Account if Transfer
        IF @TxnType = 'Transfer'
        BEGIN
            DECLARE @TgtStatus VARCHAR(20), @TgtAccNo VARCHAR(20);
            SELECT @TgtStatus = AccountStatus, @TgtAccNo = AccountNumber
            FROM dbo.Accounts
            WHERE AccountId = @TargetAccountId;

            IF @TgtStatus IS NULL OR @TgtStatus <> 'Active' OR @TgtAccNo = 'GL-VAULT-DEL01'
            BEGIN
                ROLLBACK TRANSACTION;
                SET @StatusCode = 1;
                SET @StatusMessage = 'Target account is missing or not Active.';
                RETURN;
            END
        END

        -- Balance & Daily Limit checks for Debits
        IF @TxnType IN ('Withdrawal', 'Transfer')
        BEGIN
            DECLARE @TodayUsed DECIMAL(19,4) = 0;
            SELECT @TodayUsed = ISNULL(SUM(Amount), 0)
            FROM dbo.TransactionHeaders
            WHERE SourceAccountId = @SourceAccountId
              AND TxnType IN ('Withdrawal', 'Transfer')
              AND TransactionStatus IN ('Posted', 'PendingApproval')
              AND CAST(CreatedAtUtc AS DATE) = CAST(SYSUTCDATETIME() AS DATE);

            IF (@TodayUsed + @Amount) > @SrcLimit
            BEGIN
                ROLLBACK TRANSACTION;
                SET @StatusCode = 1;
                SET @StatusMessage = 'Daily withdrawal/transfer limit exceeded.';
                RETURN;
            END

            IF @SrcBalance < @Amount
            BEGIN
                ROLLBACK TRANSACTION;
                SET @StatusCode = 1;
                SET @StatusMessage = 'Insufficient balance.';
                RETURN;
            END
        END

        -- High-Value AML / Maker-Checker Threshold (> 50,000)
        DECLARE @IsHighValue BIT = CASE WHEN @Amount > 50000.0000 THEN 1 ELSE 0 END;
        DECLARE @TxnStatus VARCHAR(30) = CASE WHEN @IsHighValue = 1 THEN 'PendingApproval' ELSE 'Posted' END;
        DECLARE @AppStatus VARCHAR(30) = CASE WHEN @IsHighValue = 1 THEN 'Flagged' ELSE 'Posted' END;
        DECLARE @RiskStatus VARCHAR(30) = CASE WHEN @IsHighValue = 1 THEN 'Flagged' ELSE 'Normal' END;

        SET @ReferenceNo = CONCAT('VP-', FORMAT(SYSUTCDATETIME(), 'yyyyMMddHHmmss'), '-', RIGHT(CAST(ABS(CHECKSUM(NEWID())) AS VARCHAR(20)), 4));

        INSERT INTO dbo.TransactionHeaders (
            ReferenceNo, IdempotencyKey, RequestFingerprint, BranchId, SourceAccountId, TargetAccountId,
            TxnType, Amount, Currency, TransactionStatus, ApprovalStatus, RiskStatus,
            InitiatedByUserId, Remarks, CompletedAtUtc
        )
        VALUES (
            @ReferenceNo, @IdempotencyKey, @RequestFingerprint, @SrcBranchId, @SourceAccountId, @TargetAccountId,
            @TxnType, @Amount, @Currency, @TxnStatus, @AppStatus, @RiskStatus,
            @InitiatedByUserId, @Remarks, CASE WHEN @IsHighValue = 0 THEN SYSUTCDATETIME() ELSE NULL END
        );

        SET @TransactionId = SCOPE_IDENTITY();

        IF @IsHighValue = 1
        BEGIN
            INSERT INTO dbo.RiskCases (TransactionId, RiskReason, CaseStatus)
            VALUES (@TransactionId, N'High-value transaction exceeding 50,000 INR requires maker-checker approval.', 'Open');
        END
        ELSE
        BEGIN
            -- Post Double-Entry Ledger & Update Account Balances
            IF @TxnType = 'Deposit'
            BEGIN
                UPDATE dbo.Accounts
                SET Balance = Balance + CAST(@Amount AS DECIMAL(18,2)),
                    AvailableBalance = ISNULL(AvailableBalance, Balance) + @Amount
                WHERE AccountId = @SourceAccountId;

                IF @GlAccountId IS NOT NULL
                    INSERT INTO dbo.LedgerEntries (TransactionId, AccountId, DebitAmount, CreditAmount, EntrySequence)
                    VALUES (@TransactionId, @GlAccountId, @Amount, 0, 1);

                INSERT INTO dbo.LedgerEntries (TransactionId, AccountId, DebitAmount, CreditAmount, EntrySequence)
                VALUES (@TransactionId, @SourceAccountId, 0, @Amount, 2);
            END
            ELSE IF @TxnType = 'Withdrawal'
            BEGIN
                UPDATE dbo.Accounts
                SET Balance = Balance - CAST(@Amount AS DECIMAL(18,2)),
                    AvailableBalance = ISNULL(AvailableBalance, Balance) - @Amount
                WHERE AccountId = @SourceAccountId;

                INSERT INTO dbo.LedgerEntries (TransactionId, AccountId, DebitAmount, CreditAmount, EntrySequence)
                VALUES (@TransactionId, @SourceAccountId, @Amount, 0, 1);

                IF @GlAccountId IS NOT NULL
                    INSERT INTO dbo.LedgerEntries (TransactionId, AccountId, DebitAmount, CreditAmount, EntrySequence)
                    VALUES (@TransactionId, @GlAccountId, 0, @Amount, 2);
            END
            ELSE IF @TxnType = 'Transfer'
            BEGIN
                UPDATE dbo.Accounts
                SET Balance = Balance - CAST(@Amount AS DECIMAL(18,2)),
                    AvailableBalance = ISNULL(AvailableBalance, Balance) - @Amount
                WHERE AccountId = @SourceAccountId;

                UPDATE dbo.Accounts
                SET Balance = Balance + CAST(@Amount AS DECIMAL(18,2)),
                    AvailableBalance = ISNULL(AvailableBalance, Balance) + @Amount
                WHERE AccountId = @TargetAccountId;

                INSERT INTO dbo.LedgerEntries (TransactionId, AccountId, DebitAmount, CreditAmount, EntrySequence)
                VALUES (@TransactionId, @SourceAccountId, @Amount, 0, 1),
                       (@TransactionId, @TargetAccountId, 0, @Amount, 2);
            END
        END

        INSERT INTO dbo.AuditEvents (ActorUserId, BranchId, ActionCode, EntityType, EntityId, Outcome, SourceIp, DetailsJson)
        VALUES (@InitiatedByUserId, @SrcBranchId,
                CASE WHEN @IsHighValue = 1 THEN 'TXN.FLAGGED_FOR_APPROVAL' ELSE 'TXN.POSTED' END,
                'TransactionHeader', CAST(@TransactionId AS VARCHAR(50)), 'Success', @SourceIp,
                CONCAT('{"ref":"', @ReferenceNo, '","type":"', @TxnType, '","amount":', @Amount, '}'));

        COMMIT TRANSACTION;
        SET @StatusCode = 0;
        SET @StatusMessage = CASE WHEN @IsHighValue = 1
                                  THEN CONCAT('Transaction ', @ReferenceNo, ' flagged for Supervisor approval.')
                                  ELSE CONCAT('Transaction ', @ReferenceNo, ' posted successfully.') END;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @StatusCode = 2;
        SET @StatusMessage = ERROR_MESSAGE();
    END CATCH
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_ApproveOrRejectTransaction
    @TransactionId  BIGINT,
    @ActorUserId    INT,
    @Decision       VARCHAR(20),      -- 'Approve', 'Reject'
    @Reason         NVARCHAR(255) = NULL,
    @SourceIp       VARCHAR(45) = NULL,
    @StatusCode     INT OUTPUT,
    @StatusMessage  VARCHAR(255) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @Decision NOT IN ('Approve', 'Reject')
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Decision must be Approve or Reject.';
        RETURN;
    END

    DECLARE @GlAccountId INT = (SELECT TOP 1 AccountId FROM dbo.Accounts WHERE AccountNumber = 'GL-VAULT-DEL01');

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @SourceAccountId INT, @TargetAccountId INT, @TxnType VARCHAR(20),
                @Amount DECIMAL(19,4), @TxnStatus VARCHAR(30), @InitiatedBy INT,
                @BranchId INT, @RefNo VARCHAR(50);

        SELECT @SourceAccountId = SourceAccountId,
               @TargetAccountId = TargetAccountId,
               @TxnType = TxnType,
               @Amount = Amount,
               @TxnStatus = TransactionStatus,
               @InitiatedBy = InitiatedByUserId,
               @BranchId = BranchId,
               @RefNo = ReferenceNo
        FROM dbo.TransactionHeaders WITH (UPDLOCK, HOLDLOCK)
        WHERE TransactionId = @TransactionId;

        IF @TxnStatus IS NULL
        BEGIN
            ROLLBACK TRANSACTION;
            SET @StatusCode = 1;
            SET @StatusMessage = 'Transaction not found.';
            RETURN;
        END

        IF @TxnStatus <> 'PendingApproval'
        BEGIN
            ROLLBACK TRANSACTION;
            SET @StatusCode = 1;
            SET @StatusMessage = CONCAT('Transaction is already in state: ', @TxnStatus);
            RETURN;
        END

        -- Maker-Checker Enforcement
        IF @InitiatedBy IS NOT NULL AND @InitiatedBy = @ActorUserId
        BEGIN
            ROLLBACK TRANSACTION;
            SET @StatusCode = 1;
            SET @StatusMessage = 'Maker-Checker Violation: Initiator cannot approve or reject their own transaction.';
            RETURN;
        END

        IF @Decision = 'Reject'
        BEGIN
            UPDATE dbo.TransactionHeaders
            SET TransactionStatus = 'Rejected',
                ApprovalStatus = 'Rejected',
                RiskStatus = 'Rejected',
                ApprovedByUserId = @ActorUserId,
                CompletedAtUtc = SYSUTCDATETIME()
            WHERE TransactionId = @TransactionId;

            UPDATE dbo.RiskCases
            SET CaseStatus = 'Rejected',
                AssignedToUserId = @ActorUserId,
                ResolutionNotes = @Reason,
                ResolvedAtUtc = SYSUTCDATETIME()
            WHERE TransactionId = @TransactionId AND CaseStatus = 'Open';
        END
        ELSE
        BEGIN
            -- Deterministic ascending AccountId lock
            DECLARE @FirstLockId INT = CASE WHEN @TargetAccountId IS NOT NULL AND @TargetAccountId < @SourceAccountId THEN @TargetAccountId ELSE @SourceAccountId END;
            DECLARE @SecondLockId INT = CASE WHEN @TargetAccountId IS NOT NULL AND @TargetAccountId < @SourceAccountId THEN @SourceAccountId ELSE @TargetAccountId END;
            DECLARE @Dummy INT;

            SELECT @Dummy = AccountId FROM dbo.Accounts WITH (UPDLOCK, HOLDLOCK) WHERE AccountId = @FirstLockId;
            IF @SecondLockId IS NOT NULL AND @SecondLockId <> @FirstLockId
                SELECT @Dummy = AccountId FROM dbo.Accounts WITH (UPDLOCK, HOLDLOCK) WHERE AccountId = @SecondLockId;
            IF @TxnType IN ('Deposit', 'Withdrawal') AND @GlAccountId IS NOT NULL
                SELECT @Dummy = AccountId FROM dbo.Accounts WITH (UPDLOCK, HOLDLOCK) WHERE AccountId = @GlAccountId;

            DECLARE @SrcBal DECIMAL(19,4), @SrcStat VARCHAR(20);
            SELECT @SrcBal = CAST(Balance AS DECIMAL(19,4)), @SrcStat = AccountStatus
            FROM dbo.Accounts WHERE AccountId = @SourceAccountId;

            IF @SrcStat <> 'Active'
            BEGIN
                ROLLBACK TRANSACTION;
                SET @StatusCode = 1;
                SET @StatusMessage = 'Source account is no longer Active.';
                RETURN;
            END

            IF @TxnType IN ('Withdrawal', 'Transfer') AND @SrcBal < @Amount
            BEGIN
                ROLLBACK TRANSACTION;
                SET @StatusCode = 1;
                SET @StatusMessage = 'Insufficient balance at approval time.';
                RETURN;
            END

            IF @TxnType = 'Deposit'
            BEGIN
                UPDATE dbo.Accounts
                SET Balance = Balance + CAST(@Amount AS DECIMAL(18,2)),
                    AvailableBalance = ISNULL(AvailableBalance, Balance) + @Amount
                WHERE AccountId = @SourceAccountId;

                IF @GlAccountId IS NOT NULL
                    INSERT INTO dbo.LedgerEntries (TransactionId, AccountId, DebitAmount, CreditAmount, EntrySequence)
                    VALUES (@TransactionId, @GlAccountId, @Amount, 0, 1);

                INSERT INTO dbo.LedgerEntries (TransactionId, AccountId, DebitAmount, CreditAmount, EntrySequence)
                VALUES (@TransactionId, @SourceAccountId, 0, @Amount, 2);
            END
            ELSE IF @TxnType = 'Withdrawal'
            BEGIN
                UPDATE dbo.Accounts
                SET Balance = Balance - CAST(@Amount AS DECIMAL(18,2)),
                    AvailableBalance = ISNULL(AvailableBalance, Balance) - @Amount
                WHERE AccountId = @SourceAccountId;

                INSERT INTO dbo.LedgerEntries (TransactionId, AccountId, DebitAmount, CreditAmount, EntrySequence)
                VALUES (@TransactionId, @SourceAccountId, @Amount, 0, 1);

                IF @GlAccountId IS NOT NULL
                    INSERT INTO dbo.LedgerEntries (TransactionId, AccountId, DebitAmount, CreditAmount, EntrySequence)
                    VALUES (@TransactionId, @GlAccountId, 0, @Amount, 2);
            END
            ELSE IF @TxnType = 'Transfer'
            BEGIN
                UPDATE dbo.Accounts
                SET Balance = Balance - CAST(@Amount AS DECIMAL(18,2)),
                    AvailableBalance = ISNULL(AvailableBalance, Balance) - @Amount
                WHERE AccountId = @SourceAccountId;

                UPDATE dbo.Accounts
                SET Balance = Balance + CAST(@Amount AS DECIMAL(18,2)),
                    AvailableBalance = ISNULL(AvailableBalance, Balance) + @Amount
                WHERE AccountId = @TargetAccountId;

                INSERT INTO dbo.LedgerEntries (TransactionId, AccountId, DebitAmount, CreditAmount, EntrySequence)
                VALUES (@TransactionId, @SourceAccountId, @Amount, 0, 1),
                       (@TransactionId, @TargetAccountId, 0, @Amount, 2);
            END

            UPDATE dbo.TransactionHeaders
            SET TransactionStatus = 'Posted',
                ApprovalStatus = 'Approved',
                RiskStatus = 'Cleared',
                ApprovedByUserId = @ActorUserId,
                CompletedAtUtc = SYSUTCDATETIME()
            WHERE TransactionId = @TransactionId;

            UPDATE dbo.RiskCases
            SET CaseStatus = 'Resolved',
                AssignedToUserId = @ActorUserId,
                ResolutionNotes = @Reason,
                ResolvedAtUtc = SYSUTCDATETIME()
            WHERE TransactionId = @TransactionId AND CaseStatus = 'Open';
        END

        INSERT INTO dbo.TransactionApprovals (TransactionId, ActorUserId, Decision, Reason)
        VALUES (@TransactionId, @ActorUserId, @Decision, @Reason);

        INSERT INTO dbo.AuditEvents (ActorUserId, BranchId, ActionCode, EntityType, EntityId, Outcome, SourceIp, DetailsJson)
        VALUES (@ActorUserId, @BranchId,
                CASE WHEN @Decision = 'Approve' THEN 'TXN.APPROVED' ELSE 'TXN.REJECTED' END,
                'TransactionHeader', CAST(@TransactionId AS VARCHAR(50)), 'Success', @SourceIp,
                CONCAT('{"ref":"', @RefNo, '","decision":"', @Decision, '"}'));

        COMMIT TRANSACTION;
        SET @StatusCode = 0;
        SET @StatusMessage = CONCAT('Transaction ', @RefNo, ' ', LOWER(@Decision), 'd.');
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @StatusCode = 2;
        SET @StatusMessage = ERROR_MESSAGE();
    END CATCH
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_ReverseTransaction
    @TransactionId            BIGINT,
    @ActorUserId              INT,
    @Reason                   NVARCHAR(255) = NULL,
    @SourceIp                 VARCHAR(45) = NULL,
    @ReversalTransactionId    BIGINT OUTPUT,
    @StatusCode               INT OUTPUT,
    @StatusMessage            VARCHAR(255) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @ReversalTransactionId = NULL;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @SourceAccountId INT, @TargetAccountId INT, @TxnType VARCHAR(20),
                @Amount DECIMAL(19,4), @Currency VARCHAR(10), @TxnStatus VARCHAR(30),
                @InitiatedBy INT, @BranchId INT, @RefNo VARCHAR(50), @AlreadyReversed BIGINT;

        SELECT @SourceAccountId = SourceAccountId,
               @TargetAccountId = TargetAccountId,
               @TxnType = TxnType,
               @Amount = Amount,
               @Currency = Currency,
               @TxnStatus = TransactionStatus,
               @InitiatedBy = InitiatedByUserId,
               @BranchId = BranchId,
               @RefNo = ReferenceNo,
               @AlreadyReversed = ReversedByTransactionId
        FROM dbo.TransactionHeaders WITH (UPDLOCK, HOLDLOCK)
        WHERE TransactionId = @TransactionId;

        IF @TxnStatus IS NULL
        BEGIN
            ROLLBACK TRANSACTION;
            SET @StatusCode = 1;
            SET @StatusMessage = 'Transaction not found.';
            RETURN;
        END

        IF @TxnStatus <> 'Posted' OR @AlreadyReversed IS NOT NULL
        BEGIN
            ROLLBACK TRANSACTION;
            SET @StatusCode = 1;
            SET @StatusMessage = 'Only Posted, unreversed transactions can be reversed.';
            RETURN;
        END

        IF @InitiatedBy IS NOT NULL AND @InitiatedBy = @ActorUserId
        BEGIN
            ROLLBACK TRANSACTION;
            SET @StatusCode = 1;
            SET @StatusMessage = 'Maker-Checker Violation: Initiator cannot reverse their own transaction.';
            RETURN;
        END

        -- Deterministic ascending AccountId lock
        DECLARE @GlAccountId INT = (SELECT TOP 1 AccountId FROM dbo.Accounts WHERE AccountNumber = 'GL-VAULT-DEL01');
        DECLARE @FirstLockId INT = CASE WHEN @TargetAccountId IS NOT NULL AND @TargetAccountId < @SourceAccountId THEN @TargetAccountId ELSE @SourceAccountId END;
        DECLARE @SecondLockId INT = CASE WHEN @TargetAccountId IS NOT NULL AND @TargetAccountId < @SourceAccountId THEN @SourceAccountId ELSE @TargetAccountId END;
        DECLARE @Dummy INT;

        SELECT @Dummy = AccountId FROM dbo.Accounts WITH (UPDLOCK, HOLDLOCK) WHERE AccountId = @FirstLockId;
        IF @SecondLockId IS NOT NULL AND @SecondLockId <> @FirstLockId
            SELECT @Dummy = AccountId FROM dbo.Accounts WITH (UPDLOCK, HOLDLOCK) WHERE AccountId = @SecondLockId;
        IF @TxnType IN ('Deposit', 'Withdrawal') AND @GlAccountId IS NOT NULL
            SELECT @Dummy = AccountId FROM dbo.Accounts WITH (UPDLOCK, HOLDLOCK) WHERE AccountId = @GlAccountId;

        DECLARE @RevRefNo VARCHAR(50) = CONCAT('REV-', @RefNo);

        INSERT INTO dbo.TransactionHeaders (
            ReferenceNo, BranchId, SourceAccountId, TargetAccountId, TxnType, Amount, Currency,
            TransactionStatus, ApprovalStatus, RiskStatus, InitiatedByUserId, ApprovedByUserId,
            Remarks, CompletedAtUtc
        )
        VALUES (
            @RevRefNo, @BranchId, @SourceAccountId, @TargetAccountId, 'Reversal', @Amount, @Currency,
            'Posted', 'Reversed', 'Normal', @ActorUserId, @ActorUserId,
            COALESCE(@Reason, CONCAT('Reversal of ', @RefNo)), SYSUTCDATETIME()
        );

        SET @ReversalTransactionId = SCOPE_IDENTITY();

        -- Compensating balance updates & inverted ledger entries
        IF @TxnType = 'Deposit'
        BEGIN
            UPDATE dbo.Accounts
            SET Balance = Balance - CAST(@Amount AS DECIMAL(18,2)),
                AvailableBalance = ISNULL(AvailableBalance, Balance) - @Amount
            WHERE AccountId = @SourceAccountId;

            INSERT INTO dbo.LedgerEntries (TransactionId, AccountId, DebitAmount, CreditAmount, EntrySequence)
            VALUES (@ReversalTransactionId, @SourceAccountId, @Amount, 0, 1);

            IF @GlAccountId IS NOT NULL
                INSERT INTO dbo.LedgerEntries (TransactionId, AccountId, DebitAmount, CreditAmount, EntrySequence)
                VALUES (@ReversalTransactionId, @GlAccountId, 0, @Amount, 2);
        END
        ELSE IF @TxnType = 'Withdrawal'
        BEGIN
            UPDATE dbo.Accounts
            SET Balance = Balance + CAST(@Amount AS DECIMAL(18,2)),
                AvailableBalance = ISNULL(AvailableBalance, Balance) + @Amount
            WHERE AccountId = @SourceAccountId;

            IF @GlAccountId IS NOT NULL
                INSERT INTO dbo.LedgerEntries (TransactionId, AccountId, DebitAmount, CreditAmount, EntrySequence)
                VALUES (@ReversalTransactionId, @GlAccountId, @Amount, 0, 1);

            INSERT INTO dbo.LedgerEntries (TransactionId, AccountId, DebitAmount, CreditAmount, EntrySequence)
            VALUES (@ReversalTransactionId, @SourceAccountId, 0, @Amount, 2);
        END
        ELSE IF @TxnType = 'Transfer'
        BEGIN
            UPDATE dbo.Accounts
            SET Balance = Balance + CAST(@Amount AS DECIMAL(18,2)),
                AvailableBalance = ISNULL(AvailableBalance, Balance) + @Amount
            WHERE AccountId = @SourceAccountId;

            UPDATE dbo.Accounts
            SET Balance = Balance - CAST(@Amount AS DECIMAL(18,2)),
                AvailableBalance = ISNULL(AvailableBalance, Balance) - @Amount
            WHERE AccountId = @TargetAccountId;

            INSERT INTO dbo.LedgerEntries (TransactionId, AccountId, DebitAmount, CreditAmount, EntrySequence)
            VALUES (@ReversalTransactionId, @TargetAccountId, @Amount, 0, 1),
                   (@ReversalTransactionId, @SourceAccountId, 0, @Amount, 2);
        END

        UPDATE dbo.TransactionHeaders
        SET TransactionStatus = 'Reversed',
            ApprovalStatus = 'Reversed',
            ReversedByTransactionId = @ReversalTransactionId
        WHERE TransactionId = @TransactionId;

        INSERT INTO dbo.TransactionApprovals (TransactionId, ActorUserId, Decision, Reason)
        VALUES (@TransactionId, @ActorUserId, 'Reverse', @Reason);

        INSERT INTO dbo.AuditEvents (ActorUserId, BranchId, ActionCode, EntityType, EntityId, Outcome, SourceIp, DetailsJson)
        VALUES (@ActorUserId, @BranchId, 'TXN.REVERSED', 'TransactionHeader', CAST(@TransactionId AS VARCHAR(50)),
                'Success', @SourceIp, CONCAT('{"ref":"', @RefNo, '","reversalRef":"', @RevRefNo, '"}'));

        COMMIT TRANSACTION;
        SET @StatusCode = 0;
        SET @StatusMessage = CONCAT('Transaction ', @RefNo, ' reversed via ', @RevRefNo, '.');
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @StatusCode = 2;
        SET @StatusMessage = ERROR_MESSAGE();
    END CATCH
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_GetLedgerTransactions
    @BranchId    INT = NULL,
    @AccountId   INT = NULL,
    @TxnType     VARCHAR(20) = NULL,
    @Status      VARCHAR(30) = NULL,
    @FromDate    DATETIME2(3) = NULL,
    @ToDate      DATETIME2(3) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        th.TransactionId,
        th.ReferenceNo,
        th.BranchId,
        b.BranchCode,
        th.SourceAccountId,
        sa.AccountNumber AS SourceAccountNumber,
        th.TargetAccountId,
        ta.AccountNumber AS TargetAccountNumber,
        th.TxnType,
        th.Amount,
        th.Currency,
        th.TransactionStatus,
        th.ApprovalStatus,
        th.RiskStatus,
        th.InitiatedByUserId,
        iu.Username AS InitiatedByUsername,
        th.ApprovedByUserId,
        au.Username AS ApprovedByUsername,
        th.ReversedByTransactionId,
        th.Remarks,
        th.CreatedAtUtc,
        th.CompletedAtUtc
    FROM dbo.TransactionHeaders th
    LEFT JOIN dbo.Branches b ON th.BranchId = b.BranchId
    INNER JOIN dbo.Accounts sa ON th.SourceAccountId = sa.AccountId
    LEFT JOIN dbo.Accounts ta ON th.TargetAccountId = ta.AccountId
    LEFT JOIN dbo.Users iu ON th.InitiatedByUserId = iu.UserId
    LEFT JOIN dbo.Users au ON th.ApprovedByUserId = au.UserId
    WHERE (@BranchId IS NULL OR th.BranchId = @BranchId)
      AND (@AccountId IS NULL OR th.SourceAccountId = @AccountId OR th.TargetAccountId = @AccountId)
      AND (@TxnType IS NULL OR th.TxnType = @TxnType)
      AND (@Status IS NULL OR th.TransactionStatus = @Status)
      AND (@FromDate IS NULL OR th.CreatedAtUtc >= @FromDate)
      AND (@ToDate IS NULL OR th.CreatedAtUtc <= @ToDate)
    ORDER BY th.CreatedAtUtc DESC, th.TransactionId DESC;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_GetPendingApprovals
    @BranchId  INT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        th.TransactionId,
        th.ReferenceNo,
        th.BranchId,
        b.BranchCode,
        th.SourceAccountId,
        sa.AccountNumber AS SourceAccountNumber,
        th.TargetAccountId,
        ta.AccountNumber AS TargetAccountNumber,
        th.TxnType,
        th.Amount,
        th.Currency,
        th.TransactionStatus,
        th.ApprovalStatus,
        th.RiskStatus,
        th.InitiatedByUserId,
        iu.Username AS InitiatedByUsername,
        th.Remarks,
        th.CreatedAtUtc,
        rc.RiskReason
    FROM dbo.TransactionHeaders th
    LEFT JOIN dbo.Branches b ON th.BranchId = b.BranchId
    INNER JOIN dbo.Accounts sa ON th.SourceAccountId = sa.AccountId
    LEFT JOIN dbo.Accounts ta ON th.TargetAccountId = ta.AccountId
    LEFT JOIN dbo.Users iu ON th.InitiatedByUserId = iu.UserId
    LEFT JOIN dbo.RiskCases rc ON th.TransactionId = rc.TransactionId AND rc.CaseStatus = 'Open'
    WHERE th.TransactionStatus = 'PendingApproval'
      AND (@BranchId IS NULL OR th.BranchId = @BranchId)
    ORDER BY th.CreatedAtUtc ASC;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_GetReconciliationReport
    @BranchId  INT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        ISNULL(SUM(le.DebitAmount), 0.0000) AS TotalDebits,
        ISNULL(SUM(le.CreditAmount), 0.0000) AS TotalCredits,
        ISNULL(SUM(le.DebitAmount) - SUM(le.CreditAmount), 0.0000) AS NetImbalance,
        COUNT(DISTINCT th.TransactionId) AS PostedTransactionCount,
        (SELECT COUNT(1) FROM dbo.TransactionHeaders p
         WHERE p.TransactionStatus = 'PendingApproval'
           AND (@BranchId IS NULL OR p.BranchId = @BranchId)) AS PendingApprovalCount,
        (SELECT COUNT(1) FROM dbo.Accounts a
         WHERE a.AccountNumber <> 'GL-VAULT-DEL01' AND a.AccountStatus = 'Active'
           AND (@BranchId IS NULL OR a.BranchId = @BranchId)) AS ActiveAccountCount
    FROM dbo.LedgerEntries le
    INNER JOIN dbo.TransactionHeaders th ON le.TransactionId = th.TransactionId
    WHERE (@BranchId IS NULL OR th.BranchId = @BranchId);
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_GetAuditEvents
    @ActionCode   VARCHAR(60) = NULL,
    @ActorUserId  INT = NULL,
    @TopN         INT = 200
AS
BEGIN
    SET NOCOUNT ON;

    SELECT TOP (@TopN)
        ae.AuditEventId,
        ae.OccurredAtUtc,
        ae.ActorUserId,
        u.Username AS ActorUsername,
        ae.ActorRoleSnapshot,
        ae.BranchId,
        ae.ActionCode,
        ae.EntityType,
        ae.EntityId,
        ae.CorrelationId,
        ae.Outcome,
        ae.ReasonCode,
        ae.SourceIp,
        ae.DetailsJson
    FROM dbo.AuditEvents ae
    LEFT JOIN dbo.Users u ON ae.ActorUserId = u.UserId
    WHERE (@ActionCode IS NULL OR ae.ActionCode = @ActionCode)
      AND (@ActorUserId IS NULL OR ae.ActorUserId = @ActorUserId)
    ORDER BY ae.OccurredAtUtc DESC, ae.AuditEventId DESC;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_FreezeOrUnfreezeAccount
    @AccountId      INT,
    @NewStatus      VARCHAR(20),      -- 'Active', 'Frozen'
    @ActorUserId    INT,
    @Reason         NVARCHAR(255) = NULL,
    @StatusCode     INT OUTPUT,
    @StatusMessage  VARCHAR(255) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @NewStatus NOT IN ('Active', 'Frozen')
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'NewStatus must be Active or Frozen.';
        RETURN;
    END

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @CurrentStatus VARCHAR(20), @BranchId INT, @AccNo VARCHAR(20);
        SELECT @CurrentStatus = AccountStatus, @BranchId = BranchId, @AccNo = AccountNumber
        FROM dbo.Accounts WITH (UPDLOCK, HOLDLOCK)
        WHERE AccountId = @AccountId AND AccountNumber <> 'GL-VAULT-DEL01';

        IF @CurrentStatus IS NULL
        BEGIN
            ROLLBACK TRANSACTION;
            SET @StatusCode = 1;
            SET @StatusMessage = 'Account not found.';
            RETURN;
        END

        UPDATE dbo.Accounts
        SET AccountStatus = @NewStatus
        WHERE AccountId = @AccountId;

        INSERT INTO dbo.AuditEvents (ActorUserId, BranchId, ActionCode, EntityType, EntityId, Outcome, DetailsJson)
        VALUES (@ActorUserId, @BranchId,
                CASE WHEN @NewStatus = 'Frozen' THEN 'ACCOUNT.FROZEN' ELSE 'ACCOUNT.UNFROZEN' END,
                'Account', CAST(@AccountId AS VARCHAR(50)), 'Success',
                CONCAT('{"accountNumber":"', @AccNo, '","reason":"', ISNULL(@Reason, ''), '"}'));

        COMMIT TRANSACTION;
        SET @StatusCode = 0;
        SET @StatusMessage = CONCAT('Account ', @AccNo, ' is now ', @NewStatus, '.');
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @StatusCode = 2;
        SET @StatusMessage = ERROR_MESSAGE();
    END CATCH
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_GetAccountsByBranch
    @BranchId  INT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        a.AccountId,
        a.AccountNumber,
        a.CustomerId,
        c.FullName AS CustomerName,
        c.PANNumber,
        a.AccountType,
        a.Balance,
        ISNULL(a.AvailableBalance, a.Balance) AS AvailableBalance,
        a.DailyWithdrawalLimit,
        a.AccountStatus,
        a.BranchId,
        b.BranchCode,
        b.BranchName
    FROM dbo.Accounts a
    INNER JOIN dbo.Customers c ON a.CustomerId = c.CustomerId
    LEFT JOIN dbo.Branches b ON a.BranchId = b.BranchId
    WHERE a.AccountNumber <> 'GL-VAULT-DEL01'
      AND (@BranchId IS NULL OR a.BranchId = @BranchId)
    ORDER BY a.AccountNumber;
END;
GO

-- =================================================================================================
-- 9. KEEP EXISTING TELLER/BRANCH SPs WORKING CLEANLY (EXCLUDING SystemGL)
-- =================================================================================================

CREATE OR ALTER PROCEDURE dbo.usp_GetBranchSummary
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        ISNULL(SUM(CASE WHEN TxnType = 'Deposit' AND ApprovalStatus = 'Posted' THEN Amount ELSE 0 END), 0.00) AS TotalDeposits,
        ISNULL(SUM(CASE WHEN TxnType IN ('Withdrawal', 'Transfer') AND ApprovalStatus = 'Posted' THEN Amount ELSE 0 END), 0.00) AS TotalWithdrawals,
        ISNULL(SUM(CASE WHEN ApprovalStatus = 'Flagged' THEN 1 ELSE 0 END), 0) AS FlaggedCount,
        (SELECT COUNT(1) FROM dbo.Accounts WHERE AccountStatus = 'Active' AND AccountNumber <> 'GL-VAULT-DEL01') AS ActiveAccountsCount
    FROM dbo.Transactions;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_GetAccountsForTeller
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        a.AccountId,
        a.AccountNumber,
        a.AccountType,
        a.Balance,
        a.DailyWithdrawalLimit,
        a.AccountStatus,
        c.FullName AS CustomerName,
        c.PANNumber,
        (a.DailyWithdrawalLimit - ISNULL((
            SELECT SUM(t.Amount)
            FROM dbo.Transactions t
            WHERE t.AccountId = a.AccountId
              AND t.TxnType IN ('Withdrawal', 'Transfer')
              AND t.ApprovalStatus IN ('Posted', 'Flagged')
              AND CAST(t.TxnDate AS DATE) = CAST(GETDATE() AS DATE)
        ), 0.00)) AS RemainingDailyLimit
    FROM dbo.Accounts a
    INNER JOIN dbo.Customers c ON a.CustomerId = c.CustomerId
    WHERE a.AccountStatus = 'Active'
      AND a.AccountNumber <> 'GL-VAULT-DEL01'
    ORDER BY a.AccountNumber;
END;
GO
