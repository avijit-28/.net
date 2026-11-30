-- =================================================================================================
-- VaultPulseDB Tables, Schema Constraints, Indexes & Seed Data
-- Idempotent deployment script for SQL Server
-- =================================================================================================

IF DB_ID(N'VaultPulseDB') IS NULL
BEGIN
    CREATE DATABASE VaultPulseDB;
END
GO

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
        MustChangePassword          BIT               NOT NULL CONSTRAINT DF_Users_MustChangePassword DEFAULT (0),
        RegistrationApprovalStatus  VARCHAR(20)       NOT NULL CONSTRAINT DF_Users_RegistrationApprovalStatus DEFAULT ('Approved'),
        RegistrationStatus          VARCHAR(20)       NOT NULL CONSTRAINT DF_Users_RegistrationStatus DEFAULT ('Approved'),
        RequestedRoleName           VARCHAR(50)       NULL,
        ApprovedByUserId            INT               NULL     CONSTRAINT FK_Users_ApprovedBy FOREIGN KEY REFERENCES dbo.Users(UserId),
        CreatedAtUtc                DATETIME2(3)      NOT NULL CONSTRAINT DF_Users_CreatedAtUtc DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT CK_Users_RegistrationApprovalStatus CHECK (RegistrationApprovalStatus IN ('Approved', 'Pending', 'Rejected')),
        CONSTRAINT CK_Users_RegistrationStatus CHECK (RegistrationStatus IN ('Approved', 'PendingApproval', 'Rejected'))
    );
END
GO

IF COL_LENGTH('dbo.Users', 'RegistrationApprovalStatus') IS NULL
BEGIN
    ALTER TABLE dbo.Users
        ADD RegistrationApprovalStatus VARCHAR(20) NOT NULL
            CONSTRAINT DF_Users_RegistrationApprovalStatus DEFAULT ('Approved')
            CONSTRAINT CK_Users_RegistrationApprovalStatus CHECK (RegistrationApprovalStatus IN ('Approved', 'Pending', 'Rejected'));
END
GO

IF COL_LENGTH('dbo.Users', 'RegistrationStatus') IS NULL
BEGIN
    ALTER TABLE dbo.Users
        ADD RegistrationStatus VARCHAR(20) NOT NULL
            CONSTRAINT DF_Users_RegistrationStatus DEFAULT ('Approved')
            CONSTRAINT CK_Users_RegistrationStatus CHECK (RegistrationStatus IN ('Approved', 'PendingApproval', 'Rejected'));
END
GO

IF COL_LENGTH('dbo.Users', 'RequestedRoleName') IS NULL
BEGIN
    ALTER TABLE dbo.Users
        ADD RequestedRoleName VARCHAR(50) NULL;
END
GO

IF COL_LENGTH('dbo.Users', 'ApprovedByUserId') IS NULL
BEGIN
    ALTER TABLE dbo.Users
        ADD ApprovedByUserId INT NULL
            CONSTRAINT FK_Users_ApprovedBy FOREIGN KEY REFERENCES dbo.Users(UserId);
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
-- 3. CORE BANKING TABLES (CUSTOMERS, ACCOUNTS, TRANSACTIONS) & SAFE EXTENSIONS
-- =================================================================================================

IF OBJECT_ID('dbo.Customers', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.Customers (
        CustomerId  INT           NOT NULL CONSTRAINT PK_Customers PRIMARY KEY,
        FullName    NVARCHAR(100) NOT NULL,
        PANNumber   VARCHAR(10)   NOT NULL,
        MobileNo    VARCHAR(15)   NOT NULL,
        KYCStatus   VARCHAR(20)   NOT NULL CONSTRAINT DF_Customers_KYCStatus DEFAULT ('Verified'),
        CreatedAt   DATETIME      NOT NULL CONSTRAINT DF_Customers_CreatedAt DEFAULT (GETDATE()),
        BranchId    INT           NULL     CONSTRAINT FK_Customers_Branches FOREIGN KEY REFERENCES dbo.Branches(BranchId),
        UserId      INT           NULL     CONSTRAINT FK_Customers_Users FOREIGN KEY REFERENCES dbo.Users(UserId),
        CONSTRAINT CHK_Customers_KYCStatus CHECK (KYCStatus IN ('Verified', 'Pending', 'Rejected'))
    );
END
ELSE
BEGIN
    IF COL_LENGTH('dbo.Customers', 'BranchId') IS NULL
        ALTER TABLE dbo.Customers ADD BranchId INT NULL CONSTRAINT FK_Customers_Branches FOREIGN KEY REFERENCES dbo.Branches(BranchId);
    IF COL_LENGTH('dbo.Customers', 'UserId') IS NULL
        ALTER TABLE dbo.Customers ADD UserId INT NULL CONSTRAINT FK_Customers_Users FOREIGN KEY REFERENCES dbo.Users(UserId);
END
GO

IF OBJECT_ID('dbo.Accounts', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.Accounts (
        AccountId             INT            NOT NULL CONSTRAINT PK_Accounts PRIMARY KEY,
        AccountNumber         VARCHAR(20)    NOT NULL,
        CustomerId            INT            NOT NULL CONSTRAINT FK_Accounts_Customers FOREIGN KEY REFERENCES dbo.Customers(CustomerId),
        AccountType           VARCHAR(20)    NOT NULL,
        Balance               DECIMAL(18,2)  NOT NULL CONSTRAINT DF_Accounts_Balance DEFAULT (0.00),
        DailyWithdrawalLimit  DECIMAL(18,2)  NOT NULL CONSTRAINT DF_Accounts_DailyWithdrawalLimit DEFAULT (50000.00),
        AccountStatus         VARCHAR(20)    NOT NULL CONSTRAINT DF_Accounts_AccountStatus DEFAULT ('Active'),
        BranchId              INT            NULL     CONSTRAINT FK_Accounts_Branches FOREIGN KEY REFERENCES dbo.Branches(BranchId),
        AvailableBalance      DECIMAL(19,4)  NULL,
        RowVersion            ROWVERSION     NOT NULL,
        CONSTRAINT CHK_Accounts_AccountType   CHECK (AccountType IN ('Savings', 'Current')),
        CONSTRAINT CHK_Accounts_AccountStatus CHECK (AccountStatus IN ('Active', 'Frozen', 'Closed')),
        CONSTRAINT CHK_Accounts_Balance       CHECK (Balance >= 0.00)
    );
END
ELSE
BEGIN
    IF COL_LENGTH('dbo.Accounts', 'BranchId') IS NULL
        ALTER TABLE dbo.Accounts ADD BranchId INT NULL CONSTRAINT FK_Accounts_Branches FOREIGN KEY REFERENCES dbo.Branches(BranchId);
    IF COL_LENGTH('dbo.Accounts', 'AvailableBalance') IS NULL
        ALTER TABLE dbo.Accounts ADD AvailableBalance DECIMAL(19,4) NULL;
    IF COL_LENGTH('dbo.Accounts', 'RowVersion') IS NULL
        ALTER TABLE dbo.Accounts ADD RowVersion ROWVERSION NOT NULL;
END
GO

IF OBJECT_ID('dbo.Transactions', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.Transactions (
        TxnId            INT            NOT NULL CONSTRAINT PK_Transactions PRIMARY KEY,
        ReferenceNo      VARCHAR(50)    NOT NULL,
        AccountId        INT            NOT NULL CONSTRAINT FK_Transactions_Account FOREIGN KEY REFERENCES dbo.Accounts(AccountId),
        TargetAccountId  INT            NULL     CONSTRAINT FK_Transactions_TargetAccount FOREIGN KEY REFERENCES dbo.Accounts(AccountId),
        TxnType          VARCHAR(20)    NOT NULL,
        Amount           DECIMAL(18,2)  NOT NULL,
        ClosingBalance   DECIMAL(18,2)  NOT NULL,
        TxnDate          DATETIME       NOT NULL CONSTRAINT DF_Transactions_TxnDate DEFAULT (GETDATE()),
        ApprovalStatus   VARCHAR(20)    NOT NULL CONSTRAINT DF_Transactions_ApprovalStatus DEFAULT ('Posted'),
        Remarks          NVARCHAR(255)  NULL,
        CONSTRAINT CHK_Transactions_TxnType        CHECK (TxnType IN ('Deposit', 'Withdrawal', 'Transfer')),
        CONSTRAINT CHK_Transactions_Amount         CHECK (Amount > 0.00),
        CONSTRAINT CHK_Transactions_ApprovalStatus CHECK (ApprovalStatus IN ('Posted', 'Flagged', 'Reversed'))
    );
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
    SELECT 'Teller', 'REPORT.BRANCH.READ' UNION ALL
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

-- Ensure Customer role has ONLY ACCOUNT.READ and TXN.TRANSFER.INITIATE
DELETE rp
FROM dbo.RolePermissions rp
INNER JOIN dbo.Roles r ON rp.RoleId = r.RoleId
INNER JOIN dbo.Permissions p ON rp.PermissionId = p.PermissionId
WHERE r.RoleName = 'Customer'
  AND p.PermissionCode NOT IN ('ACCOUNT.READ', 'TXN.TRANSFER.INITIATE');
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

-- Link seeded customer1 to CustomerId=101 (or create a Customers + Savings Account row if 101 does not exist)
DECLARE @Cust1UserId INT = (SELECT UserId FROM dbo.Users WHERE Username = 'customer1');
IF @Cust1UserId IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM dbo.Customers WHERE CustomerId = 101)
    BEGIN
        UPDATE dbo.Customers
        SET UserId = @Cust1UserId,
            BranchId = ISNULL(BranchId, @DelId)
        WHERE CustomerId = 101 AND (UserId IS NULL OR UserId = @Cust1UserId);
    END
    ELSE IF NOT EXISTS (SELECT 1 FROM dbo.Customers WHERE UserId = @Cust1UserId)
    BEGIN
        IF EXISTS (SELECT 1 FROM dbo.Customers WHERE PANNumber = 'CUST10001A')
        BEGIN
            UPDATE dbo.Customers
            SET UserId = @Cust1UserId,
                BranchId = ISNULL(BranchId, @DelId)
            WHERE PANNumber = 'CUST10001A' AND UserId IS NULL;
        END
        ELSE IF COLUMNPROPERTY(OBJECT_ID('dbo.Customers'), 'CustomerId', 'IsIdentity') = 1
        BEGIN
            INSERT INTO dbo.Customers (FullName, PANNumber, MobileNo, KYCStatus, CreatedAt, BranchId, UserId)
            VALUES (N'Ananya Iyer', 'CUST10001A', '9810000001', 'Verified', GETDATE(), @DelId, @Cust1UserId);
        END
        ELSE
        BEGIN
            DECLARE @NextCustId INT = (SELECT ISNULL(MAX(CustomerId), 100) + 1 FROM dbo.Customers);
            INSERT INTO dbo.Customers (CustomerId, FullName, PANNumber, MobileNo, KYCStatus, CreatedAt, BranchId, UserId)
            VALUES (@NextCustId, N'Ananya Iyer', 'CUST10001A', '9810000001', 'Verified', GETDATE(), @DelId, @Cust1UserId);
        END
    END

    DECLARE @Cust1Id INT = (SELECT TOP 1 CustomerId FROM dbo.Customers WHERE UserId = @Cust1UserId);
    IF @Cust1Id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.Accounts WHERE CustomerId = @Cust1Id)
    BEGIN
        IF COLUMNPROPERTY(OBJECT_ID('dbo.Accounts'), 'AccountId', 'IsIdentity') = 1
        BEGIN
            INSERT INTO dbo.Accounts (AccountNumber, CustomerId, AccountType, Balance, DailyWithdrawalLimit, AccountStatus, BranchId, AvailableBalance)
            VALUES ('SB-1004-2026', @Cust1Id, 'Savings', 25000.00, 50000.00, 'Active', @DelId, 25000.0000);
        END
        ELSE
        BEGIN
            DECLARE @NextAccId INT = (SELECT ISNULL(MAX(AccountId), 0) + 1 FROM dbo.Accounts);
            INSERT INTO dbo.Accounts (AccountId, AccountNumber, CustomerId, AccountType, Balance, DailyWithdrawalLimit, AccountStatus, BranchId, AvailableBalance)
            VALUES (@NextAccId, 'SB-1004-2026', @Cust1Id, 'Savings', 25000.00, 50000.00, 'Active', @DelId, 25000.0000);
        END
    END
END
GO


-- =========================================================================================
-- CUSTOMER KYC COLUMNS & ACCOUNT OPENING REQUESTS (Bank Manager Approval Workflow)
-- =========================================================================================
IF COL_LENGTH('dbo.Customers', 'AadhaarNumber') IS NULL
    ALTER TABLE dbo.Customers ADD AadhaarNumber VARCHAR(12) NULL;
IF COL_LENGTH('dbo.Customers', 'DateOfBirth') IS NULL
    ALTER TABLE dbo.Customers ADD DateOfBirth DATE NULL;
IF COL_LENGTH('dbo.Customers', 'Gender') IS NULL
    ALTER TABLE dbo.Customers ADD Gender VARCHAR(20) NULL;
IF COL_LENGTH('dbo.Customers', 'Bio') IS NULL
    ALTER TABLE dbo.Customers ADD Bio NVARCHAR(255) NULL;
IF COL_LENGTH('dbo.Customers', 'Email') IS NULL
    ALTER TABLE dbo.Customers ADD Email NVARCHAR(150) NULL;
IF COL_LENGTH('dbo.Customers', 'ResidentialAddress') IS NULL
    ALTER TABLE dbo.Customers ADD ResidentialAddress NVARCHAR(300) NULL;
GO

IF OBJECT_ID('dbo.AccountOpeningRequests', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.AccountOpeningRequests (
        RequestId INT IDENTITY(1,1) PRIMARY KEY,
        UserId INT NOT NULL CONSTRAINT FK_AccReq_Users FOREIGN KEY REFERENCES dbo.Users(UserId),
        FullName NVARCHAR(100) NOT NULL,
        DateOfBirth DATE NOT NULL,
        Gender VARCHAR(20) NOT NULL CONSTRAINT CHK_AccReq_Gender CHECK (Gender IN ('Male', 'Female', 'Other')),
        Bio NVARCHAR(255) NOT NULL,
        AadhaarNumber VARCHAR(12) NOT NULL,
        PANNumber VARCHAR(10) NOT NULL,
        MobileNo VARCHAR(15) NOT NULL,
        Email NVARCHAR(150) NULL,
        ResidentialAddress NVARCHAR(300) NOT NULL,
        AccountType VARCHAR(20) NOT NULL CONSTRAINT CHK_AccReq_Type CHECK (AccountType IN ('Savings', 'Current')),
        BranchCode VARCHAR(20) NOT NULL,
        InitialDeposit DECIMAL(19,4) NOT NULL DEFAULT 0.0000 CONSTRAINT CHK_AccReq_Deposit CHECK (InitialDeposit >= 0.0000),
        RequestStatus VARCHAR(20) NOT NULL DEFAULT 'Pending' CONSTRAINT CHK_AccReq_Status CHECK (RequestStatus IN ('Pending', 'Approved', 'Rejected')),
        ReviewedByUserId INT NULL CONSTRAINT FK_AccReq_Reviewer FOREIGN KEY REFERENCES dbo.Users(UserId),
        ReviewReason NVARCHAR(255) NULL,
        CreatedAccountId INT NULL CONSTRAINT FK_AccReq_Account FOREIGN KEY REFERENCES dbo.Accounts(AccountId),
        CreatedAtUtc DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        ReviewedAtUtc DATETIME2 NULL
    );
END
GO
