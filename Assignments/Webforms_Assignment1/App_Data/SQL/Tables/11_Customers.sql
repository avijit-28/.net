USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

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
