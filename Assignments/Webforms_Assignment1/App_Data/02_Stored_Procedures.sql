-- =================================================================================================
-- VaultPulseDB Stored Procedures (Auth/RBAC, MFA, Double-Entry Ledger, Audit & Teller Console)
-- Idempotent deployment script for SQL Server
-- =================================================================================================
USE VaultPulseDB;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- =================================================================================================
-- 6. AUTHENTICATION, USER & RBAC STORED PROCEDURES
-- =================================================================================================

CREATE OR ALTER PROCEDURE dbo.usp_RegisterUser
    @Username            VARCHAR(80),
    @Email               VARCHAR(150),
    @FullName            NVARCHAR(120),
    @PasswordHash        VARCHAR(256),
    @PasswordSalt        VARCHAR(128),
    @RoleName            VARCHAR(50),
    @BranchCode          VARCHAR(20) = 'DEL-01',
    @MustChangePassword  BIT = 0,
    @ActorUserId         INT = NULL,
    @PANNumber           VARCHAR(10) = NULL,
    @MobileNo            VARCHAR(15) = NULL,
    @NewUserId           INT OUTPUT,
    @StatusCode          INT OUTPUT,
    @StatusMessage       VARCHAR(255) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @NewUserId = NULL;

    DECLARE @RoleId INT = (SELECT RoleId FROM dbo.Roles WHERE RoleName = @RoleName);
    IF @RoleId IS NULL
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Invalid role specified.';
        RETURN;
    END

    DECLARE @BranchId INT = (SELECT BranchId FROM dbo.Branches WHERE BranchCode = @BranchCode AND IsActive = 1);
    IF @BranchId IS NULL
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Invalid or inactive branch code.';
        RETURN;
    END

    IF EXISTS (SELECT 1 FROM dbo.Users WHERE Username = @Username)
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Username already exists.';
        RETURN;
    END

    IF EXISTS (SELECT 1 FROM dbo.Users WHERE Email = @Email)
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Email already exists.';
        RETURN;
    END

    DECLARE @IsActive BIT = CASE WHEN @RoleName IN ('Teller', 'Supervisor', 'BranchManager', 'Auditor') THEN 0 ELSE 1 END;
    DECLARE @RegApprovalStatus VARCHAR(20) = CASE WHEN @RoleName IN ('Teller', 'Supervisor', 'BranchManager', 'Auditor') THEN 'Pending' ELSE 'Approved' END;
    DECLARE @RegStatus VARCHAR(20) = CASE WHEN @RoleName IN ('Teller', 'Supervisor', 'BranchManager', 'Auditor') THEN 'PendingApproval' ELSE 'Approved' END;

    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO dbo.Users (
            Username, Email, FullName, PasswordHash, PasswordSalt, PrimaryRoleId, BranchId,
            IsActive, MustChangePassword, RegistrationApprovalStatus, RegistrationStatus, RequestedRoleName
        )
        VALUES (
            @Username, @Email, @FullName, @PasswordHash, @PasswordSalt, @RoleId, @BranchId,
            @IsActive, @MustChangePassword, @RegApprovalStatus, @RegStatus, @RoleName
        );

        SET @NewUserId = SCOPE_IDENTITY();

        INSERT INTO dbo.UserRoles (UserId, RoleId) VALUES (@NewUserId, @RoleId);
        INSERT INTO dbo.UserBranches (UserId, BranchId, IsPrimary) VALUES (@NewUserId, @BranchId, 1);
        INSERT INTO dbo.UserMfa (UserId, IsEnabled) VALUES (@NewUserId, 0);

        -- Note: New Customer bank accounts are created via AccountOpeningRequests upon BranchManager approval.

        INSERT INTO dbo.AuditEvents (ActorUserId, ActorRoleSnapshot, BranchId, ActionCode, EntityType, EntityId, Outcome, DetailsJson)
        VALUES (@ActorUserId, @RoleName, @BranchId,
                CASE WHEN @RegStatus = 'PendingApproval' THEN 'USER.REGISTERED_PENDING' ELSE 'USER.CREATED' END,
                'User', CAST(@NewUserId AS VARCHAR(50)), 'Success',
                CONCAT('{"username":"', @Username, '","role":"', @RoleName, '","registrationStatus":"', @RegStatus, '"}'));

        COMMIT TRANSACTION;
        SET @StatusCode = 0;
        SET @StatusMessage = CASE WHEN @RegStatus = 'PendingApproval'
                                  THEN 'Registration submitted and pending supervisor/admin approval.'
                                  ELSE 'User registered successfully.' END;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @StatusCode = 2;
        SET @StatusMessage = ERROR_MESSAGE();
    END CATCH
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_GetUserForLogin
    @Username  VARCHAR(80)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT TOP 1
        u.UserId,
        u.Username,
        u.Email,
        u.FullName,
        u.PasswordHash,
        u.PasswordSalt,
        u.PrimaryRoleId,
        r.RoleName,
        u.BranchId,
        b.BranchCode,
        b.BranchName,
        u.IsActive,
        u.FailedLoginCount,
        u.LockedUntilUtc,
        u.LastLoginAtUtc,
        u.MustChangePassword,
        u.RegistrationApprovalStatus,
        u.RegistrationStatus,
        COALESCE(u.RequestedRoleName, r.RoleName) AS RequestedRoleName,
        ISNULL(m.IsEnabled, 0) AS MfaEnabled
    FROM dbo.Users u
    INNER JOIN dbo.Roles r ON u.PrimaryRoleId = r.RoleId
    LEFT JOIN dbo.Branches b ON u.BranchId = b.BranchId
    LEFT JOIN dbo.UserMfa m ON u.UserId = m.UserId
    WHERE u.Username = @Username OR u.Email = @Username;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_RecordLoginAttempt
    @UserId          INT,
    @IsSuccess       BIT,
    @MaxAttempts     INT = 5,
    @LockoutMinutes  INT = 15,
    @SourceIp        VARCHAR(45) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF @IsSuccess = 1
        BEGIN
            UPDATE dbo.Users
            SET FailedLoginCount = 0,
                LockedUntilUtc = NULL,
                LastLoginAtUtc = SYSUTCDATETIME()
            WHERE UserId = @UserId;

            INSERT INTO dbo.AuditEvents (ActorUserId, ActionCode, EntityType, EntityId, Outcome, SourceIp)
            VALUES (@UserId, 'AUTH.LOGIN_SUCCESS', 'User', CAST(@UserId AS VARCHAR(50)), 'Success', @SourceIp);
        END
        ELSE
        BEGIN
            DECLARE @NewCount INT;
            UPDATE dbo.Users
            SET FailedLoginCount = FailedLoginCount + 1,
                @NewCount = FailedLoginCount + 1,
                LockedUntilUtc = CASE WHEN FailedLoginCount + 1 >= @MaxAttempts
                                      THEN DATEADD(MINUTE, @LockoutMinutes, SYSUTCDATETIME())
                                      ELSE LockedUntilUtc END
            WHERE UserId = @UserId;

            INSERT INTO dbo.AuditEvents (ActorUserId, ActionCode, EntityType, EntityId, Outcome, ReasonCode, SourceIp)
            VALUES (@UserId,
                    CASE WHEN @NewCount >= @MaxAttempts THEN 'AUTH.ACCOUNT_LOCKED' ELSE 'AUTH.LOGIN_FAILED' END,
                    'User', CAST(@UserId AS VARCHAR(50)), 'Failure', 'INVALID_CREDENTIALS', @SourceIp);
        END

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_GetUserPermissions
    @UserId  INT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT DISTINCT p.PermissionCode
    FROM dbo.UserRoles ur
    INNER JOIN dbo.RolePermissions rp ON ur.RoleId = rp.RoleId
    INNER JOIN dbo.Permissions p ON rp.PermissionId = p.PermissionId
    WHERE ur.UserId = @UserId
    ORDER BY p.PermissionCode;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_GetAllUsersWithRoles
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        u.UserId,
        u.Username,
        u.Email,
        u.FullName,
        r.RoleName,
        u.BranchId,
        b.BranchCode,
        b.BranchName,
        u.IsActive,
        u.FailedLoginCount,
        u.LockedUntilUtc,
        u.LastLoginAtUtc,
        ISNULL(m.IsEnabled, 0) AS MfaEnabled,
        u.CreatedAtUtc
    FROM dbo.Users u
    INNER JOIN dbo.Roles r ON u.PrimaryRoleId = r.RoleId
    LEFT JOIN dbo.Branches b ON u.BranchId = b.BranchId
    LEFT JOIN dbo.UserMfa m ON u.UserId = m.UserId
    ORDER BY u.UserId;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_AssignUserRole
    @TargetUserId   INT,
    @RoleName       VARCHAR(50),
    @ActorUserId    INT,
    @StatusCode     INT OUTPUT,
    @StatusMessage  VARCHAR(255) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @RoleId INT = (SELECT RoleId FROM dbo.Roles WHERE RoleName = @RoleName);
    IF @RoleId IS NULL
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Role not found.';
        RETURN;
    END

    IF NOT EXISTS (SELECT 1 FROM dbo.Users WHERE UserId = @TargetUserId)
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Target user not found.';
        RETURN;
    END

    BEGIN TRY
        BEGIN TRANSACTION;

        UPDATE dbo.Users SET PrimaryRoleId = @RoleId WHERE UserId = @TargetUserId;

        DELETE FROM dbo.UserRoles WHERE UserId = @TargetUserId;
        INSERT INTO dbo.UserRoles (UserId, RoleId) VALUES (@TargetUserId, @RoleId);

        INSERT INTO dbo.AuditEvents (ActorUserId, ActionCode, EntityType, EntityId, Outcome, DetailsJson)
        VALUES (@ActorUserId, 'ROLE.ASSIGNED', 'User', CAST(@TargetUserId AS VARCHAR(50)), 'Success',
                CONCAT('{"role":"', @RoleName, '"}'));

        COMMIT TRANSACTION;
        SET @StatusCode = 0;
        SET @StatusMessage = 'Role assigned successfully.';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @StatusCode = 2;
        SET @StatusMessage = ERROR_MESSAGE();
    END CATCH
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_ToggleUserStatus
    @TargetUserId   INT,
    @IsActive       BIT,
    @ActorUserId    INT,
    @StatusCode     INT OUTPUT,
    @StatusMessage  VARCHAR(255) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @TargetUserId = @ActorUserId AND @IsActive = 0
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Administrators cannot disable their own account.';
        RETURN;
    END

    IF NOT EXISTS (SELECT 1 FROM dbo.Users WHERE UserId = @TargetUserId)
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Target user not found.';
        RETURN;
    END

    BEGIN TRY
        BEGIN TRANSACTION;

        UPDATE dbo.Users
        SET IsActive = @IsActive,
            FailedLoginCount = CASE WHEN @IsActive = 1 THEN 0 ELSE FailedLoginCount END,
            LockedUntilUtc = CASE WHEN @IsActive = 1 THEN NULL ELSE LockedUntilUtc END
        WHERE UserId = @TargetUserId;

        INSERT INTO dbo.AuditEvents (ActorUserId, ActionCode, EntityType, EntityId, Outcome)
        VALUES (@ActorUserId, CASE WHEN @IsActive = 1 THEN 'USER.ENABLED' ELSE 'USER.DISABLED' END,
                'User', CAST(@TargetUserId AS VARCHAR(50)), 'Success');

        COMMIT TRANSACTION;
        SET @StatusCode = 0;
        SET @StatusMessage = CASE WHEN @IsActive = 1 THEN 'User enabled.' ELSE 'User disabled.' END;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @StatusCode = 2;
        SET @StatusMessage = ERROR_MESSAGE();
    END CATCH
END;
GO

-- =================================================================================================
-- 7. MFA STORED PROCEDURES
-- =================================================================================================

CREATE OR ALTER PROCEDURE dbo.usp_BeginMfaEnrollment
    @UserId           INT,
    @ChallengeId      UNIQUEIDENTIFIER,
    @SecretEncrypted  NVARCHAR(512),
    @ExpiresAtUtc     DATETIME2(3)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        UPDATE dbo.MfaEnrollmentChallenges
        SET ConsumedAtUtc = SYSUTCDATETIME()
        WHERE UserId = @UserId AND ConsumedAtUtc IS NULL;

        INSERT INTO dbo.MfaEnrollmentChallenges (ChallengeId, UserId, SecretEncrypted, ExpiresAtUtc)
        VALUES (@ChallengeId, @UserId, @SecretEncrypted, @ExpiresAtUtc);

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_ConfirmMfaEnrollment
    @UserId        INT,
    @ChallengeId   UNIQUEIDENTIFIER,
    @TimeStep      BIGINT,
    @StatusCode    INT OUTPUT,
    @StatusMessage VARCHAR(255) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @SecretEncrypted NVARCHAR(512), @ExpiresAtUtc DATETIME2(3), @ConsumedAtUtc DATETIME2(3);

    SELECT @SecretEncrypted = SecretEncrypted,
           @ExpiresAtUtc = ExpiresAtUtc,
           @ConsumedAtUtc = ConsumedAtUtc
    FROM dbo.MfaEnrollmentChallenges
    WHERE ChallengeId = @ChallengeId AND UserId = @UserId;

    IF @SecretEncrypted IS NULL OR @ConsumedAtUtc IS NOT NULL OR @ExpiresAtUtc < SYSUTCDATETIME()
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Enrollment challenge is invalid or expired.';
        RETURN;
    END

    BEGIN TRY
        BEGIN TRANSACTION;

        UPDATE dbo.MfaEnrollmentChallenges
        SET ConsumedAtUtc = SYSUTCDATETIME()
        WHERE ChallengeId = @ChallengeId;

        MERGE dbo.UserMfa AS target
        USING (SELECT @UserId AS UserId) AS src
        ON target.UserId = src.UserId
        WHEN MATCHED THEN
            UPDATE SET IsEnabled = 1,
                       SecretEncrypted = @SecretEncrypted,
                       LastAcceptedTimeStep = @TimeStep,
                       EnabledAtUtc = COALESCE(EnabledAtUtc, SYSUTCDATETIME()),
                       UpdatedAtUtc = SYSUTCDATETIME(),
                       FailedAttemptCount = 0,
                       LockedUntilUtc = NULL
        WHEN NOT MATCHED THEN
            INSERT (UserId, IsEnabled, SecretEncrypted, LastAcceptedTimeStep, EnabledAtUtc, UpdatedAtUtc)
            VALUES (@UserId, 1, @SecretEncrypted, @TimeStep, SYSUTCDATETIME(), SYSUTCDATETIME());

        INSERT INTO dbo.AuditEvents (ActorUserId, ActionCode, EntityType, EntityId, Outcome)
        VALUES (@UserId, 'MFA.ENROLLED', 'User', CAST(@UserId AS VARCHAR(50)), 'Success');

        COMMIT TRANSACTION;
        SET @StatusCode = 0;
        SET @StatusMessage = 'MFA enabled successfully.';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @StatusCode = 2;
        SET @StatusMessage = ERROR_MESSAGE();
    END CATCH
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_GetUserMfaState
    @UserId  INT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        m.UserId,
        m.IsEnabled,
        m.SecretEncrypted,
        m.LastAcceptedTimeStep,
        m.EnabledAtUtc,
        m.UpdatedAtUtc,
        m.FailedAttemptCount,
        m.LockedUntilUtc,
        (SELECT TOP 1 ChallengeId FROM dbo.MfaEnrollmentChallenges c
         WHERE c.UserId = m.UserId AND c.ConsumedAtUtc IS NULL AND c.ExpiresAtUtc > SYSUTCDATETIME()
         ORDER BY c.ExpiresAtUtc DESC) AS PendingChallengeId,
        (SELECT TOP 1 SecretEncrypted FROM dbo.MfaEnrollmentChallenges c
         WHERE c.UserId = m.UserId AND c.ConsumedAtUtc IS NULL AND c.ExpiresAtUtc > SYSUTCDATETIME()
         ORDER BY c.ExpiresAtUtc DESC) AS PendingSecretEncrypted
    FROM dbo.UserMfa m
    WHERE m.UserId = @UserId;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_UpdateMfaTimeStep
    @UserId    INT,
    @TimeStep  BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    UPDATE dbo.UserMfa
    SET LastAcceptedTimeStep = @TimeStep,
        FailedAttemptCount = 0,
        LockedUntilUtc = NULL,
        UpdatedAtUtc = SYSUTCDATETIME()
    WHERE UserId = @UserId AND LastAcceptedTimeStep < @TimeStep;

    INSERT INTO dbo.AuditEvents (ActorUserId, ActionCode, EntityType, EntityId, Outcome)
    VALUES (@UserId, 'MFA.VERIFIED', 'User', CAST(@UserId AS VARCHAR(50)), 'Success');
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_RecordMfaFailure
    @UserId          INT,
    @MaxAttempts     INT = 5,
    @LockoutMinutes  INT = 10
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    UPDATE dbo.UserMfa
    SET FailedAttemptCount = FailedAttemptCount + 1,
        LockedUntilUtc = CASE WHEN FailedAttemptCount + 1 >= @MaxAttempts
                              THEN DATEADD(MINUTE, @LockoutMinutes, SYSUTCDATETIME())
                              ELSE LockedUntilUtc END,
        UpdatedAtUtc = SYSUTCDATETIME()
    WHERE UserId = @UserId;

    INSERT INTO dbo.AuditEvents (ActorUserId, ActionCode, EntityType, EntityId, Outcome, ReasonCode)
    VALUES (@UserId, 'MFA.FAILED', 'User', CAST(@UserId AS VARCHAR(50)), 'Failure', 'INVALID_TOTP');
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_SaveRecoveryCodes
    @UserId      INT,
    @CodeHashes  NVARCHAR(MAX) -- Comma-separated SHA-256 hashes
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        DELETE FROM dbo.MfaRecoveryCodes WHERE UserId = @UserId AND ConsumedAtUtc IS NULL;

        INSERT INTO dbo.MfaRecoveryCodes (UserId, CodeHash)
        SELECT @UserId, LTRIM(RTRIM(value))
        FROM STRING_SPLIT(@CodeHashes, ',')
        WHERE LTRIM(RTRIM(value)) <> '';

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_ConsumeRecoveryCode
    @UserId      INT,
    @CodeHash    VARCHAR(128),
    @IsConsumed  BIT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @IsConsumed = 0;

    DECLARE @RecoveryCodeId BIGINT;
    SELECT TOP 1 @RecoveryCodeId = RecoveryCodeId
    FROM dbo.MfaRecoveryCodes WITH (UPDLOCK, HOLDLOCK)
    WHERE UserId = @UserId AND CodeHash = @CodeHash AND ConsumedAtUtc IS NULL;

    IF @RecoveryCodeId IS NOT NULL
    BEGIN
        UPDATE dbo.MfaRecoveryCodes
        SET ConsumedAtUtc = SYSUTCDATETIME()
        WHERE RecoveryCodeId = @RecoveryCodeId;

        UPDATE dbo.UserMfa
        SET FailedAttemptCount = 0,
            LockedUntilUtc = NULL,
            UpdatedAtUtc = SYSUTCDATETIME()
        WHERE UserId = @UserId;

        INSERT INTO dbo.AuditEvents (ActorUserId, ActionCode, EntityType, EntityId, Outcome)
        VALUES (@UserId, 'MFA.RECOVERY_CODE_USED', 'User', CAST(@UserId AS VARCHAR(50)), 'Success');

        SET @IsConsumed = 1;
    END
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_DisableMfa
    @TargetUserId   INT,
    @ActorUserId    INT,
    @StatusCode     INT OUTPUT,
    @StatusMessage  VARCHAR(255) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        UPDATE dbo.UserMfa
        SET IsEnabled = 0,
            SecretEncrypted = NULL,
            LastAcceptedTimeStep = 0,
            FailedAttemptCount = 0,
            LockedUntilUtc = NULL,
            UpdatedAtUtc = SYSUTCDATETIME()
        WHERE UserId = @TargetUserId;

        DELETE FROM dbo.MfaRecoveryCodes WHERE UserId = @TargetUserId AND ConsumedAtUtc IS NULL;

        INSERT INTO dbo.AuditEvents (ActorUserId, ActionCode, EntityType, EntityId, Outcome)
        VALUES (@ActorUserId, 'MFA.DISABLED', 'User', CAST(@TargetUserId AS VARCHAR(50)), 'Success');

        COMMIT TRANSACTION;
        SET @StatusCode = 0;
        SET @StatusMessage = 'MFA disabled.';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @StatusCode = 2;
        SET @StatusMessage = ERROR_MESSAGE();
    END CATCH
END;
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

CREATE OR ALTER PROCEDURE dbo.usp_PostLedgerTransaction
    @SourceAccountId     INT,
    @TargetAccountId     INT = NULL,
    @TxnType             VARCHAR(20),       -- 'Deposit', 'Withdrawal', 'Transfer'
    @Amount              DECIMAL(19,4),
    @Currency            VARCHAR(10) = 'INR',
    @Remarks             NVARCHAR(255) = NULL,
    @InitiatedByUserId   INT,
    @IdempotencyKey      VARCHAR(100) = NULL,
    @RequestFingerprint  VARCHAR(128) = NULL,
    @SourceIp            VARCHAR(45) = NULL,
    @TransactionId       BIGINT OUTPUT,
    @ReferenceNo         VARCHAR(50) OUTPUT,
    @StatusCode          INT OUTPUT,        -- 0 = Success, 1 = Business Rule Violation, 2 = Error
    @StatusMessage       VARCHAR(255) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @TransactionId = NULL;
    SET @ReferenceNo = '';

    IF @Amount <= 0
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Amount must be strictly greater than zero.';
        RETURN;
    END

    IF @TxnType NOT IN ('Deposit', 'Withdrawal', 'Transfer')
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Invalid transaction type.';
        RETURN;
    END

    IF @TxnType = 'Transfer' AND (@TargetAccountId IS NULL OR @TargetAccountId = @SourceAccountId)
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Transfer requires a valid distinct target account.';
        RETURN;
    END

    -- Customer self-service enforcement: only Transfer from own account
    IF @InitiatedByUserId IS NOT NULL
    BEGIN
        DECLARE @InitiatorRole VARCHAR(50);
        SELECT @InitiatorRole = r.RoleName
        FROM dbo.Users u
        INNER JOIN dbo.Roles r ON u.PrimaryRoleId = r.RoleId
        WHERE u.UserId = @InitiatedByUserId;

        IF @InitiatorRole = 'Customer'
        BEGIN
            IF @TxnType <> 'Transfer'
            BEGIN
                SET @StatusCode = 1;
                SET @StatusMessage = 'Customers can only initiate Transfer transactions.';
                RETURN;
            END

            IF NOT EXISTS (
                SELECT 1
                FROM dbo.Accounts a
                INNER JOIN dbo.Customers c ON a.CustomerId = c.CustomerId
                WHERE a.AccountId = @SourceAccountId AND c.UserId = @InitiatedByUserId
            )
            BEGIN
                SET @StatusCode = 1;
                SET @StatusMessage = 'Access Denied: Customers can only transfer from their own accounts.';
                RETURN;
            END
        END
    END

    -- Idempotency Replay Check
    IF @IdempotencyKey IS NOT NULL AND @InitiatedByUserId IS NOT NULL
    BEGIN
        DECLARE @ExistingTxnId BIGINT, @ExistingRef VARCHAR(50), @ExistingFp VARCHAR(128), @ExistingStatus VARCHAR(30);
        SELECT @ExistingTxnId = TransactionId,
               @ExistingRef = ReferenceNo,
               @ExistingFp = RequestFingerprint,
               @ExistingStatus = TransactionStatus
        FROM dbo.TransactionHeaders
        WHERE InitiatedByUserId = @InitiatedByUserId AND IdempotencyKey = @IdempotencyKey;

        IF @ExistingTxnId IS NOT NULL
        BEGIN
            IF @RequestFingerprint IS NOT NULL AND @ExistingFp IS NOT NULL AND @RequestFingerprint <> @ExistingFp
            BEGIN
                SET @StatusCode = 1;
                SET @StatusMessage = 'Idempotency conflict: key reused with different request parameters.';
                RETURN;
            END

            SET @TransactionId = @ExistingTxnId;
            SET @ReferenceNo = @ExistingRef;
            SET @StatusCode = 0;
            SET @StatusMessage = CONCAT('Idempotent replay: ', @ExistingRef, ' (', @ExistingStatus, ').');
            RETURN;
        END
    END

    DECLARE @GlAccountId INT = (SELECT TOP 1 AccountId FROM dbo.Accounts WHERE AccountNumber = 'GL-VAULT-DEL01');

    BEGIN TRY
        BEGIN TRANSACTION;

        -- Deterministic ascending AccountId locking to prevent deadlocks
        DECLARE @FirstLockId INT, @SecondLockId INT;
        IF @TargetAccountId IS NOT NULL AND @TargetAccountId < @SourceAccountId
        BEGIN
            SET @FirstLockId = @TargetAccountId;
            SET @SecondLockId = @SourceAccountId;
        END
        ELSE
        BEGIN
            SET @FirstLockId = @SourceAccountId;
            SET @SecondLockId = @TargetAccountId;
        END

        DECLARE @LockDummy INT;
        SELECT @LockDummy = AccountId FROM dbo.Accounts WITH (UPDLOCK, HOLDLOCK) WHERE AccountId = @FirstLockId;
        IF @SecondLockId IS NOT NULL AND @SecondLockId <> @FirstLockId
            SELECT @LockDummy = AccountId FROM dbo.Accounts WITH (UPDLOCK, HOLDLOCK) WHERE AccountId = @SecondLockId;
        IF @TxnType IN ('Deposit', 'Withdrawal') AND @GlAccountId IS NOT NULL
            SELECT @LockDummy = AccountId FROM dbo.Accounts WITH (UPDLOCK, HOLDLOCK) WHERE AccountId = @GlAccountId;

        -- Fetch Source Account
        DECLARE @SrcBalance DECIMAL(19,4), @SrcLimit DECIMAL(19,4), @SrcStatus VARCHAR(20), @SrcBranchId INT, @SrcAccNo VARCHAR(20);
        SELECT @SrcBalance = CAST(Balance AS DECIMAL(19,4)),
               @SrcLimit = CAST(DailyWithdrawalLimit AS DECIMAL(19,4)),
               @SrcStatus = AccountStatus,
               @SrcBranchId = BranchId,
               @SrcAccNo = AccountNumber
        FROM dbo.Accounts
        WHERE AccountId = @SourceAccountId;

        IF @SrcStatus IS NULL
        BEGIN
            ROLLBACK TRANSACTION;
            SET @StatusCode = 1;
            SET @StatusMessage = 'Source account not found.';
            RETURN;
        END

        IF @SrcStatus <> 'Active' OR @SrcAccNo = 'GL-VAULT-DEL01'
        BEGIN
            ROLLBACK TRANSACTION;
            SET @StatusCode = 1;
            SET @StatusMessage = CONCAT('Source account is ', @SrcStatus, ' and cannot transact.');
            RETURN;
        END

        -- Fetch Target Account if Transfer
        IF @TxnType = 'Transfer'
        BEGIN
            DECLARE @TgtStatus VARCHAR(20), @TgtAccNo VARCHAR(20);
            SELECT @TgtStatus = AccountStatus, @TgtAccNo = AccountNumber
            FROM dbo.Accounts
            WHERE AccountId = @TargetAccountId;

            IF @TgtStatus IS NULL OR @TgtStatus <> 'Active' OR @TgtAccNo = 'GL-VAULT-DEL01'
            BEGIN
                ROLLBACK TRANSACTION;
                SET @StatusCode = 1;
                SET @StatusMessage = 'Target account is missing or not Active.';
                RETURN;
            END
        END

        -- Balance & Daily Limit checks for Debits
        IF @TxnType IN ('Withdrawal', 'Transfer')
        BEGIN
            DECLARE @TodayUsed DECIMAL(19,4) = 0;
            SELECT @TodayUsed = ISNULL(SUM(Amount), 0)
            FROM dbo.TransactionHeaders
            WHERE SourceAccountId = @SourceAccountId
              AND TxnType IN ('Withdrawal', 'Transfer')
              AND TransactionStatus IN ('Posted', 'PendingApproval')
              AND CAST(CreatedAtUtc AS DATE) = CAST(SYSUTCDATETIME() AS DATE);

            IF (@TodayUsed + @Amount) > @SrcLimit
            BEGIN
                ROLLBACK TRANSACTION;
                SET @StatusCode = 1;
                SET @StatusMessage = 'Daily withdrawal/transfer limit exceeded.';
                RETURN;
            END

            IF @SrcBalance < @Amount
            BEGIN
                ROLLBACK TRANSACTION;
                SET @StatusCode = 1;
                SET @StatusMessage = 'Insufficient balance.';
                RETURN;
            END
        END

        -- High-Value AML / Maker-Checker Threshold (> 50,000)
        DECLARE @IsHighValue BIT = CASE WHEN @Amount > 50000.0000 THEN 1 ELSE 0 END;
        DECLARE @TxnStatus VARCHAR(30) = CASE WHEN @IsHighValue = 1 THEN 'PendingApproval' ELSE 'Posted' END;
        DECLARE @AppStatus VARCHAR(30) = CASE WHEN @IsHighValue = 1 THEN 'Flagged' ELSE 'Posted' END;
        DECLARE @RiskStatus VARCHAR(30) = CASE WHEN @IsHighValue = 1 THEN 'Flagged' ELSE 'Normal' END;

        SET @ReferenceNo = CONCAT('VP-', FORMAT(SYSUTCDATETIME(), 'yyyyMMddHHmmss'), '-', RIGHT(CAST(ABS(CHECKSUM(NEWID())) AS VARCHAR(20)), 4));

        INSERT INTO dbo.TransactionHeaders (
            ReferenceNo, IdempotencyKey, RequestFingerprint, BranchId, SourceAccountId, TargetAccountId,
            TxnType, Amount, Currency, TransactionStatus, ApprovalStatus, RiskStatus,
            InitiatedByUserId, Remarks, CompletedAtUtc
        )
        VALUES (
            @ReferenceNo, @IdempotencyKey, @RequestFingerprint, @SrcBranchId, @SourceAccountId, @TargetAccountId,
            @TxnType, @Amount, @Currency, @TxnStatus, @AppStatus, @RiskStatus,
            @InitiatedByUserId, @Remarks, CASE WHEN @IsHighValue = 0 THEN SYSUTCDATETIME() ELSE NULL END
        );

        SET @TransactionId = SCOPE_IDENTITY();

        IF @IsHighValue = 1
        BEGIN
            INSERT INTO dbo.RiskCases (TransactionId, RiskReason, CaseStatus)
            VALUES (@TransactionId, N'High-value transaction exceeding 50,000 INR requires maker-checker approval.', 'Open');
        END
        ELSE
        BEGIN
            -- Post Double-Entry Ledger & Update Account Balances
            IF @TxnType = 'Deposit'
            BEGIN
                UPDATE dbo.Accounts
                SET Balance = Balance + CAST(@Amount AS DECIMAL(18,2)),
                    AvailableBalance = ISNULL(AvailableBalance, Balance) + @Amount
                WHERE AccountId = @SourceAccountId;

                IF @GlAccountId IS NOT NULL
                    INSERT INTO dbo.LedgerEntries (TransactionId, AccountId, DebitAmount, CreditAmount, EntrySequence)
                    VALUES (@TransactionId, @GlAccountId, @Amount, 0, 1);

                INSERT INTO dbo.LedgerEntries (TransactionId, AccountId, DebitAmount, CreditAmount, EntrySequence)
                VALUES (@TransactionId, @SourceAccountId, 0, @Amount, 2);
            END
            ELSE IF @TxnType = 'Withdrawal'
            BEGIN
                UPDATE dbo.Accounts
                SET Balance = Balance - CAST(@Amount AS DECIMAL(18,2)),
                    AvailableBalance = ISNULL(AvailableBalance, Balance) - @Amount
                WHERE AccountId = @SourceAccountId;

                INSERT INTO dbo.LedgerEntries (TransactionId, AccountId, DebitAmount, CreditAmount, EntrySequence)
                VALUES (@TransactionId, @SourceAccountId, @Amount, 0, 1);

                IF @GlAccountId IS NOT NULL
                    INSERT INTO dbo.LedgerEntries (TransactionId, AccountId, DebitAmount, CreditAmount, EntrySequence)
                    VALUES (@TransactionId, @GlAccountId, 0, @Amount, 2);
            END
            ELSE IF @TxnType = 'Transfer'
            BEGIN
                UPDATE dbo.Accounts
                SET Balance = Balance - CAST(@Amount AS DECIMAL(18,2)),
                    AvailableBalance = ISNULL(AvailableBalance, Balance) - @Amount
                WHERE AccountId = @SourceAccountId;

                UPDATE dbo.Accounts
                SET Balance = Balance + CAST(@Amount AS DECIMAL(18,2)),
                    AvailableBalance = ISNULL(AvailableBalance, Balance) + @Amount
                WHERE AccountId = @TargetAccountId;

                INSERT INTO dbo.LedgerEntries (TransactionId, AccountId, DebitAmount, CreditAmount, EntrySequence)
                VALUES (@TransactionId, @SourceAccountId, @Amount, 0, 1),
                       (@TransactionId, @TargetAccountId, 0, @Amount, 2);
            END
        END

        INSERT INTO dbo.AuditEvents (ActorUserId, BranchId, ActionCode, EntityType, EntityId, Outcome, SourceIp, DetailsJson)
        VALUES (@InitiatedByUserId, @SrcBranchId,
                CASE WHEN @IsHighValue = 1 THEN 'TXN.FLAGGED_FOR_APPROVAL' ELSE 'TXN.POSTED' END,
                'TransactionHeader', CAST(@TransactionId AS VARCHAR(50)), 'Success', @SourceIp,
                CONCAT('{"ref":"', @ReferenceNo, '","type":"', @TxnType, '","amount":', @Amount, '}'));

        COMMIT TRANSACTION;
        SET @StatusCode = 0;
        SET @StatusMessage = CASE WHEN @IsHighValue = 1
                                  THEN CONCAT('Transaction ', @ReferenceNo, ' flagged for Supervisor approval.')
                                  ELSE CONCAT('Transaction ', @ReferenceNo, ' posted successfully.') END;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @StatusCode = 2;
        SET @StatusMessage = ERROR_MESSAGE();
    END CATCH
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_ApproveOrRejectTransaction
    @TransactionId  BIGINT,
    @ActorUserId    INT,
    @Decision       VARCHAR(20),      -- 'Approve', 'Reject'
    @Reason         NVARCHAR(255) = NULL,
    @SourceIp       VARCHAR(45) = NULL,
    @StatusCode     INT OUTPUT,
    @StatusMessage  VARCHAR(255) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @Decision NOT IN ('Approve', 'Reject')
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Decision must be Approve or Reject.';
        RETURN;
    END

    DECLARE @GlAccountId INT = (SELECT TOP 1 AccountId FROM dbo.Accounts WHERE AccountNumber = 'GL-VAULT-DEL01');

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @SourceAccountId INT, @TargetAccountId INT, @TxnType VARCHAR(20),
                @Amount DECIMAL(19,4), @TxnStatus VARCHAR(30), @InitiatedBy INT,
                @BranchId INT, @RefNo VARCHAR(50);

        SELECT @SourceAccountId = SourceAccountId,
               @TargetAccountId = TargetAccountId,
               @TxnType = TxnType,
               @Amount = Amount,
               @TxnStatus = TransactionStatus,
               @InitiatedBy = InitiatedByUserId,
               @BranchId = BranchId,
               @RefNo = ReferenceNo
        FROM dbo.TransactionHeaders WITH (UPDLOCK, HOLDLOCK)
        WHERE TransactionId = @TransactionId;

        IF @TxnStatus IS NULL
        BEGIN
            ROLLBACK TRANSACTION;
            SET @StatusCode = 1;
            SET @StatusMessage = 'Transaction not found.';
            RETURN;
        END

        IF @TxnStatus <> 'PendingApproval'
        BEGIN
            ROLLBACK TRANSACTION;
            SET @StatusCode = 1;
            SET @StatusMessage = CONCAT('Transaction is already in state: ', @TxnStatus);
            RETURN;
        END

        -- Maker-Checker Enforcement
        IF @InitiatedBy IS NOT NULL AND @InitiatedBy = @ActorUserId
        BEGIN
            ROLLBACK TRANSACTION;
            SET @StatusCode = 1;
            SET @StatusMessage = 'Maker-Checker Violation: Initiator cannot approve or reject their own transaction.';
            RETURN;
        END

        IF @Decision = 'Reject'
        BEGIN
            UPDATE dbo.TransactionHeaders
            SET TransactionStatus = 'Rejected',
                ApprovalStatus = 'Rejected',
                RiskStatus = 'Rejected',
                ApprovedByUserId = @ActorUserId,
                CompletedAtUtc = SYSUTCDATETIME()
            WHERE TransactionId = @TransactionId;

            UPDATE dbo.RiskCases
            SET CaseStatus = 'Rejected',
                AssignedToUserId = @ActorUserId,
                ResolutionNotes = @Reason,
                ResolvedAtUtc = SYSUTCDATETIME()
            WHERE TransactionId = @TransactionId AND CaseStatus = 'Open';
        END
        ELSE
        BEGIN
            -- Deterministic ascending AccountId lock
            DECLARE @FirstLockId INT = CASE WHEN @TargetAccountId IS NOT NULL AND @TargetAccountId < @SourceAccountId THEN @TargetAccountId ELSE @SourceAccountId END;
            DECLARE @SecondLockId INT = CASE WHEN @TargetAccountId IS NOT NULL AND @TargetAccountId < @SourceAccountId THEN @SourceAccountId ELSE @TargetAccountId END;
            DECLARE @Dummy INT;

            SELECT @Dummy = AccountId FROM dbo.Accounts WITH (UPDLOCK, HOLDLOCK) WHERE AccountId = @FirstLockId;
            IF @SecondLockId IS NOT NULL AND @SecondLockId <> @FirstLockId
                SELECT @Dummy = AccountId FROM dbo.Accounts WITH (UPDLOCK, HOLDLOCK) WHERE AccountId = @SecondLockId;
            IF @TxnType IN ('Deposit', 'Withdrawal') AND @GlAccountId IS NOT NULL
                SELECT @Dummy = AccountId FROM dbo.Accounts WITH (UPDLOCK, HOLDLOCK) WHERE AccountId = @GlAccountId;

            DECLARE @SrcBal DECIMAL(19,4), @SrcStat VARCHAR(20);
            SELECT @SrcBal = CAST(Balance AS DECIMAL(19,4)), @SrcStat = AccountStatus
            FROM dbo.Accounts WHERE AccountId = @SourceAccountId;

            IF @SrcStat <> 'Active'
            BEGIN
                ROLLBACK TRANSACTION;
                SET @StatusCode = 1;
                SET @StatusMessage = 'Source account is no longer Active.';
                RETURN;
            END

            IF @TxnType IN ('Withdrawal', 'Transfer') AND @SrcBal < @Amount
            BEGIN
                ROLLBACK TRANSACTION;
                SET @StatusCode = 1;
                SET @StatusMessage = 'Insufficient balance at approval time.';
                RETURN;
            END

            IF @TxnType = 'Deposit'
            BEGIN
                UPDATE dbo.Accounts
                SET Balance = Balance + CAST(@Amount AS DECIMAL(18,2)),
                    AvailableBalance = ISNULL(AvailableBalance, Balance) + @Amount
                WHERE AccountId = @SourceAccountId;

                IF @GlAccountId IS NOT NULL
                    INSERT INTO dbo.LedgerEntries (TransactionId, AccountId, DebitAmount, CreditAmount, EntrySequence)
                    VALUES (@TransactionId, @GlAccountId, @Amount, 0, 1);

                INSERT INTO dbo.LedgerEntries (TransactionId, AccountId, DebitAmount, CreditAmount, EntrySequence)
                VALUES (@TransactionId, @SourceAccountId, 0, @Amount, 2);
            END
            ELSE IF @TxnType = 'Withdrawal'
            BEGIN
                UPDATE dbo.Accounts
                SET Balance = Balance - CAST(@Amount AS DECIMAL(18,2)),
                    AvailableBalance = ISNULL(AvailableBalance, Balance) - @Amount
                WHERE AccountId = @SourceAccountId;

                INSERT INTO dbo.LedgerEntries (TransactionId, AccountId, DebitAmount, CreditAmount, EntrySequence)
                VALUES (@TransactionId, @SourceAccountId, @Amount, 0, 1);

                IF @GlAccountId IS NOT NULL
                    INSERT INTO dbo.LedgerEntries (TransactionId, AccountId, DebitAmount, CreditAmount, EntrySequence)
                    VALUES (@TransactionId, @GlAccountId, 0, @Amount, 2);
            END
            ELSE IF @TxnType = 'Transfer'
            BEGIN
                UPDATE dbo.Accounts
                SET Balance = Balance - CAST(@Amount AS DECIMAL(18,2)),
                    AvailableBalance = ISNULL(AvailableBalance, Balance) - @Amount
                WHERE AccountId = @SourceAccountId;

                UPDATE dbo.Accounts
                SET Balance = Balance + CAST(@Amount AS DECIMAL(18,2)),
                    AvailableBalance = ISNULL(AvailableBalance, Balance) + @Amount
                WHERE AccountId = @TargetAccountId;

                INSERT INTO dbo.LedgerEntries (TransactionId, AccountId, DebitAmount, CreditAmount, EntrySequence)
                VALUES (@TransactionId, @SourceAccountId, @Amount, 0, 1),
                       (@TransactionId, @TargetAccountId, 0, @Amount, 2);
            END

            UPDATE dbo.TransactionHeaders
            SET TransactionStatus = 'Posted',
                ApprovalStatus = 'Approved',
                RiskStatus = 'Cleared',
                ApprovedByUserId = @ActorUserId,
                CompletedAtUtc = SYSUTCDATETIME()
            WHERE TransactionId = @TransactionId;

            UPDATE dbo.RiskCases
            SET CaseStatus = 'Resolved',
                AssignedToUserId = @ActorUserId,
                ResolutionNotes = @Reason,
                ResolvedAtUtc = SYSUTCDATETIME()
            WHERE TransactionId = @TransactionId AND CaseStatus = 'Open';
        END

        INSERT INTO dbo.TransactionApprovals (TransactionId, ActorUserId, Decision, Reason)
        VALUES (@TransactionId, @ActorUserId, @Decision, @Reason);

        INSERT INTO dbo.AuditEvents (ActorUserId, BranchId, ActionCode, EntityType, EntityId, Outcome, SourceIp, DetailsJson)
        VALUES (@ActorUserId, @BranchId,
                CASE WHEN @Decision = 'Approve' THEN 'TXN.APPROVED' ELSE 'TXN.REJECTED' END,
                'TransactionHeader', CAST(@TransactionId AS VARCHAR(50)), 'Success', @SourceIp,
                CONCAT('{"ref":"', @RefNo, '","decision":"', @Decision, '"}'));

        COMMIT TRANSACTION;
        SET @StatusCode = 0;
        SET @StatusMessage = CONCAT('Transaction ', @RefNo, ' ', LOWER(@Decision), 'd.');
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @StatusCode = 2;
        SET @StatusMessage = ERROR_MESSAGE();
    END CATCH
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_ReverseTransaction
    @TransactionId            BIGINT,
    @ActorUserId              INT,
    @Reason                   NVARCHAR(255) = NULL,
    @SourceIp                 VARCHAR(45) = NULL,
    @ReversalTransactionId    BIGINT OUTPUT,
    @StatusCode               INT OUTPUT,
    @StatusMessage            VARCHAR(255) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @ReversalTransactionId = NULL;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @SourceAccountId INT, @TargetAccountId INT, @TxnType VARCHAR(20),
                @Amount DECIMAL(19,4), @Currency VARCHAR(10), @TxnStatus VARCHAR(30),
                @InitiatedBy INT, @BranchId INT, @RefNo VARCHAR(50), @AlreadyReversed BIGINT;

        SELECT @SourceAccountId = SourceAccountId,
               @TargetAccountId = TargetAccountId,
               @TxnType = TxnType,
               @Amount = Amount,
               @Currency = Currency,
               @TxnStatus = TransactionStatus,
               @InitiatedBy = InitiatedByUserId,
               @BranchId = BranchId,
               @RefNo = ReferenceNo,
               @AlreadyReversed = ReversedByTransactionId
        FROM dbo.TransactionHeaders WITH (UPDLOCK, HOLDLOCK)
        WHERE TransactionId = @TransactionId;

        IF @TxnStatus IS NULL
        BEGIN
            ROLLBACK TRANSACTION;
            SET @StatusCode = 1;
            SET @StatusMessage = 'Transaction not found.';
            RETURN;
        END

        IF @TxnStatus <> 'Posted' OR @AlreadyReversed IS NOT NULL
        BEGIN
            ROLLBACK TRANSACTION;
            SET @StatusCode = 1;
            SET @StatusMessage = 'Only Posted, unreversed transactions can be reversed.';
            RETURN;
        END

        IF @InitiatedBy IS NOT NULL AND @InitiatedBy = @ActorUserId
        BEGIN
            ROLLBACK TRANSACTION;
            SET @StatusCode = 1;
            SET @StatusMessage = 'Maker-Checker Violation: Initiator cannot reverse their own transaction.';
            RETURN;
        END

        -- Deterministic ascending AccountId lock
        DECLARE @GlAccountId INT = (SELECT TOP 1 AccountId FROM dbo.Accounts WHERE AccountNumber = 'GL-VAULT-DEL01');
        DECLARE @FirstLockId INT = CASE WHEN @TargetAccountId IS NOT NULL AND @TargetAccountId < @SourceAccountId THEN @TargetAccountId ELSE @SourceAccountId END;
        DECLARE @SecondLockId INT = CASE WHEN @TargetAccountId IS NOT NULL AND @TargetAccountId < @SourceAccountId THEN @SourceAccountId ELSE @TargetAccountId END;
        DECLARE @Dummy INT;

        SELECT @Dummy = AccountId FROM dbo.Accounts WITH (UPDLOCK, HOLDLOCK) WHERE AccountId = @FirstLockId;
        IF @SecondLockId IS NOT NULL AND @SecondLockId <> @FirstLockId
            SELECT @Dummy = AccountId FROM dbo.Accounts WITH (UPDLOCK, HOLDLOCK) WHERE AccountId = @SecondLockId;
        IF @TxnType IN ('Deposit', 'Withdrawal') AND @GlAccountId IS NOT NULL
            SELECT @Dummy = AccountId FROM dbo.Accounts WITH (UPDLOCK, HOLDLOCK) WHERE AccountId = @GlAccountId;

        DECLARE @RevRefNo VARCHAR(50) = CONCAT('REV-', @RefNo);

        INSERT INTO dbo.TransactionHeaders (
            ReferenceNo, BranchId, SourceAccountId, TargetAccountId, TxnType, Amount, Currency,
            TransactionStatus, ApprovalStatus, RiskStatus, InitiatedByUserId, ApprovedByUserId,
            Remarks, CompletedAtUtc
        )
        VALUES (
            @RevRefNo, @BranchId, @SourceAccountId, @TargetAccountId, 'Reversal', @Amount, @Currency,
            'Posted', 'Reversed', 'Normal', @ActorUserId, @ActorUserId,
            COALESCE(@Reason, CONCAT('Reversal of ', @RefNo)), SYSUTCDATETIME()
        );

        SET @ReversalTransactionId = SCOPE_IDENTITY();

        -- Compensating balance updates & inverted ledger entries
        IF @TxnType = 'Deposit'
        BEGIN
            UPDATE dbo.Accounts
            SET Balance = Balance - CAST(@Amount AS DECIMAL(18,2)),
                AvailableBalance = ISNULL(AvailableBalance, Balance) - @Amount
            WHERE AccountId = @SourceAccountId;

            INSERT INTO dbo.LedgerEntries (TransactionId, AccountId, DebitAmount, CreditAmount, EntrySequence)
            VALUES (@ReversalTransactionId, @SourceAccountId, @Amount, 0, 1);

            IF @GlAccountId IS NOT NULL
                INSERT INTO dbo.LedgerEntries (TransactionId, AccountId, DebitAmount, CreditAmount, EntrySequence)
                VALUES (@ReversalTransactionId, @GlAccountId, 0, @Amount, 2);
        END
        ELSE IF @TxnType = 'Withdrawal'
        BEGIN
            UPDATE dbo.Accounts
            SET Balance = Balance + CAST(@Amount AS DECIMAL(18,2)),
                AvailableBalance = ISNULL(AvailableBalance, Balance) + @Amount
            WHERE AccountId = @SourceAccountId;

            IF @GlAccountId IS NOT NULL
                INSERT INTO dbo.LedgerEntries (TransactionId, AccountId, DebitAmount, CreditAmount, EntrySequence)
                VALUES (@ReversalTransactionId, @GlAccountId, @Amount, 0, 1);

            INSERT INTO dbo.LedgerEntries (TransactionId, AccountId, DebitAmount, CreditAmount, EntrySequence)
            VALUES (@ReversalTransactionId, @SourceAccountId, 0, @Amount, 2);
        END
        ELSE IF @TxnType = 'Transfer'
        BEGIN
            UPDATE dbo.Accounts
            SET Balance = Balance + CAST(@Amount AS DECIMAL(18,2)),
                AvailableBalance = ISNULL(AvailableBalance, Balance) + @Amount
            WHERE AccountId = @SourceAccountId;

            UPDATE dbo.Accounts
            SET Balance = Balance - CAST(@Amount AS DECIMAL(18,2)),
                AvailableBalance = ISNULL(AvailableBalance, Balance) - @Amount
            WHERE AccountId = @TargetAccountId;

            INSERT INTO dbo.LedgerEntries (TransactionId, AccountId, DebitAmount, CreditAmount, EntrySequence)
            VALUES (@ReversalTransactionId, @TargetAccountId, @Amount, 0, 1),
                   (@ReversalTransactionId, @SourceAccountId, 0, @Amount, 2);
        END

        UPDATE dbo.TransactionHeaders
        SET TransactionStatus = 'Reversed',
            ApprovalStatus = 'Reversed',
            ReversedByTransactionId = @ReversalTransactionId
        WHERE TransactionId = @TransactionId;

        INSERT INTO dbo.TransactionApprovals (TransactionId, ActorUserId, Decision, Reason)
        VALUES (@TransactionId, @ActorUserId, 'Reverse', @Reason);

        INSERT INTO dbo.AuditEvents (ActorUserId, BranchId, ActionCode, EntityType, EntityId, Outcome, SourceIp, DetailsJson)
        VALUES (@ActorUserId, @BranchId, 'TXN.REVERSED', 'TransactionHeader', CAST(@TransactionId AS VARCHAR(50)),
                'Success', @SourceIp, CONCAT('{"ref":"', @RefNo, '","reversalRef":"', @RevRefNo, '"}'));

        COMMIT TRANSACTION;
        SET @StatusCode = 0;
        SET @StatusMessage = CONCAT('Transaction ', @RefNo, ' reversed via ', @RevRefNo, '.');
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @StatusCode = 2;
        SET @StatusMessage = ERROR_MESSAGE();
    END CATCH
END;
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

CREATE OR ALTER PROCEDURE dbo.usp_GetReconciliationReport
    @BranchId  INT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        ISNULL(SUM(le.DebitAmount), 0.0000) AS TotalDebits,
        ISNULL(SUM(le.CreditAmount), 0.0000) AS TotalCredits,
        ISNULL(SUM(le.DebitAmount) - SUM(le.CreditAmount), 0.0000) AS NetImbalance,
        COUNT(DISTINCT th.TransactionId) AS PostedTransactionCount,
        (SELECT COUNT(1) FROM dbo.TransactionHeaders p
         WHERE p.TransactionStatus = 'PendingApproval'
           AND (@BranchId IS NULL OR p.BranchId = @BranchId)) AS PendingApprovalCount,
        (SELECT COUNT(1) FROM dbo.Accounts a
         WHERE a.AccountNumber <> 'GL-VAULT-DEL01' AND a.AccountStatus = 'Active'
           AND (@BranchId IS NULL OR a.BranchId = @BranchId)) AS ActiveAccountCount
    FROM dbo.LedgerEntries le
    INNER JOIN dbo.TransactionHeaders th ON le.TransactionId = th.TransactionId
    WHERE (@BranchId IS NULL OR th.BranchId = @BranchId);
END;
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

CREATE OR ALTER PROCEDURE dbo.usp_FreezeOrUnfreezeAccount
    @AccountId      INT,
    @NewStatus      VARCHAR(20),      -- 'Active', 'Frozen'
    @ActorUserId    INT,
    @Reason         NVARCHAR(255) = NULL,
    @StatusCode     INT OUTPUT,
    @StatusMessage  VARCHAR(255) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @NewStatus NOT IN ('Active', 'Frozen')
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'NewStatus must be Active or Frozen.';
        RETURN;
    END

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @CurrentStatus VARCHAR(20), @BranchId INT, @AccNo VARCHAR(20);
        SELECT @CurrentStatus = AccountStatus, @BranchId = BranchId, @AccNo = AccountNumber
        FROM dbo.Accounts WITH (UPDLOCK, HOLDLOCK)
        WHERE AccountId = @AccountId AND AccountNumber <> 'GL-VAULT-DEL01';

        IF @CurrentStatus IS NULL
        BEGIN
            ROLLBACK TRANSACTION;
            SET @StatusCode = 1;
            SET @StatusMessage = 'Account not found.';
            RETURN;
        END

        UPDATE dbo.Accounts
        SET AccountStatus = @NewStatus
        WHERE AccountId = @AccountId;

        INSERT INTO dbo.AuditEvents (ActorUserId, BranchId, ActionCode, EntityType, EntityId, Outcome, DetailsJson)
        VALUES (@ActorUserId, @BranchId,
                CASE WHEN @NewStatus = 'Frozen' THEN 'ACCOUNT.FROZEN' ELSE 'ACCOUNT.UNFROZEN' END,
                'Account', CAST(@AccountId AS VARCHAR(50)), 'Success',
                CONCAT('{"accountNumber":"', @AccNo, '","reason":"', ISNULL(@Reason, ''), '"}'));

        COMMIT TRANSACTION;
        SET @StatusCode = 0;
        SET @StatusMessage = CONCAT('Account ', @AccNo, ' is now ', @NewStatus, '.');
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @StatusCode = 2;
        SET @StatusMessage = ERROR_MESSAGE();
    END CATCH
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_GetAccountsByBranch
    @BranchId  INT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        a.AccountId,
        a.AccountNumber,
        a.CustomerId,
        c.FullName AS CustomerName,
        c.PANNumber,
        a.AccountType,
        a.Balance,
        ISNULL(a.AvailableBalance, a.Balance) AS AvailableBalance,
        a.DailyWithdrawalLimit,
        a.AccountStatus,
        a.BranchId,
        b.BranchCode,
        b.BranchName
    FROM dbo.Accounts a
    INNER JOIN dbo.Customers c ON a.CustomerId = c.CustomerId
    LEFT JOIN dbo.Branches b ON a.BranchId = b.BranchId
    WHERE a.AccountNumber <> 'GL-VAULT-DEL01'
      AND (@BranchId IS NULL OR a.BranchId = @BranchId)
    ORDER BY a.AccountNumber;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_GetPendingUserRegistrations
    @ApproverUserId  INT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @ActorRole VARCHAR(50), @ActorBranchId INT;
    SELECT @ActorRole = r.RoleName, @ActorBranchId = u.BranchId
    FROM dbo.Users u
    INNER JOIN dbo.Roles r ON u.PrimaryRoleId = r.RoleId
    WHERE u.UserId = @ApproverUserId AND u.IsActive = 1;

    SELECT
        u.UserId,
        u.Username,
        u.Email,
        u.FullName,
        COALESCE(u.RequestedRoleName, r.RoleName) AS RequestedRoleName,
        r.RoleName,
        u.BranchId,
        b.BranchCode,
        b.BranchName,
        u.RegistrationApprovalStatus,
        u.RegistrationStatus,
        u.CreatedAtUtc
    FROM dbo.Users u
    INNER JOIN dbo.Roles r ON u.PrimaryRoleId = r.RoleId
    LEFT JOIN dbo.Branches b ON u.BranchId = b.BranchId
    WHERE (u.RegistrationStatus = 'PendingApproval' OR u.RegistrationApprovalStatus = 'Pending')
      AND (
          (@ActorRole = 'Supervisor' AND COALESCE(u.RequestedRoleName, r.RoleName) = 'Teller' AND u.BranchId = @ActorBranchId)
          OR (@ActorRole = 'BranchManager' AND COALESCE(u.RequestedRoleName, r.RoleName) IN ('Teller', 'Supervisor') AND u.BranchId = @ActorBranchId)
          OR (@ActorRole IN ('SecurityAdmin', 'SystemAdmin') AND COALESCE(u.RequestedRoleName, r.RoleName) IN ('BranchManager', 'Auditor', 'Teller', 'Supervisor'))
      )
    ORDER BY u.CreatedAtUtc ASC;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_ApproveOrRejectUserRegistration
    @TargetUserId   INT,
    @ActorUserId    INT,
    @Decision       VARCHAR(20), -- 'Approve', 'Reject'
    @Reason         NVARCHAR(255) = NULL,
    @StatusCode     INT OUTPUT,
    @StatusMessage  VARCHAR(255) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @Decision NOT IN ('Approve', 'Reject')
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Decision must be Approve or Reject.';
        RETURN;
    END

    IF @TargetUserId = @ActorUserId
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Users cannot approve or reject their own registration.';
        RETURN;
    END

    DECLARE @ActorRole VARCHAR(50), @ActorBranchId INT, @ActorActive BIT;
    SELECT @ActorRole = r.RoleName, @ActorBranchId = u.BranchId, @ActorActive = u.IsActive
    FROM dbo.Users u
    INNER JOIN dbo.Roles r ON u.PrimaryRoleId = r.RoleId
    WHERE u.UserId = @ActorUserId;

    IF @ActorRole IS NULL OR @ActorActive = 0
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Actor account is invalid or inactive.';
        RETURN;
    END

    DECLARE @TargetRole VARCHAR(50), @TargetBranchId INT, @TargetRegStatus VARCHAR(20), @TargetRegApproval VARCHAR(20), @TargetUsername VARCHAR(80);
    SELECT @TargetRole = COALESCE(u.RequestedRoleName, r.RoleName),
           @TargetBranchId = u.BranchId,
           @TargetRegStatus = u.RegistrationStatus,
           @TargetRegApproval = u.RegistrationApprovalStatus,
           @TargetUsername = u.Username
    FROM dbo.Users u
    INNER JOIN dbo.Roles r ON u.PrimaryRoleId = r.RoleId
    WHERE u.UserId = @TargetUserId;

    IF @TargetRole IS NULL
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Target user not found.';
        RETURN;
    END

    IF @TargetRegStatus <> 'PendingApproval' AND @TargetRegApproval <> 'Pending'
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = CONCAT('User registration is already ', @TargetRegStatus, '.');
        RETURN;
    END

    DECLARE @IsAuthorized BIT = 0;
    IF @TargetRole = 'Teller' AND @ActorRole IN ('Supervisor', 'BranchManager') AND @ActorBranchId = @TargetBranchId
        SET @IsAuthorized = 1;
    ELSE IF @TargetRole = 'Supervisor' AND @ActorRole = 'BranchManager' AND @ActorBranchId = @TargetBranchId
        SET @IsAuthorized = 1;
    ELSE IF @TargetRole IN ('BranchManager', 'Auditor', 'Teller', 'Supervisor') AND @ActorRole IN ('SecurityAdmin', 'SystemAdmin')
        SET @IsAuthorized = 1;

    IF @IsAuthorized = 0
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Hierarchy Violation: You are not authorized to approve/reject this role or branch.';
        RETURN;
    END

    DECLARE @RequestedRoleId INT = (SELECT RoleId FROM dbo.Roles WHERE RoleName = @TargetRole);

    BEGIN TRY
        BEGIN TRANSACTION;

        IF @Decision = 'Approve'
        BEGIN
            UPDATE dbo.Users
            SET IsActive = 1,
                RegistrationApprovalStatus = 'Approved',
                RegistrationStatus = 'Approved',
                PrimaryRoleId = ISNULL(@RequestedRoleId, PrimaryRoleId),
                ApprovedByUserId = @ActorUserId
            WHERE UserId = @TargetUserId;

            IF @RequestedRoleId IS NOT NULL
            BEGIN
                DELETE FROM dbo.UserRoles WHERE UserId = @TargetUserId;
                INSERT INTO dbo.UserRoles (UserId, RoleId) VALUES (@TargetUserId, @RequestedRoleId);
            END
        END
        ELSE
        BEGIN
            UPDATE dbo.Users
            SET IsActive = 0,
                RegistrationApprovalStatus = 'Rejected',
                RegistrationStatus = 'Rejected',
                ApprovedByUserId = @ActorUserId
            WHERE UserId = @TargetUserId;
        END

        INSERT INTO dbo.AuditEvents (ActorUserId, ActorRoleSnapshot, BranchId, ActionCode, EntityType, EntityId, Outcome, DetailsJson)
        VALUES (@ActorUserId, @ActorRole, @TargetBranchId,
                CASE WHEN @Decision = 'Approve' THEN 'USER.REGISTRATION_APPROVED' ELSE 'USER.REGISTRATION_REJECTED' END,
                'User', CAST(@TargetUserId AS VARCHAR(50)), 'Success',
                CONCAT('{"username":"', @TargetUsername, '","role":"', @TargetRole, '","reason":"', ISNULL(@Reason, ''), '"}'));

        COMMIT TRANSACTION;
        SET @StatusCode = 0;
        SET @StatusMessage = CONCAT('Registration for ', @TargetUsername, ' ', LOWER(@Decision), 'd.');
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @StatusCode = 2;
        SET @StatusMessage = ERROR_MESSAGE();
    END CATCH
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_GetCustomerAccounts
    @UserId  INT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        a.AccountId,
        a.AccountNumber,
        a.CustomerId,
        c.FullName AS CustomerName,
        c.PANNumber,
        a.AccountType,
        a.Balance,
        ISNULL(a.AvailableBalance, a.Balance) AS AvailableBalance,
        a.DailyWithdrawalLimit,
        a.AccountStatus,
        a.BranchId,
        b.BranchCode,
        b.BranchName
    FROM dbo.Accounts a
    INNER JOIN dbo.Customers c ON a.CustomerId = c.CustomerId
    LEFT JOIN dbo.Branches b ON a.BranchId = b.BranchId
    WHERE c.UserId = @UserId
      AND a.AccountNumber <> 'GL-VAULT-DEL01'
    ORDER BY a.AccountNumber;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_GetCustomerTransactions
    @UserId  INT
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
    LEFT JOIN dbo.Customers sc ON sa.CustomerId = sc.CustomerId
    LEFT JOIN dbo.Accounts ta ON th.TargetAccountId = ta.AccountId
    LEFT JOIN dbo.Customers tc ON ta.CustomerId = tc.CustomerId
    LEFT JOIN dbo.Users iu ON th.InitiatedByUserId = iu.UserId
    LEFT JOIN dbo.Users au ON th.ApprovedByUserId = au.UserId
    WHERE sc.UserId = @UserId OR tc.UserId = @UserId
    ORDER BY th.CreatedAtUtc DESC, th.TransactionId DESC;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_GetCustomerOwnAccounts
    @UserId  INT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        a.AccountId,
        a.AccountNumber,
        a.CustomerId,
        c.FullName AS CustomerName,
        c.PANNumber,
        a.AccountType,
        a.Balance,
        ISNULL(a.AvailableBalance, a.Balance) AS AvailableBalance,
        a.DailyWithdrawalLimit,
        a.AccountStatus,
        a.BranchId,
        b.BranchCode,
        b.BranchName
    FROM dbo.Accounts a
    INNER JOIN dbo.Customers c ON a.CustomerId = c.CustomerId
    LEFT JOIN dbo.Branches b ON a.BranchId = b.BranchId
    WHERE c.UserId = @UserId
      AND a.AccountNumber <> 'GL-VAULT-DEL01'
    ORDER BY a.AccountNumber;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_GetCustomerOwnTransactions
    @UserId   INT,
    @TxnType  VARCHAR(20) = NULL,
    @Status   VARCHAR(30) = NULL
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
    LEFT JOIN dbo.Customers sc ON sa.CustomerId = sc.CustomerId
    LEFT JOIN dbo.Accounts ta ON th.TargetAccountId = ta.AccountId
    LEFT JOIN dbo.Customers tc ON ta.CustomerId = tc.CustomerId
    LEFT JOIN dbo.Users iu ON th.InitiatedByUserId = iu.UserId
    LEFT JOIN dbo.Users au ON th.ApprovedByUserId = au.UserId
    WHERE (sc.UserId = @UserId OR tc.UserId = @UserId)
      AND (@TxnType IS NULL OR th.TxnType = @TxnType)
      AND (@Status IS NULL OR th.TransactionStatus = @Status)
    ORDER BY th.CreatedAtUtc DESC, th.TransactionId DESC;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_CreateCustomerAccount
    @FullName          NVARCHAR(100),
    @PANNumber         VARCHAR(10),
    @MobileNo          VARCHAR(15),
    @AccountType       VARCHAR(20),
    @InitialDeposit    DECIMAL(19,4),
    @BranchCode        VARCHAR(20) = 'DEL-01',
    @ActorUserId       INT,
    @NewAccountNumber  VARCHAR(20) OUTPUT,
    @StatusCode        INT OUTPUT,
    @StatusMessage     VARCHAR(255) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @NewAccountNumber = '';

    IF @AccountType NOT IN ('Savings', 'Current')
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'AccountType must be Savings or Current.';
        RETURN;
    END

    IF @InitialDeposit < 0
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Initial deposit cannot be negative.';
        RETURN;
    END

    IF NULLIF(LTRIM(RTRIM(@FullName)), '') IS NULL
       OR NULLIF(LTRIM(RTRIM(@PANNumber)), '') IS NULL
       OR NULLIF(LTRIM(RTRIM(@MobileNo)), '') IS NULL
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'FullName, PANNumber, and MobileNo are required.';
        RETURN;
    END

    DECLARE @BranchId INT = (SELECT BranchId FROM dbo.Branches WHERE BranchCode = @BranchCode AND IsActive = 1);
    IF @BranchId IS NULL
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Invalid or inactive branch code.';
        RETURN;
    END

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @CleanPan VARCHAR(10) = UPPER(LTRIM(RTRIM(@PANNumber)));
        DECLARE @CustomerId INT = (SELECT TOP 1 CustomerId FROM dbo.Customers WHERE PANNumber = @CleanPan);

        IF @CustomerId IS NULL
        BEGIN
            IF COLUMNPROPERTY(OBJECT_ID('dbo.Customers'), 'CustomerId', 'IsIdentity') = 1
            BEGIN
                INSERT INTO dbo.Customers (FullName, PANNumber, MobileNo, KYCStatus, CreatedAt, BranchId)
                VALUES (LTRIM(RTRIM(@FullName)), @CleanPan, LTRIM(RTRIM(@MobileNo)), 'Verified', GETDATE(), @BranchId);
                SET @CustomerId = SCOPE_IDENTITY();
            END
            ELSE
            BEGIN
                SET @CustomerId = (SELECT ISNULL(MAX(CustomerId), 100) + 1 FROM dbo.Customers);
                INSERT INTO dbo.Customers (CustomerId, FullName, PANNumber, MobileNo, KYCStatus, CreatedAt, BranchId)
                VALUES (@CustomerId, LTRIM(RTRIM(@FullName)), @CleanPan, LTRIM(RTRIM(@MobileNo)), 'Verified', GETDATE(), @BranchId);
            END
        END

        DECLARE @Prefix VARCHAR(3) = CASE WHEN @AccountType = 'Savings' THEN 'SB-' ELSE 'CA-' END;
        SET @NewAccountNumber = CONCAT(@Prefix, RIGHT(CAST(ABS(CHECKSUM(NEWID())) AS VARCHAR(10)), 4), '-', YEAR(SYSUTCDATETIME()));
        WHILE EXISTS (SELECT 1 FROM dbo.Accounts WHERE AccountNumber = @NewAccountNumber)
            SET @NewAccountNumber = CONCAT(@Prefix, RIGHT(CAST(ABS(CHECKSUM(NEWID())) AS VARCHAR(10)), 4), '-', YEAR(SYSUTCDATETIME()));

        DECLARE @NewAccountId INT;
        IF COLUMNPROPERTY(OBJECT_ID('dbo.Accounts'), 'AccountId', 'IsIdentity') = 1
        BEGIN
            INSERT INTO dbo.Accounts (AccountNumber, CustomerId, AccountType, Balance, DailyWithdrawalLimit, AccountStatus, BranchId, AvailableBalance)
            VALUES (@NewAccountNumber, @CustomerId, @AccountType, CAST(@InitialDeposit AS DECIMAL(18,2)), 50000.00, 'Active', @BranchId, @InitialDeposit);
            SET @NewAccountId = SCOPE_IDENTITY();
        END
        ELSE
        BEGIN
            SET @NewAccountId = (SELECT ISNULL(MAX(AccountId), 0) + 1 FROM dbo.Accounts);
            INSERT INTO dbo.Accounts (AccountId, AccountNumber, CustomerId, AccountType, Balance, DailyWithdrawalLimit, AccountStatus, BranchId, AvailableBalance)
            VALUES (@NewAccountId, @NewAccountNumber, @CustomerId, @AccountType, CAST(@InitialDeposit AS DECIMAL(18,2)), 50000.00, 'Active', @BranchId, @InitialDeposit);
        END

        INSERT INTO dbo.AuditEvents (ActorUserId, BranchId, ActionCode, EntityType, EntityId, Outcome, DetailsJson)
        VALUES (@ActorUserId, @BranchId, 'ACCOUNT.CREATED', 'Account', CAST(@NewAccountId AS VARCHAR(50)), 'Success',
                CONCAT('{"accountNumber":"', @NewAccountNumber, '","accountType":"', @AccountType, '","initialDeposit":', @InitialDeposit, '}'));

        COMMIT TRANSACTION;
        SET @StatusCode = 0;
        SET @StatusMessage = CONCAT('Account ', @NewAccountNumber, ' created successfully.');
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @StatusCode = 2;
        SET @StatusMessage = ERROR_MESSAGE();
    END CATCH
END;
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

USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- =============================================================================================================

CREATE OR ALTER PROCEDURE dbo.usp_ProcessTransaction
    @SourceAccountId INT,
    @TargetAccountId INT = NULL,
    @TxnType VARCHAR(20),       -- 'Deposit', 'Withdrawal', 'Transfer'
    @Amount DECIMAL(18, 2),
    @Remarks NVARCHAR(255) = NULL,
    @ReferenceNo VARCHAR(50) OUTPUT,
    @StatusCode INT OUTPUT,     -- 0 = Success, 1 = Business Rule Violation, 2 = Database Error
    @StatusMessage VARCHAR(255) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    
    SET @ReferenceNo = '';
    -- Initial parameter checks
    IF @Amount <= 0.00
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Validation Error: Amount must be strictly greater than zero.';
        RETURN;
    END
    IF @TxnType NOT IN ('Deposit', 'Withdrawal', 'Transfer')
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Validation Error: Invalid transaction type specified.';
        RETURN;
    END
    IF @TxnType = 'Transfer' AND (@TargetAccountId IS NULL OR @TargetAccountId = @SourceAccountId)
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Validation Error: Target account must be selected and cannot be identical to source account.';
        RETURN;
    END
    BEGIN TRY
        BEGIN TRANSACTION;
        -- Step A: Fetch & Lock Source Account using UPDLOCK, HOLDLOCK
        DECLARE @SourceAccType VARCHAR(20),
                @SourceBalance DECIMAL(18, 2),
                @SourceDailyLimit DECIMAL(18, 2),
                @SourceStatus VARCHAR(20),
                @SourceAccNo VARCHAR(20);
        SELECT 
            @SourceAccType = AccountType,
            @SourceBalance = Balance,
            @SourceDailyLimit = DailyWithdrawalLimit,
            @SourceStatus = AccountStatus,
            @SourceAccNo = AccountNumber
        FROM dbo.Accounts WITH (UPDLOCK, HOLDLOCK)
        WHERE AccountId = @SourceAccountId;
        IF @SourceStatus IS NULL
        BEGIN
            SET @StatusCode = 1;
            SET @StatusMessage = 'Source account does not exist.';
            ROLLBACK TRANSACTION;
            RETURN;
        END
        IF @SourceStatus <> 'Active'
        BEGIN
            SET @StatusCode = 1;
            SET @StatusMessage = 'Source account (' + @SourceAccNo + ') is ' + @SourceStatus + '. Operations are blocked.';
            ROLLBACK TRANSACTION;
            RETURN;
        END
        -- Step B: Fetch & Lock Target Account (for Transfers)
        DECLARE @TargetBalance DECIMAL(18, 2),
                @TargetStatus VARCHAR(20),
                @TargetAccNo VARCHAR(20);
        IF @TxnType = 'Transfer'
        BEGIN
            SELECT 
                @TargetBalance = Balance,
                @TargetStatus = AccountStatus,
                @TargetAccNo = AccountNumber
            FROM dbo.Accounts WITH (UPDLOCK, HOLDLOCK)
            WHERE AccountId = @TargetAccountId;
            IF @TargetStatus IS NULL
            BEGIN
                SET @StatusCode = 1;
                SET @StatusMessage = 'Target beneficiary account does not exist.';
                ROLLBACK TRANSACTION;
                RETURN;
            END
            IF @TargetStatus <> 'Active'
            BEGIN
                SET @StatusCode = 1;
                SET @StatusMessage = 'Target account (' + @TargetAccNo + ') is ' + @TargetStatus + '. Transfers are not permitted.';
                ROLLBACK TRANSACTION;
                RETURN;
            END
        END
        -- Step C: Business Rules for Debits (Withdrawal & Transfer)
        IF @TxnType IN ('Withdrawal', 'Transfer')
        BEGIN
            -- 1. Daily Withdrawal Limit Validation
            DECLARE @TodayUtilized DECIMAL(18, 2) = 0.00;
            SELECT @TodayUtilized = ISNULL(SUM(Amount), 0.00)
            FROM dbo.Transactions WITH (NOLOCK)
            WHERE AccountId = @SourceAccountId
              AND TxnType IN ('Withdrawal', 'Transfer')
              AND ApprovalStatus IN ('Posted', 'Flagged')
              AND CAST(TxnDate AS DATE) = CAST(GETDATE() AS DATE);
            IF (@TodayUtilized + @Amount) > @SourceDailyLimit
            BEGIN
                SET @StatusCode = 1;
                SET @StatusMessage = 'Daily Limit Exceeded: Daily limit is ₹' + CONVERT(VARCHAR(20), @SourceDailyLimit, 1) + 
                                     ' (Today utilized: ₹' + CONVERT(VARCHAR(20), @TodayUtilized, 1) + 
                                     ', Attempted: ₹' + CONVERT(VARCHAR(20), @Amount, 1) + ').';
                ROLLBACK TRANSACTION;
                RETURN;
            END
            -- 2. Minimum Balance Validation (₹1,000 for Savings, ₹0 for Current)
            DECLARE @MinRequiredBalance DECIMAL(18, 2) = CASE WHEN @SourceAccType = 'Savings' THEN 1000.00 ELSE 0.00 END;
            IF (@SourceBalance - @Amount) < @MinRequiredBalance
            BEGIN
                SET @StatusCode = 1;
                SET @StatusMessage = 'Insufficient Funds: Current balance is ₹' + CONVERT(VARCHAR(20), @SourceBalance, 1) + 
                                     '. Maintaining minimum balance of ₹' + CONVERT(VARCHAR(20), @MinRequiredBalance, 1) + 
                                     ' is mandatory for ' + @SourceAccType + ' account.';
                ROLLBACK TRANSACTION;
                RETURN;
            END
        END
        -- Step D: Atomic Balance Updates
        DECLARE @NewSourceBalance DECIMAL(18, 2);
        IF @TxnType = 'Deposit'
            SET @NewSourceBalance = @SourceBalance + @Amount;
        ELSE
            SET @NewSourceBalance = @SourceBalance - @Amount;
        UPDATE dbo.Accounts
        SET Balance = @NewSourceBalance
        WHERE AccountId = @SourceAccountId;
        IF @TxnType = 'Transfer'
        BEGIN
            UPDATE dbo.Accounts
            SET Balance = Balance + @Amount
            WHERE AccountId = @TargetAccountId;
        END
        -- Step E: High-Value Transaction Flagging (> ₹50,000)
        DECLARE @ApprovalStatus VARCHAR(20) = 'Posted';
        IF @Amount > 50000.00
        BEGIN
            SET @ApprovalStatus = 'Flagged';
            SET @Remarks = ISNULL(@Remarks + ' | ', '') + 'High-value transaction (> ₹50,000) flagged for supervisor review.';
        END
        -- Step F: Unique Reference Number Generation
        SET @ReferenceNo = 'TXN-' + CONVERT(VARCHAR(8), GETDATE(), 112) + '-' + 
                           RIGHT('00' + CAST(DATEPART(HOUR, GETDATE()) AS VARCHAR(2)), 2) +
                           RIGHT('00' + CAST(DATEPART(MINUTE, GETDATE()) AS VARCHAR(2)), 2) +
                           RIGHT('00' + CAST(DATEPART(SECOND, GETDATE()) AS VARCHAR(2)), 2) + '-' +
                           RIGHT(CAST(ABS(CHECKSUM(NEWID())) AS VARCHAR(10)), 4);
        -- Step G: Ledger Entry Insertion
        INSERT INTO dbo.Transactions (
            ReferenceNo,
            AccountId,
            TargetAccountId,
            TxnType,
            Amount,
            ClosingBalance,
            TxnDate,
            ApprovalStatus,
            Remarks
        )
        VALUES (
            @ReferenceNo,
            @SourceAccountId,
            @TargetAccountId,
            @TxnType,
            @Amount,
            @NewSourceBalance,
            GETDATE(),
            @ApprovalStatus,
            @Remarks
        );
        COMMIT TRANSACTION;
        SET @StatusCode = 0;
        IF @ApprovalStatus = 'Flagged'
            SET @StatusMessage = 'Success: Transaction processed and FLAGGED for supervisor approval (Ref: ' + @ReferenceNo + ').';
        ELSE
            SET @StatusMessage = 'Success: Transaction posted successfully (Ref: ' + @ReferenceNo + '). Closing Balance: ₹' + CONVERT(VARCHAR(20), @NewSourceBalance, 1);
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        SET @StatusCode = 2;
        SET @StatusMessage = 'Database Error: ' + ERROR_MESSAGE();
    END CATCH
END;
GO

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

USE VaultPulseDB;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

--====================================================================================================
CREATE OR ALTER PROCEDURE dbo.usp_UpdateTransactionReview
    @TxnId INT,
    @NewApprovalStatus VARCHAR(20), -- 'Posted', 'Reversed', 'Flagged'
    @NewRemarks NVARCHAR(255),
    @StatusCode INT OUTPUT,
    @StatusMessage VARCHAR(255) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @NewApprovalStatus NOT IN ('Posted', 'Reversed', 'Flagged')
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Invalid approval status provided.';
        RETURN;
    END

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @CurrentStatus VARCHAR(20),
                @TxnType VARCHAR(20),
                @Amount DECIMAL(18, 2),
                @SourceAccountId INT,
                @TargetAccountId INT,
                @RefNo VARCHAR(50);

        SELECT 
            @CurrentStatus = ApprovalStatus,
            @TxnType = TxnType,
            @Amount = Amount,
            @SourceAccountId = AccountId,
            @TargetAccountId = TargetAccountId,
            @RefNo = ReferenceNo
        FROM dbo.Transactions WITH (UPDLOCK, HOLDLOCK)
        WHERE TxnId = @TxnId;

        IF @CurrentStatus IS NULL
        BEGIN
            SET @StatusCode = 1;
            SET @StatusMessage = 'Transaction not found in ledger.';
            ROLLBACK TRANSACTION;
            RETURN;
        END

        -- Agar status same hai, to sirf Remarks update karo
        IF @CurrentStatus = @NewApprovalStatus
        BEGIN
            UPDATE dbo.Transactions
            SET Remarks = @NewRemarks
            WHERE TxnId = @TxnId;

            COMMIT TRANSACTION;
            SET @StatusCode = 0;
            SET @StatusMessage = 'Remarks updated successfully.';
            RETURN;
        END

        -- Compensating Balance Restoration agar 'Reversed' kiya gaya:
        IF @NewApprovalStatus = 'Reversed'
        BEGIN
            IF @CurrentStatus = 'Reversed'
            BEGIN
                SET @StatusCode = 1;
                SET @StatusMessage = 'Transaction is already reversed.';
                ROLLBACK TRANSACTION;
                RETURN;
            END

            -- Reverse Deposit -> Account se wapas deduct karo
            IF @TxnType = 'Deposit'
            BEGIN
                UPDATE dbo.Accounts
                SET Balance = Balance - @Amount
                WHERE AccountId = @SourceAccountId;
            END
            -- Reverse Withdrawal -> Account me wapas refund karo
            ELSE IF @TxnType = 'Withdrawal'
            BEGIN
                UPDATE dbo.Accounts
                SET Balance = Balance + @Amount
                WHERE AccountId = @SourceAccountId;
            END
            -- Reverse Transfer -> Source ko refund karo, Target se wapas deduct karo
            ELSE IF @TxnType = 'Transfer'
            BEGIN
                UPDATE dbo.Accounts
                SET Balance = Balance + @Amount
                WHERE AccountId = @SourceAccountId;

                UPDATE dbo.Accounts
                SET Balance = Balance - @Amount
                WHERE AccountId = @TargetAccountId;
            END
        END

        -- Ledger row update karo
        UPDATE dbo.Transactions
        SET ApprovalStatus = @NewApprovalStatus,
            Remarks = @NewRemarks
        WHERE TxnId = @TxnId;

        COMMIT TRANSACTION;

        SET @StatusCode = 0;
        SET @StatusMessage = 'Supervisor review applied: Transaction ' + @RefNo + ' updated to ' + @NewApprovalStatus + '.';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        SET @StatusCode = 2;
        SET @StatusMessage = 'Review update error: ' + ERROR_MESSAGE();
    END CATCH
END;
GO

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


-- =========================================================================================
-- CUSTOMER ACCOUNT OPENING REQUESTS (Bank Manager Approval Workflow)
-- =========================================================================================

CREATE OR ALTER PROCEDURE dbo.usp_SubmitAccountOpeningRequest
    @UserId             INT,
    @FullName           NVARCHAR(100),
    @DateOfBirth        DATE,
    @Gender             VARCHAR(20),
    @Bio                NVARCHAR(255),
    @AadhaarNumber      VARCHAR(12),
    @PANNumber          VARCHAR(10),
    @MobileNo           VARCHAR(15),
    @Email              NVARCHAR(150) = NULL,
    @ResidentialAddress NVARCHAR(300),
    @AccountType        VARCHAR(20),
    @BranchCode         VARCHAR(20) = 'DEL-01',
    @InitialDeposit     DECIMAL(19,4) = 1000.0000,
    @NewRequestId       INT OUTPUT,
    @StatusCode         INT OUTPUT,
    @StatusMessage      VARCHAR(255) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @NewRequestId = NULL;

    IF NOT EXISTS (SELECT 1 FROM dbo.Users WHERE UserId = @UserId AND IsActive = 1)
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Active user session not found.';
        RETURN;
    END

    IF @AccountType NOT IN ('Savings', 'Current')
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Account type must be Savings or Current.';
        RETURN;
    END

    IF @Gender NOT IN ('Male', 'Female', 'Other')
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Please select a valid gender.';
        RETURN;
    END

    IF @InitialDeposit < 0 OR (@AccountType = 'Savings' AND @InitialDeposit < 1000.00) OR (@AccountType = 'Current' AND @InitialDeposit < 5000.00)
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = CASE WHEN @AccountType = 'Savings'
            THEN 'Minimum initial deposit for Savings account is Rs. 1,000.00.'
            ELSE 'Minimum initial deposit for Current account is Rs. 5,000.00.' END;
        RETURN;
    END

    IF EXISTS (SELECT 1 FROM dbo.AccountOpeningRequests WHERE UserId = @UserId AND AccountType = @AccountType AND RequestStatus = 'Pending')
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'You already have a pending ' + @AccountType + ' account opening request awaiting Bank Manager approval.';
        RETURN;
    END

    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO dbo.AccountOpeningRequests (
            UserId, FullName, DateOfBirth, Gender, Bio, AadhaarNumber, PANNumber,
            MobileNo, Email, ResidentialAddress, AccountType, BranchCode, InitialDeposit, RequestStatus
        )
        VALUES (
            @UserId, LTRIM(RTRIM(@FullName)), @DateOfBirth, @Gender, LTRIM(RTRIM(@Bio)),
            LTRIM(RTRIM(@AadhaarNumber)), UPPER(LTRIM(RTRIM(@PANNumber))),
            LTRIM(RTRIM(@MobileNo)), NULLIF(LTRIM(RTRIM(@Email)), ''), LTRIM(RTRIM(@ResidentialAddress)),
            @AccountType, @BranchCode, @InitialDeposit, 'Pending'
        );

        SET @NewRequestId = SCOPE_IDENTITY();

        INSERT INTO dbo.AuditEvents (ActorUserId, ActorRoleSnapshot, ActionCode, EntityType, EntityId, Outcome, DetailsJson)
        VALUES (@UserId, 'Customer', 'ACCOUNT.OPEN_REQUEST', 'AccountOpeningRequest', CAST(@NewRequestId AS VARCHAR(50)), 'Success',
                CONCAT('{"accountType":"', @AccountType, '","branchCode":"', @BranchCode, '"}'));

        COMMIT TRANSACTION;

        SET @StatusCode = 0;
        SET @StatusMessage = 'Account opening application #' + CAST(@NewRequestId AS VARCHAR(20)) + ' submitted! Awaiting Bank Manager approval.';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @StatusCode = 2;
        SET @StatusMessage = 'Failed to submit application: ' + ERROR_MESSAGE();
    END CATCH
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_GetMyAccountOpeningRequests
    @UserId INT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        r.RequestId,
        r.AccountType,
        r.BranchCode,
        r.InitialDeposit,
        r.AadhaarNumber,
        r.PANNumber,
        r.MobileNo,
        r.Email,
        r.Bio,
        r.RequestStatus,
        r.ReviewReason,
        a.AccountNumber AS CreatedAccountNumber,
        r.CreatedAtUtc,
        r.ReviewedAtUtc
    FROM dbo.AccountOpeningRequests r
    LEFT JOIN dbo.Accounts a ON r.CreatedAccountId = a.AccountId
    WHERE r.UserId = @UserId
    ORDER BY r.CreatedAtUtc DESC;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_GetPendingAccountOpeningRequests
    @ApproverUserId INT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @ApproverRole VARCHAR(50);
    SELECT @ApproverRole = r.RoleName
    FROM dbo.Users u
    INNER JOIN dbo.Roles r ON u.PrimaryRoleId = r.RoleId
    WHERE u.UserId = @ApproverUserId AND u.IsActive = 1;

    IF @ApproverRole NOT IN ('BranchManager', 'SecurityAdmin', 'SystemAdmin')
    BEGIN
        SELECT TOP 0
            RequestId, UserId, FullName, DateOfBirth, Gender, Bio, AadhaarNumber, PANNumber,
            MobileNo, Email, ResidentialAddress, AccountType, BranchCode, InitialDeposit, RequestStatus, CreatedAtUtc
        FROM dbo.AccountOpeningRequests;
        RETURN;
    END

    SELECT
        r.RequestId,
        r.UserId,
        u.Username,
        r.FullName,
        r.DateOfBirth,
        r.Gender,
        r.Bio,
        r.AadhaarNumber,
        r.PANNumber,
        r.MobileNo,
        ISNULL(r.Email, '-') AS Email,
        r.ResidentialAddress,
        r.AccountType,
        r.BranchCode,
        r.InitialDeposit,
        r.RequestStatus,
        r.CreatedAtUtc
    FROM dbo.AccountOpeningRequests r
    INNER JOIN dbo.Users u ON r.UserId = u.UserId
    WHERE r.RequestStatus = 'Pending'
    ORDER BY r.CreatedAtUtc ASC;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_ApproveOrRejectAccountOpeningRequest
    @RequestId        INT,
    @ActorUserId      INT,
    @Decision         VARCHAR(20),
    @Reason           NVARCHAR(255) = NULL,
    @NewAccountNumber VARCHAR(20) OUTPUT,
    @StatusCode       INT OUTPUT,
    @StatusMessage    VARCHAR(255) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @NewAccountNumber = '';

    IF @Decision NOT IN ('Approve', 'Reject')
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Decision must be Approve or Reject.';
        RETURN;
    END

    DECLARE @ActorRole VARCHAR(50);
    SELECT @ActorRole = r.RoleName
    FROM dbo.Users u
    INNER JOIN dbo.Roles r ON u.PrimaryRoleId = r.RoleId
    WHERE u.UserId = @ActorUserId AND u.IsActive = 1;

    IF @ActorRole NOT IN ('BranchManager', 'SecurityAdmin', 'SystemAdmin')
    BEGIN
        SET @StatusCode = 1;
        SET @StatusMessage = 'Authorization Denied: Only Branch Manager can approve or reject customer bank account opening requests.';
        RETURN;
    END

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @UserId INT, @FullName NVARCHAR(100), @Dob DATE, @Gender VARCHAR(20), @Bio NVARCHAR(255),
                @Aadhaar VARCHAR(12), @PAN VARCHAR(10), @Mobile VARCHAR(15), @Email NVARCHAR(150),
                @Address NVARCHAR(300), @AccType VARCHAR(20), @BranchCode VARCHAR(20),
                @InitialDeposit DECIMAL(19,4), @CurrentStatus VARCHAR(20);

        SELECT
            @UserId = UserId, @FullName = FullName, @Dob = DateOfBirth, @Gender = Gender, @Bio = Bio,
            @Aadhaar = AadhaarNumber, @PAN = PANNumber, @Mobile = MobileNo, @Email = Email,
            @Address = ResidentialAddress, @AccType = AccountType, @BranchCode = BranchCode,
            @InitialDeposit = InitialDeposit, @CurrentStatus = RequestStatus
        FROM dbo.AccountOpeningRequests WITH (UPDLOCK, HOLDLOCK)
        WHERE RequestId = @RequestId;

        IF @CurrentStatus IS NULL
        BEGIN
            SET @StatusCode = 1;
            SET @StatusMessage = 'Account opening request not found.';
            ROLLBACK TRANSACTION;
            RETURN;
        END

        IF @CurrentStatus <> 'Pending'
        BEGIN
            SET @StatusCode = 1;
            SET @StatusMessage = 'This request has already been ' + @CurrentStatus + '.';
            ROLLBACK TRANSACTION;
            RETURN;
        END

        IF @Decision = 'Reject'
        BEGIN
            UPDATE dbo.AccountOpeningRequests
            SET RequestStatus = 'Rejected',
                ReviewedByUserId = @ActorUserId,
                ReviewReason = @Reason,
                ReviewedAtUtc = SYSUTCDATETIME()
            WHERE RequestId = @RequestId;

            INSERT INTO dbo.AuditEvents (ActorUserId, ActorRoleSnapshot, ActionCode, EntityType, EntityId, Outcome, DetailsJson)
            VALUES (@ActorUserId, @ActorRole, 'ACCOUNT.OPEN_REJECTED', 'AccountOpeningRequest', CAST(@RequestId AS VARCHAR(50)), 'Success',
                    CONCAT('{"reason":"', ISNULL(@Reason, ''), '"}'));

            COMMIT TRANSACTION;
            SET @StatusCode = 0;
            SET @StatusMessage = 'Account opening request #' + CAST(@RequestId AS VARCHAR(20)) + ' rejected.';
            RETURN;
        END

        -- Approve: Create/update Customer KYC record and create Account
        DECLARE @BranchId INT = (SELECT TOP 1 BranchId FROM dbo.Branches WHERE BranchCode = @BranchCode);
        IF @BranchId IS NULL SET @BranchId = (SELECT TOP 1 BranchId FROM dbo.Branches ORDER BY BranchId);

        DECLARE @CustomerId INT = (SELECT TOP 1 CustomerId FROM dbo.Customers WHERE UserId = @UserId);
        IF @CustomerId IS NULL
            SET @CustomerId = (SELECT TOP 1 CustomerId FROM dbo.Customers WHERE PANNumber = @PAN);

        IF @CustomerId IS NULL
        BEGIN
            IF COLUMNPROPERTY(OBJECT_ID('dbo.Customers'), 'CustomerId', 'IsIdentity') = 1
            BEGIN
                INSERT INTO dbo.Customers (FullName, PANNumber, MobileNo, KYCStatus, CreatedAt, BranchId, UserId, AadhaarNumber, DateOfBirth, Gender, Bio, Email, ResidentialAddress)
                VALUES (@FullName, @PAN, @Mobile, 'Verified', GETDATE(), @BranchId, @UserId, @Aadhaar, @Dob, @Gender, @Bio, @Email, @Address);
                SET @CustomerId = SCOPE_IDENTITY();
            END
            ELSE
            BEGIN
                SET @CustomerId = (SELECT ISNULL(MAX(CustomerId), 100) + 1 FROM dbo.Customers);
                INSERT INTO dbo.Customers (CustomerId, FullName, PANNumber, MobileNo, KYCStatus, CreatedAt, BranchId, UserId, AadhaarNumber, DateOfBirth, Gender, Bio, Email, ResidentialAddress)
                VALUES (@CustomerId, @FullName, @PAN, @Mobile, 'Verified', GETDATE(), @BranchId, @UserId, @Aadhaar, @Dob, @Gender, @Bio, @Email, @Address);
            END
        END
        ELSE
        BEGIN
            UPDATE dbo.Customers
            SET UserId = @UserId,
                FullName = @FullName,
                MobileNo = @Mobile,
                KYCStatus = 'Verified',
                AadhaarNumber = @Aadhaar,
                DateOfBirth = @Dob,
                Gender = @Gender,
                Bio = @Bio,
                Email = @Email,
                ResidentialAddress = @Address
            WHERE CustomerId = @CustomerId;
        END

        DECLARE @Prefix VARCHAR(3) = CASE WHEN @AccType = 'Savings' THEN 'SB-' ELSE 'CA-' END;
        SET @NewAccountNumber = CONCAT(@Prefix, RIGHT(CONCAT('0000', CAST(@CustomerId AS VARCHAR(10))), 4), '-2026');
        WHILE EXISTS (SELECT 1 FROM dbo.Accounts WHERE AccountNumber = @NewAccountNumber)
            SET @NewAccountNumber = CONCAT(@Prefix, RIGHT(CAST(ABS(CHECKSUM(NEWID())) AS VARCHAR(10)), 4), '-2026');

        DECLARE @DailyLimit DECIMAL(18,2) = CASE WHEN @AccType = 'Savings' THEN 50000.00 ELSE 200000.00 END;
        DECLARE @NewAccountId INT;

        IF COLUMNPROPERTY(OBJECT_ID('dbo.Accounts'), 'AccountId', 'IsIdentity') = 1
        BEGIN
            INSERT INTO dbo.Accounts (AccountNumber, CustomerId, AccountType, Balance, DailyWithdrawalLimit, AccountStatus, BranchId, AvailableBalance)
            VALUES (@NewAccountNumber, @CustomerId, @AccType, @InitialDeposit, @DailyLimit, 'Active', @BranchId, @InitialDeposit);
            SET @NewAccountId = SCOPE_IDENTITY();
        END
        ELSE
        BEGIN
            SET @NewAccountId = (SELECT ISNULL(MAX(AccountId), 0) + 1 FROM dbo.Accounts);
            INSERT INTO dbo.Accounts (AccountId, AccountNumber, CustomerId, AccountType, Balance, DailyWithdrawalLimit, AccountStatus, BranchId, AvailableBalance)
            VALUES (@NewAccountId, @NewAccountNumber, @CustomerId, @AccType, @InitialDeposit, @DailyLimit, 'Active', @BranchId, @InitialDeposit);
        END

        -- Post initial deposit as balanced double-entry ledger if InitialDeposit > 0
        IF @InitialDeposit > 0
        BEGIN
            DECLARE @GlAccountId INT = (SELECT TOP 1 AccountId FROM dbo.Accounts WHERE AccountNumber = 'GL-VAULT-DEL01');
            IF @GlAccountId IS NOT NULL
            BEGIN
                DECLARE @RefNo VARCHAR(50) = CONCAT('VP-OPEN-', @RequestId, '-', RIGHT(CAST(ABS(CHECKSUM(NEWID())) AS VARCHAR(10)), 4));
                INSERT INTO dbo.TransactionHeaders (
                    ReferenceNo, IdempotencyKey, BranchId, SourceAccountId, TargetAccountId,
                    TxnType, Amount, Currency, TransactionStatus, ApprovalStatus, RiskStatus,
                    InitiatedByUserId, ApprovedByUserId, Remarks, CreatedAtUtc, CompletedAtUtc
                )
                VALUES (
                    @RefNo, CONCAT('OPEN-REQ-', @RequestId), @BranchId, @NewAccountId, NULL,
                    'Deposit', @InitialDeposit, 'INR', 'Completed', 'Approved', 'Normal',
                    @ActorUserId, @ActorUserId, 'Initial opening deposit approved by Bank Manager', SYSUTCDATETIME(), SYSUTCDATETIME()
                );

                DECLARE @TxnHdrId BIGINT = SCOPE_IDENTITY();
                INSERT INTO dbo.LedgerEntries (TransactionId, AccountId, DebitAmount, CreditAmount, EntrySequence)
                VALUES (@TxnHdrId, @GlAccountId, @InitialDeposit, 0.0000, 1),
                       (@TxnHdrId, @NewAccountId, 0.0000, @InitialDeposit, 2);
            END
        END

        UPDATE dbo.AccountOpeningRequests
        SET RequestStatus = 'Approved',
            ReviewedByUserId = @ActorUserId,
            ReviewReason = ISNULL(@Reason, 'Approved by Bank Manager'),
            CreatedAccountId = @NewAccountId,
            ReviewedAtUtc = SYSUTCDATETIME()
        WHERE RequestId = @RequestId;

        INSERT INTO dbo.AuditEvents (ActorUserId, ActorRoleSnapshot, BranchId, ActionCode, EntityType, EntityId, Outcome, DetailsJson)
        VALUES (@ActorUserId, @ActorRole, @BranchId, 'ACCOUNT.OPEN_APPROVED', 'Account', @NewAccountNumber, 'Success',
                CONCAT('{"requestId":', @RequestId, ',"customerId":', @CustomerId, ',"accountType":"', @AccType, '"}'));

        COMMIT TRANSACTION;

        SET @StatusCode = 0;
        SET @StatusMessage = 'Account ' + @NewAccountNumber + ' approved and activated for ' + @FullName + '.';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @StatusCode = 2;
        SET @StatusMessage = 'Approval error: ' + ERROR_MESSAGE();
    END CATCH
END;
GO
