USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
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
