USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.usp_GetAccountsByBranch
    @BranchId  INT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        a.AccountId,
        a.AccountNumber,
        a.CustomerId,
        c.FullName AS CustomerName,
        c.PANNumber,
        a.AccountType,
        a.Balance,
        ISNULL(a.AvailableBalance, a.Balance) AS AvailableBalance,
        a.DailyWithdrawalLimit,
        a.AccountStatus,
        a.BranchId,
        b.BranchCode,
        b.BranchName
    FROM dbo.Accounts a
    INNER JOIN dbo.Customers c ON a.CustomerId = c.CustomerId
    LEFT JOIN dbo.Branches b ON a.BranchId = b.BranchId
    WHERE a.AccountNumber <> 'GL-VAULT-DEL01'
      AND (@BranchId IS NULL OR a.BranchId = @BranchId)
    ORDER BY a.AccountNumber;
END;
GO

