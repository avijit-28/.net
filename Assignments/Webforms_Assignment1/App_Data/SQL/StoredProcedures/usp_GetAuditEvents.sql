USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.usp_GetAuditEvents
    @ActionCode   VARCHAR(60) = NULL,
    @ActorUserId  INT = NULL,
    @TopN         INT = 200
AS
BEGIN
    SET NOCOUNT ON;

    SELECT TOP (@TopN)
        ae.AuditEventId,
        ae.OccurredAtUtc,
        ae.ActorUserId,
        u.Username AS ActorUsername,
        ae.ActorRoleSnapshot,
        ae.BranchId,
        ae.ActionCode,
        ae.EntityType,
        ae.EntityId,
        ae.CorrelationId,
        ae.Outcome,
        ae.ReasonCode,
        ae.SourceIp,
        ae.DetailsJson
    FROM dbo.AuditEvents ae
    LEFT JOIN dbo.Users u ON ae.ActorUserId = u.UserId
    WHERE (@ActionCode IS NULL OR ae.ActionCode = @ActionCode)
      AND (@ActorUserId IS NULL OR ae.ActorUserId = @ActorUserId)
    ORDER BY ae.OccurredAtUtc DESC, ae.AuditEventId DESC;
END;
GO

