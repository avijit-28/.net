USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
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
