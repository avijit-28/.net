USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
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
