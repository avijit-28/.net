USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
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
