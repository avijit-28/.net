USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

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
