USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

IF OBJECT_ID('dbo.MfaEnrollmentChallenges', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.MfaEnrollmentChallenges (
        ChallengeId      UNIQUEIDENTIFIER NOT NULL CONSTRAINT PK_MfaEnrollmentChallenges PRIMARY KEY,
        UserId           INT              NOT NULL CONSTRAINT FK_MfaEnrollmentChallenges_Users FOREIGN KEY REFERENCES dbo.Users(UserId),
        SecretEncrypted  NVARCHAR(512)    NOT NULL,
        ExpiresAtUtc     DATETIME2(3)     NOT NULL,
        ConsumedAtUtc    DATETIME2(3)     NULL
    );
    CREATE INDEX IX_MfaEnrollmentChallenges_UserId ON dbo.MfaEnrollmentChallenges(UserId, ExpiresAtUtc);
END
GO
