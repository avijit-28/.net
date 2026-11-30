USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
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
