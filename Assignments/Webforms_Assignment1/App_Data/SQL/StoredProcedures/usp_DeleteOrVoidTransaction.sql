USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

--=================================================================================================================

CREATE OR ALTER PROCEDURE dbo.usp_DeleteOrVoidTransaction
    @TxnId INT,
    @StatusCode INT OUTPUT,
    @StatusMessage VARCHAR(255) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @ApprovalStatus VARCHAR(20),
            @RefNo VARCHAR(50);

    SELECT 
        @ApprovalStatus = ApprovalStatus,
        @RefNo = ReferenceNo
    FROM dbo.Transactions
    WHERE TxnId = @TxnId;

    IF @ApprovalStatus IS NULL
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Transaction record not found.';
        RETURN;
    END

    -- Business Rule: 'Posted' financial audit records CANNOT be deleted!
    IF @ApprovalStatus = 'Posted'
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Financial Audit Violation: Posted transaction records (' + @RefNo + ') are immutable and cannot be deleted. Use Supervisor Reverse to compensate.';
        RETURN;
    END

    -- Flagged ya Reversed entry ko safe void / delete karo
    DELETE FROM dbo.Transactions
    WHERE TxnId = @TxnId;

    SET @StatusCode = 0;
    SET @StatusMessage = 'Transaction ' + @RefNo + ' has been safely voided from active ledger.';
END;
GO


