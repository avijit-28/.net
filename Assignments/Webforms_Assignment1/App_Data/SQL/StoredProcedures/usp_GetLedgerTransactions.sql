USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.usp_GetLedgerTransactions
    @BranchId    INT = NULL,
    @AccountId   INT = NULL,
    @TxnType     VARCHAR(20) = NULL,
    @Status      VARCHAR(30) = NULL,
    @FromDate    DATETIME2(3) = NULL,
    @ToDate      DATETIME2(3) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        th.TransactionId,
        th.ReferenceNo,
        th.BranchId,
        b.BranchCode,
        th.SourceAccountId,
        sa.AccountNumber AS SourceAccountNumber,
        th.TargetAccountId,
        ta.AccountNumber AS TargetAccountNumber,
        th.TxnType,
        th.Amount,
        th.Currency,
        th.TransactionStatus,
        th.ApprovalStatus,
        th.RiskStatus,
        th.InitiatedByUserId,
        iu.Username AS InitiatedByUsername,
        th.ApprovedByUserId,
        au.Username AS ApprovedByUsername,
        th.ReversedByTransactionId,
        th.Remarks,
        th.CreatedAtUtc,
        th.CompletedAtUtc
    FROM dbo.TransactionHeaders th
    LEFT JOIN dbo.Branches b ON th.BranchId = b.BranchId
    INNER JOIN dbo.Accounts sa ON th.SourceAccountId = sa.AccountId
    LEFT JOIN dbo.Accounts ta ON th.TargetAccountId = ta.AccountId
    LEFT JOIN dbo.Users iu ON th.InitiatedByUserId = iu.UserId
    LEFT JOIN dbo.Users au ON th.ApprovedByUserId = au.UserId
    WHERE (@BranchId IS NULL OR th.BranchId = @BranchId)
      AND (@AccountId IS NULL OR th.SourceAccountId = @AccountId OR th.TargetAccountId = @AccountId)
      AND (@TxnType IS NULL OR th.TxnType = @TxnType)
      AND (@Status IS NULL OR th.TransactionStatus = @Status)
      AND (@FromDate IS NULL OR th.CreatedAtUtc >= @FromDate)
      AND (@ToDate IS NULL OR th.CreatedAtUtc <= @ToDate)
    ORDER BY th.CreatedAtUtc DESC, th.TransactionId DESC;
END;
GO

