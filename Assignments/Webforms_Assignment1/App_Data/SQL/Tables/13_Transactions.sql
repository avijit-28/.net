USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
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
