USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

--=======================================================================================================

CREATE OR ALTER PROCEDURE dbo.usp_GetTransactions
    @AccountNumber VARCHAR(20) = NULL,
    @TxnType VARCHAR(20) = NULL,
    @ApprovalStatus VARCHAR(20) = NULL,
    @StartDate DATETIME = NULL,
    @EndDate DATETIME = NULL,
    @ReferenceNo VARCHAR(50) = NULL,
    @SortExpression VARCHAR(50) = 'TxnDate DESC'
AS
BEGIN
    SET NOCOUNT ON;

    SELECT 
        t.TxnId,
        t.ReferenceNo,
        t.AccountId,
        sa.AccountNumber AS SourceAccountNumber,
        c.FullName AS CustomerName,
        t.TargetAccountId,
        ta.AccountNumber AS TargetAccountNumber,
        t.TxnType,
        t.Amount,
        t.ClosingBalance,
        t.TxnDate,
        t.ApprovalStatus,
        ISNULL(t.Remarks, '-') AS Remarks
    FROM dbo.Transactions t
    INNER JOIN dbo.Accounts sa ON t.AccountId = sa.AccountId
    INNER JOIN dbo.Customers c ON sa.CustomerId = c.CustomerId
    LEFT JOIN dbo.Accounts ta ON t.TargetAccountId = ta.AccountId
    WHERE (@AccountNumber IS NULL OR sa.AccountNumber LIKE '%' + @AccountNumber + '%' OR ta.AccountNumber LIKE '%' + @AccountNumber + '%')
      AND (@TxnType IS NULL OR @TxnType = 'All' OR t.TxnType = @TxnType)
      AND (@ApprovalStatus IS NULL OR @ApprovalStatus = 'All' OR t.ApprovalStatus = @ApprovalStatus)
      AND (@StartDate IS NULL OR t.TxnDate >= @StartDate)
      AND (@EndDate IS NULL OR t.TxnDate <= DATEADD(DAY, 1, @EndDate))
      AND (@ReferenceNo IS NULL OR t.ReferenceNo LIKE '%' + @ReferenceNo + '%')
    ORDER BY 
        CASE WHEN @SortExpression = 'TxnDate ASC' THEN t.TxnDate END ASC,
        CASE WHEN @SortExpression = 'TxnDate DESC' OR @SortExpression IS NULL THEN t.TxnDate END DESC,
        CASE WHEN @SortExpression = 'Amount ASC' THEN t.Amount END ASC,
        CASE WHEN @SortExpression = 'Amount DESC' THEN t.Amount END DESC,
        CASE WHEN @SortExpression = 'ReferenceNo ASC' THEN t.ReferenceNo END ASC,
        CASE WHEN @SortExpression = 'ReferenceNo DESC' THEN t.ReferenceNo END DESC;
END;
GO


