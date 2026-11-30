USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.usp_GetReconciliationReport
    @BranchId  INT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        ISNULL(SUM(le.DebitAmount), 0.0000) AS TotalDebits,
        ISNULL(SUM(le.CreditAmount), 0.0000) AS TotalCredits,
        ISNULL(SUM(le.DebitAmount) - SUM(le.CreditAmount), 0.0000) AS NetImbalance,
        COUNT(DISTINCT th.TransactionId) AS PostedTransactionCount,
        (SELECT COUNT(1) FROM dbo.TransactionHeaders p
         WHERE p.TransactionStatus = 'PendingApproval'
           AND (@BranchId IS NULL OR p.BranchId = @BranchId)) AS PendingApprovalCount,
        (SELECT COUNT(1) FROM dbo.Accounts a
         WHERE a.AccountNumber <> 'GL-VAULT-DEL01' AND a.AccountStatus = 'Active'
           AND (@BranchId IS NULL OR a.BranchId = @BranchId)) AS ActiveAccountCount
    FROM dbo.LedgerEntries le
    INNER JOIN dbo.TransactionHeaders th ON le.TransactionId = th.TransactionId
    WHERE (@BranchId IS NULL OR th.BranchId = @BranchId);
END;
GO

