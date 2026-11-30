USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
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
