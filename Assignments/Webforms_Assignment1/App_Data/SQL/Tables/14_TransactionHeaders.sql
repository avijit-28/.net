USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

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
