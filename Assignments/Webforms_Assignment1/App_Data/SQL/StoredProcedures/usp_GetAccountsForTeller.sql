USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.usp_GetAccountsForTeller
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        a.AccountId,
        a.AccountNumber,
        a.AccountType,
        a.Balance,
        a.DailyWithdrawalLimit,
        a.AccountStatus,
        c.FullName AS CustomerName,
        c.PANNumber,
        (a.DailyWithdrawalLimit - ISNULL((
            SELECT SUM(t.Amount)
            FROM dbo.Transactions t
            WHERE t.AccountId = a.AccountId
              AND t.TxnType IN ('Withdrawal', 'Transfer')
              AND t.ApprovalStatus IN ('Posted', 'Flagged')
              AND CAST(t.TxnDate AS DATE) = CAST(GETDATE() AS DATE)
        ), 0.00)) AS RemainingDailyLimit
    FROM dbo.Accounts a
    INNER JOIN dbo.Customers c ON a.CustomerId = c.CustomerId
    WHERE a.AccountStatus = 'Active'
      AND a.AccountNumber <> 'GL-VAULT-DEL01'
    ORDER BY a.AccountNumber;
END;
GO

