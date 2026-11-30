using System;
using System.Collections.Generic;

namespace Webforms_Assignment1.Models
{
    public class UserRecord
    {
        public int UserId { get; set; }
        public string Username { get; set; }
        public string FullName { get; set; }
        public string Email { get; set; }
        public string PasswordHash { get; set; }
        public string PasswordSalt { get; set; }
        public string RoleName { get; set; }
        public int? BranchId { get; set; }
        public string BranchCode { get; set; }
        public string BranchName { get; set; }
        public bool IsActive { get; set; }
        public string RegistrationApprovalStatus { get; set; }
        public string RegistrationStatus { get { return RegistrationApprovalStatus; } set { RegistrationApprovalStatus = value; } }
        public string RequestedRoleName { get; set; }
        public int FailedLoginCount { get; set; }
        public DateTime? LockedUntilUtc { get; set; }
        public DateTime? LastLoginUtc { get; set; }
        public bool MustChangePassword { get; set; }
        public DateTime CreatedAtUtc { get; set; }
        public bool MfaEnabled { get; set; }
    }

    public class RoleRecord
    {
        public int RoleId { get; set; }
        public string RoleName { get; set; }
        public string Description { get; set; }
    }

    public class MfaState
    {
        public int UserId { get; set; }
        public bool IsEnabled { get; set; }
        public string SecretEncrypted { get; set; }
        public long LastAcceptedTimeStep { get; set; }
        public int FailedAttemptCount { get; set; }
        public DateTime? LockedUntilUtc { get; set; }
        public DateTime? EnabledAtUtc { get; set; }
        public DateTime? UpdatedAtUtc { get; set; }
        public int RemainingRecoveryCodes { get; set; }
        public Guid? PendingChallengeId { get; set; }
        public string PendingSecretEncrypted { get; set; }
    }

    public class EnrollmentChallengeResult
    {
        public bool Success { get; set; }
        public string Message { get; set; }
        public Guid ChallengeId { get; set; }
        public string ManualEntryKey { get; set; }
        public string OtpAuthUri { get; set; }
        public byte[] QrCodePngBytes { get; set; }
        public string QrCodeBase64 { get; set; }
        public DateTime ExpiresAtUtc { get; set; }
    }

    public class AuditEventRecord
    {
        public long AuditEventId { get; set; }
        public DateTime OccurredAtUtc { get; set; }
        public int? ActorUserId { get; set; }
        public string ActorUsername { get; set; }
        public string ActorRoleSnapshot { get; set; }
        public int? BranchId { get; set; }
        public string ActionCode { get; set; }
        public string EntityType { get; set; }
        public string EntityId { get; set; }
        public string CorrelationId { get; set; }
        public string Outcome { get; set; }
        public string ReasonCode { get; set; }
        public string SourceIp { get; set; }
        public string Details { get; set; }
    }

    public class AuthResult
    {
        public bool Success { get; set; }
        public int StatusCode { get; set; }
        public string Message { get; set; }
        public int? UserId { get; set; }
    }

    public class LoginResult
    {
        public bool Success { get; set; }
        public bool RequiresMfa { get; set; }
        public bool IsLockedOut { get; set; }
        public DateTime? LockedUntilUtc { get; set; }
        public string Message { get; set; }
        public UserRecord User { get; set; }
        public List<string> Permissions { get; set; } = new List<string>();
    }

    public class MfaVerifyResult
    {
        public bool Success { get; set; }
        public bool IsLockedOut { get; set; }
        public DateTime? LockedUntilUtc { get; set; }
        public string Message { get; set; }
        public List<string> RecoveryCodes { get; set; } = new List<string>();
    }

    public class PendingUserRegistration
    {
        public int UserId { get; set; }
        public string Username { get; set; }
        public string Email { get; set; }
        public string FullName { get; set; }
        public string RoleName { get; set; }
        public int? BranchId { get; set; }
        public string BranchCode { get; set; }
        public string BranchName { get; set; }
        public string RegistrationApprovalStatus { get; set; }
        public DateTime CreatedAtUtc { get; set; }
    }

    public class PendingRegistrationItem : PendingUserRegistration
    {
    }
}
