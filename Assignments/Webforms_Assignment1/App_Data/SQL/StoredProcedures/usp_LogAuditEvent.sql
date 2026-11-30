USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- =================================================================================================
-- 8. DOUBLE-ENTRY LEDGER, APPROVAL, AUDIT & ACCOUNT STORED PROCEDURES
-- =================================================================================================

CREATE OR ALTER PROCEDURE dbo.usp_LogAuditEvent
    @ActorUserId        INT = NULL,
    @ActorRoleSnapshot  VARCHAR(100) = NULL,
    @BranchId           INT = NULL,
    @ActionCode         VARCHAR(60),
    @EntityType         VARCHAR(50),
    @EntityId           VARCHAR(50) = NULL,
    @CorrelationId      VARCHAR(64) = NULL,
    @Outcome            VARCHAR(20),
    @ReasonCode         VARCHAR(100) = NULL,
    @SourceIp           VARCHAR(45) = NULL,
    @DetailsJson        NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO dbo.AuditEvents (
        ActorUserId, ActorRoleSnapshot, BranchId, ActionCode, EntityType,
        EntityId, CorrelationId, Outcome, ReasonCode, SourceIp, DetailsJson
    )
    VALUES (
        @ActorUserId, @ActorRoleSnapshot, @BranchId, @ActionCode, @EntityType,
        @EntityId, @CorrelationId, @Outcome, @ReasonCode, @SourceIp, @DetailsJson
    );
END;
GO


