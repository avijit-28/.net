USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

IF OBJECT_ID('dbo.AuditEvents', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.AuditEvents (
        AuditEventId       BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_AuditEvents PRIMARY KEY,
        OccurredAtUtc      DATETIME2(3)         NOT NULL CONSTRAINT DF_AuditEvents_OccurredAtUtc DEFAULT (SYSUTCDATETIME()),
        ActorUserId        INT                  NULL,
        ActorRoleSnapshot  VARCHAR(100)         NULL,
        BranchId           INT                  NULL,
        ActionCode         VARCHAR(60)          NOT NULL,
        EntityType         VARCHAR(50)          NOT NULL,
        EntityId           VARCHAR(50)          NULL,
        CorrelationId      VARCHAR(64)          NULL,
        Outcome            VARCHAR(20)          NOT NULL,
        ReasonCode         VARCHAR(100)         NULL,
        SourceIp           VARCHAR(45)          NULL,
        DetailsJson        NVARCHAR(MAX)        NULL
    );
    CREATE INDEX IX_AuditEvents_OccurredAtUtc ON dbo.AuditEvents(OccurredAtUtc DESC);
    CREATE INDEX IX_AuditEvents_ActionCode ON dbo.AuditEvents(ActionCode, OccurredAtUtc DESC);
END
GO
