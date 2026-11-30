USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.usp_GetPendingApprovals
    @BranchId  INT = NULL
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
        th.Remarks,
        th.CreatedAtUtc,
        rc.RiskReason
    FROM dbo.TransactionHeaders th
    LEFT JOIN dbo.Branches b ON th.BranchId = b.BranchId
    INNER JOIN dbo.Accounts sa ON th.SourceAccountId = sa.AccountId
    LEFT JOIN dbo.Accounts ta ON th.TargetAccountId = ta.AccountId
    LEFT JOIN dbo.Users iu ON th.InitiatedByUserId = iu.UserId
    LEFT JOIN dbo.RiskCases rc ON th.TransactionId = rc.TransactionId AND rc.CaseStatus = 'Open'
    WHERE th.TransactionStatus = 'PendingApproval'
      AND (@BranchId IS NULL OR th.BranchId = @BranchId)
    ORDER BY th.CreatedAtUtc ASC;
END;
GO

