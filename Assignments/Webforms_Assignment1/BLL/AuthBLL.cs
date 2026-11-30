using System;
using System.Collections.Generic;
using System.Text.RegularExpressions;
using Webforms_Assignment1.DAL;
using Webforms_Assignment1.Models;

namespace Webforms_Assignment1.BLL
{
    public class AuthBLL
    {
        public const int MaxLoginAttempts = 5;
        public const int LockoutMinutes = 15;

        private readonly AuthDAL _authDal = new AuthDAL();

        private static readonly HashSet<string> SelfRegistrationRoles = new HashSet<string>(StringComparer.OrdinalIgnoreCase)
        {
            "Customer", "Teller", "Supervisor", "BranchManager", "Auditor"
        };

        public AuthResult RegisterUser(
            string username,
            string email,
            string fullName,
            string password,
            string roleName = "Customer",
            string branchCode = "DEL-01",
            bool mustChangePassword = false,
            string panNumber = null,
            string mobileNo = null)
        {
            if (string.IsNullOrWhiteSpace(username) || username.Trim().Length < 3)
            {
                return new AuthResult { Success = false, StatusCode = 1, Message = "Username must be at least 3 characters." };
            }

            if (string.IsNullOrWhiteSpace(email) || !email.Contains("@"))
            {
                return new AuthResult { Success = false, StatusCode = 1, Message = "A valid email address is required." };
            }

            if (string.IsNullOrWhiteSpace(fullName))
            {
                return new AuthResult { Success = false, StatusCode = 1, Message = "Full name is required." };
            }

            string passwordError;
            if (!ValidatePasswordStrength(password, out passwordError))
            {
                return new AuthResult { Success = false, StatusCode = 1, Message = passwordError };
            }

            string effectiveRole = string.IsNullOrWhiteSpace(roleName) ? "Customer" : roleName.Trim();
            if (!AuthSession.HasPermission("USER.CREATE") && !SelfRegistrationRoles.Contains(effectiveRole))
            {
                return new AuthResult { Success = false, StatusCode = 403, Message = "Selected role is not permitted for self-registration." };
            }

            string effectiveBranch = string.IsNullOrWhiteSpace(branchCode) ? "DEL-01" : branchCode.Trim();

            string hash;
            string salt;
            PasswordHasher.HashPassword(password, out hash, out salt);

            int? actorUserId = AuthSession.IsAuthenticated ? AuthSession.CurrentUserId : null;

            return _authDal.RegisterUser(
                username.Trim(),
                email.Trim(),
                fullName.Trim(),
                hash,
                salt,
                effectiveRole,
                effectiveBranch,
                mustChangePassword,
                actorUserId,
                panNumber,
                mobileNo);
        }

        public LoginResult LoginWithPassword(string usernameOrEmail, string password)
        {
            if (string.IsNullOrWhiteSpace(usernameOrEmail) || string.IsNullOrEmpty(password))
            {
                return new LoginResult { Success = false, Message = "Invalid username or password." };
            }

            string sourceIp = AuthSession.GetClientIp();
            UserRecord user = _authDal.GetUserForLogin(usernameOrEmail.Trim());

            if (user == null)
            {
                LogAudit(null, null, null, "AUTH.LOGIN_FAILED", "User", usernameOrEmail.Trim(), "Failure", "USER_NOT_FOUND", sourceIp, null);
                return new LoginResult { Success = false, Message = "Invalid username or password." };
            }

            if (string.Equals(user.RegistrationApprovalStatus, "Pending", StringComparison.OrdinalIgnoreCase) ||
                string.Equals(user.RegistrationApprovalStatus, "PendingApproval", StringComparison.OrdinalIgnoreCase))
            {
                string requestedRole = !string.IsNullOrWhiteSpace(user.RequestedRoleName) ? user.RequestedRoleName : user.RoleName;
                LogAudit(user.UserId, user.RoleName, user.BranchId, "AUTH.LOGIN_FAILED", "User", user.UserId.ToString(), "Failure", "REGISTRATION_PENDING", sourceIp, null);
                return new LoginResult { Success = false, Message = "Your registration for role '" + requestedRole + "' is pending approval by a higher authority." };
            }

            if (string.Equals(user.RegistrationApprovalStatus, "Rejected", StringComparison.OrdinalIgnoreCase))
            {
                LogAudit(user.UserId, user.RoleName, user.BranchId, "AUTH.LOGIN_FAILED", "User", user.UserId.ToString(), "Failure", "REGISTRATION_REJECTED", sourceIp, null);
                return new LoginResult { Success = false, Message = "Your registration request was rejected." };
            }

            if (!user.IsActive)
            {
                LogAudit(user.UserId, user.RoleName, user.BranchId, "AUTH.LOGIN_FAILED", "User", user.UserId.ToString(), "Failure", "ACCOUNT_DISABLED", sourceIp, null);
                return new LoginResult { Success = false, Message = "Account is disabled. Contact your administrator." };
            }

            if (CheckLockout(user))
            {
                LogAudit(user.UserId, user.RoleName, user.BranchId, "AUTH.LOGIN_LOCKED", "User", user.UserId.ToString(), "Failure", "ACCOUNT_LOCKED", sourceIp, null);
                return new LoginResult
                {
                    Success = false,
                    IsLockedOut = true,
                    LockedUntilUtc = user.LockedUntilUtc,
                    Message = "Account is temporarily locked due to multiple failed login attempts. Please try again later."
                };
            }

            bool valid = PasswordHasher.VerifyPassword(password, user.PasswordHash, user.PasswordSalt);
            if (!valid)
            {
                _authDal.RecordLoginAttempt(user.UserId, false, MaxLoginAttempts, LockoutMinutes, sourceIp);
                bool nowLocked = user.FailedLoginCount + 1 >= MaxLoginAttempts;
                return new LoginResult
                {
                    Success = false,
                    IsLockedOut = nowLocked,
                    Message = nowLocked
                        ? "Account has been temporarily locked due to multiple failed login attempts."
                        : "Invalid username or password."
                };
            }

            _authDal.RecordLoginAttempt(user.UserId, true, MaxLoginAttempts, LockoutMinutes, sourceIp);
            List<string> permissions = _authDal.GetUserPermissions(user.UserId);

            if (user.MfaEnabled)
            {
                AuthSession.SetPendingMfa(user);
                return new LoginResult
                {
                    Success = true,
                    RequiresMfa = true,
                    User = user,
                    Permissions = permissions,
                    Message = "MFA verification required."
                };
            }

            AuthSession.EstablishAuthenticatedSession(user, permissions);
            return new LoginResult
            {
                Success = true,
                RequiresMfa = false,
                User = user,
                Permissions = permissions,
                Message = "Login successful."
            };
        }

        public LoginResult CompleteMfaLogin()
        {
            string pendingUsername = AuthSession.PendingMfaUsername;
            if (string.IsNullOrWhiteSpace(pendingUsername))
            {
                return new LoginResult { Success = false, Message = "MFA session expired. Please log in again." };
            }

            return CompleteMfaLogin(pendingUsername);
        }

        public LoginResult CompleteMfaLogin(string username)
        {
            if (string.IsNullOrWhiteSpace(username))
            {
                return new LoginResult { Success = false, Message = "Invalid MFA session." };
            }

            UserRecord user = _authDal.GetUserForLogin(username.Trim());
            if (user == null || !user.IsActive)
            {
                AuthSession.ClearSession();
                return new LoginResult { Success = false, Message = "Account is unavailable." };
            }

            List<string> permissions = _authDal.GetUserPermissions(user.UserId);
            AuthSession.EstablishAuthenticatedSession(user, permissions);

            return new LoginResult
            {
                Success = true,
                RequiresMfa = false,
                User = user,
                Permissions = permissions,
                Message = "MFA login successful."
            };
        }

        public void Logout()
        {
            if (AuthSession.IsAuthenticated)
            {
                LogAudit(
                    AuthSession.CurrentUserId,
                    AuthSession.CurrentRole,
                    AuthSession.CurrentBranchId,
                    "AUTH.LOGOUT",
                    "User",
                    AuthSession.CurrentUserId.Value.ToString(),
                    "Success",
                    null,
                    AuthSession.GetClientIp(),
                    null);
            }

            AuthSession.ClearSession();
        }

        public bool CheckLockout(UserRecord user)
        {
            if (user == null || !user.LockedUntilUtc.HasValue)
            {
                return false;
            }

            return user.LockedUntilUtc.Value > DateTime.UtcNow;
        }

        public List<UserRecord> GetAllUsersWithRoles()
        {
            if (!AuthSession.HasPermission("USER.CREATE") &&
                !AuthSession.HasPermission("ROLE.ASSIGN") &&
                !AuthSession.HasPermission("USER.DISABLE"))
            {
                throw new UnauthorizedAccessException("Insufficient permissions to view users.");
            }

            return _authDal.GetAllUsersWithRoles();
        }

        public AuthResult AssignUserRole(int targetUserId, string roleName)
        {
            if (!AuthSession.HasPermission("ROLE.ASSIGN") || !AuthSession.CurrentUserId.HasValue)
            {
                return new AuthResult { Success = false, StatusCode = 403, Message = "Permission denied." };
            }

            return _authDal.AssignUserRole(targetUserId, roleName, AuthSession.CurrentUserId.Value);
        }

        public AuthResult ToggleUserStatus(int targetUserId, bool isActive)
        {
            if (!AuthSession.HasPermission("USER.DISABLE") || !AuthSession.CurrentUserId.HasValue)
            {
                return new AuthResult { Success = false, StatusCode = 403, Message = "Permission denied." };
            }

            return _authDal.ToggleUserStatus(targetUserId, isActive, AuthSession.CurrentUserId.Value);
        }

        public List<PendingUserRegistration> GetPendingUserRegistrations()
        {
            if (!AuthSession.IsAuthenticated || !AuthSession.CurrentUserId.HasValue)
            {
                throw new UnauthorizedAccessException("Authentication is required.");
            }

            return _authDal.GetPendingUserRegistrations(AuthSession.CurrentUserId.Value);
        }

        public AuthResult ApproveOrRejectUserRegistration(int targetUserId, string decision, string reason)
        {
            if (!AuthSession.IsAuthenticated || !AuthSession.CurrentUserId.HasValue)
            {
                return new AuthResult { Success = false, StatusCode = 401, Message = "Authentication is required." };
            }

            return _authDal.ApproveOrRejectUserRegistration(targetUserId, AuthSession.CurrentUserId.Value, decision, reason);
        }

        public List<AuditEventRecord> GetRecentSecurityEvents(int? userId = null, int topN = 50)
        {
            return _authDal.GetAuditEvents(null, userId, topN);
        }

        public void LogAudit(
            int? actorUserId,
            string actorRoleSnapshot,
            int? branchId,
            string actionCode,
            string entityType,
            string entityId,
            string outcome,
            string reasonCode,
            string sourceIp,
            string detailsJson,
            string correlationId = null)
        {
            _authDal.LogAuditEvent(new AuditEventRecord
            {
                ActorUserId = actorUserId,
                ActorRoleSnapshot = actorRoleSnapshot,
                BranchId = branchId,
                ActionCode = actionCode,
                EntityType = entityType,
                EntityId = entityId,
                CorrelationId = correlationId,
                Outcome = outcome,
                ReasonCode = reasonCode,
                SourceIp = sourceIp,
                Details = detailsJson
            });
        }

        public static bool ValidatePasswordStrength(string password, out string errorMessage)
        {
            if (string.IsNullOrEmpty(password) || password.Length < 8)
            {
                errorMessage = "Password must be at least 8 characters long.";
                return false;
            }

            if (!Regex.IsMatch(password, "[A-Z]") ||
                !Regex.IsMatch(password, "[a-z]") ||
                !Regex.IsMatch(password, "[0-9]") ||
                !Regex.IsMatch(password, "[^a-zA-Z0-9]"))
            {
                errorMessage = "Password must contain uppercase, lowercase, digit, and special character.";
                return false;
            }

            errorMessage = null;
            return true;
        }
    }
}
