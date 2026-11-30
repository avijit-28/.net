USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- =================================================================================================
-- 9. KEEP EXISTING TELLER/BRANCH SPs WORKING CLEANLY (EXCLUDING SystemGL)
-- =================================================================================================

CREATE OR ALTER PROCEDURE dbo.usp_GetBranchSummary
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        ISNULL(SUM(CASE WHEN TxnType = 'Deposit' AND ApprovalStatus = 'Posted' THEN Amount ELSE 0 END), 0.00) AS TotalDeposits,
        ISNULL(SUM(CASE WHEN TxnType IN ('Withdrawal', 'Transfer') AND ApprovalStatus = 'Posted' THEN Amount ELSE 0 END), 0.00) AS TotalWithdrawals,
        ISNULL(SUM(CASE WHEN ApprovalStatus = 'Flagged' THEN 1 ELSE 0 END), 0) AS FlaggedCount,
        (SELECT COUNT(1) FROM dbo.Accounts WHERE AccountStatus = 'Active' AND AccountNumber <> 'GL-VAULT-DEL01') AS ActiveAccountsCount
    FROM dbo.Transactions;
END;
GO


