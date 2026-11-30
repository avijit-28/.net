USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

IF OBJECT_ID('dbo.UserBranches', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.UserBranches (
        UserId     INT NOT NULL CONSTRAINT FK_UserBranches_Users FOREIGN KEY REFERENCES dbo.Users(UserId),
        BranchId   INT NOT NULL CONSTRAINT FK_UserBranches_Branches FOREIGN KEY REFERENCES dbo.Branches(BranchId),
        IsPrimary  BIT NOT NULL CONSTRAINT DF_UserBranches_IsPrimary DEFAULT (0),
        CONSTRAINT PK_UserBranches PRIMARY KEY (UserId, BranchId)
    );
END
GO
