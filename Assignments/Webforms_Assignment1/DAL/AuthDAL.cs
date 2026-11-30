using System;
using System.Collections.Generic;
using System.Data;
using System.Data.SqlClient;
using Webforms_Assignment1.Models;

namespace Webforms_Assignment1.DAL
{
    public class AuthDAL
    {
        public AuthResult RegisterUser(
            string username,
            string email,
            string fullName,
            string passwordHash,
            string passwordSalt,
            string roleName,
            string branchCode = "DEL-01",
            bool mustChangePassword = false,
            int? actorUserId = null,
            string panNumber = null,
            string mobileNo = null)
        {
            var result = new AuthResult();

            using (var conn = DbHelper.GetConnection())
            using (var cmd = new SqlCommand("dbo.usp_RegisterUser", conn))
            {
                cmd.CommandType = CommandType.StoredProcedure;

                cmd.Parameters.Add(new SqlParameter("@Username", SqlDbType.VarChar, 80) { Value = username });
                cmd.Parameters.Add(new SqlParameter("@Email", SqlDbType.VarChar, 150) { Value = email });
                cmd.Parameters.Add(new SqlParameter("@FullName", SqlDbType.NVarChar, 120) { Value = fullName });
                cmd.Parameters.Add(new SqlParameter("@PasswordHash", SqlDbType.VarChar, 256) { Value = passwordHash });
                cmd.Parameters.Add(new SqlParameter("@PasswordSalt", SqlDbType.VarChar, 128) { Value = passwordSalt });
                cmd.Parameters.Add(new SqlParameter("@RoleName", SqlDbType.VarChar, 50) { Value = roleName });
                cmd.Parameters.Add(new SqlParameter("@BranchCode", SqlDbType.VarChar, 20)
                {
                    Value = string.IsNullOrWhiteSpace(branchCode) ? "DEL-01" : branchCode
                });
                cmd.Parameters.Add(new SqlParameter("@MustChangePassword", SqlDbType.Bit) { Value = mustChangePassword });
                cmd.Parameters.Add(new SqlParameter("@ActorUserId", SqlDbType.Int)
                {
                    Value = actorUserId.HasValue ? (object)actorUserId.Value : DBNull.Value
                });
                cmd.Parameters.Add(new SqlParameter("@PANNumber", SqlDbType.VarChar, 10)
                {
                    Value = !string.IsNullOrWhiteSpace(panNumber) ? (object)panNumber.Trim().ToUpperInvariant() : DBNull.Value
                });
                cmd.Parameters.Add(new SqlParameter("@MobileNo", SqlDbType.VarChar, 15)
                {
                    Value = !string.IsNullOrWhiteSpace(mobileNo) ? (object)mobileNo.Trim() : DBNull.Value
                });

                var pNewUserId = new SqlParameter("@NewUserId", SqlDbType.Int) { Direction = ParameterDirection.Output };
                var pStatusCode = new SqlParameter("@StatusCode", SqlDbType.Int) { Direction = ParameterDirection.Output };
                var pStatusMessage = new SqlParameter("@StatusMessage", SqlDbType.VarChar, 255) { Direction = ParameterDirection.Output };

                cmd.Parameters.Add(pNewUserId);
                cmd.Parameters.Add(pStatusCode);
                cmd.Parameters.Add(pStatusMessage);

                conn.Open();
                cmd.ExecuteNonQuery();

                result.StatusCode = pStatusCode.Value != DBNull.Value ? Convert.ToInt32(pStatusCode.Value) : 2;
                result.Success = result.StatusCode == 0;
                result.Message = pStatusMessage.Value != DBNull.Value ? pStatusMessage.Value.ToString() : string.Empty;
                if (pNewUserId.Value != DBNull.Value)
                {
                    result.UserId = Convert.ToInt32(pNewUserId.Value);
                }
            }

            return result;
        }

        public UserRecord GetUserForLogin(string usernameOrEmail)
        {
            if (string.IsNullOrWhiteSpace(usernameOrEmail))
            {
                return null;
            }

            using (var conn = DbHelper.GetConnection())
            using (var cmd = new SqlCommand("dbo.usp_GetUserForLogin", conn))
            {
                cmd.CommandType = CommandType.StoredProcedure;
                cmd.Parameters.Add(new SqlParameter("@Username", SqlDbType.VarChar, 80) { Value = usernameOrEmail.Trim() });

                conn.Open();
                using (var reader = cmd.ExecuteReader())
                {
                    if (!reader.Read())
                    {
                        return null;
                    }

                    return new UserRecord
                    {
                        UserId = Convert.ToInt32(reader["UserId"]),
                        Username = reader["Username"].ToString(),
                        Email = reader["Email"].ToString(),
                        FullName = reader["FullName"].ToString(),
                        PasswordHash = reader["PasswordHash"].ToString(),
                        PasswordSalt = reader["PasswordSalt"].ToString(),
                        RoleName = reader["RoleName"].ToString(),
                        BranchId = reader["BranchId"] != DBNull.Value ? Convert.ToInt32(reader["BranchId"]) : (int?)null,
                        BranchCode = reader["BranchCode"] != DBNull.Value ? reader["BranchCode"].ToString() : null,
                        BranchName = reader["BranchName"] != DBNull.Value ? reader["BranchName"].ToString() : null,
                        IsActive = Convert.ToBoolean(reader["IsActive"]),
                        RegistrationApprovalStatus = reader["RegistrationStatus"] != DBNull.Value
                            ? reader["RegistrationStatus"].ToString()
                            : (reader["RegistrationApprovalStatus"] != DBNull.Value ? reader["RegistrationApprovalStatus"].ToString() : "Approved"),
                        RequestedRoleName = reader["RequestedRoleName"] != DBNull.Value ? reader["RequestedRoleName"].ToString() : reader["RoleName"].ToString(),
                        FailedLoginCount = Convert.ToInt32(reader["FailedLoginCount"]),
                        LockedUntilUtc = reader["LockedUntilUtc"] != DBNull.Value ? Convert.ToDateTime(reader["LockedUntilUtc"]) : (DateTime?)null,
                        LastLoginUtc = reader["LastLoginAtUtc"] != DBNull.Value ? Convert.ToDateTime(reader["LastLoginAtUtc"]) : (DateTime?)null,
                        MustChangePassword = Convert.ToBoolean(reader["MustChangePassword"]),
                        MfaEnabled = Convert.ToBoolean(reader["MfaEnabled"])
                    };
                }
            }
        }

        public void RecordLoginAttempt(int userId, bool isSuccess, int maxAttempts = 5, int lockoutMinutes = 15, string sourceIp = null)
        {
            using (var conn = DbHelper.GetConnection())
            using (var cmd = new SqlCommand("dbo.usp_RecordLoginAttempt", conn))
            {
                cmd.CommandType = CommandType.StoredProcedure;
                cmd.Parameters.Add(new SqlParameter("@UserId", SqlDbType.Int) { Value = userId });
                cmd.Parameters.Add(new SqlParameter("@IsSuccess", SqlDbType.Bit) { Value = isSuccess });
                cmd.Parameters.Add(new SqlParameter("@MaxAttempts", SqlDbType.Int) { Value = maxAttempts });
                cmd.Parameters.Add(new SqlParameter("@LockoutMinutes", SqlDbType.Int) { Value = lockoutMinutes });
                cmd.Parameters.Add(new SqlParameter("@SourceIp", SqlDbType.VarChar, 45)
                {
                    Value = !string.IsNullOrWhiteSpace(sourceIp) ? (object)sourceIp : DBNull.Value
                });

                conn.Open();
                cmd.ExecuteNonQuery();
            }
        }

        public List<string> GetUserPermissions(int userId)
        {
            var permissions = new List<string>();

            using (var conn = DbHelper.GetConnection())
            using (var cmd = new SqlCommand("dbo.usp_GetUserPermissions", conn))
            {
                cmd.CommandType = CommandType.StoredProcedure;
                cmd.Parameters.Add(new SqlParameter("@UserId", SqlDbType.Int) { Value = userId });

                conn.Open();
                using (var reader = cmd.ExecuteReader())
                {
                    while (reader.Read())
                    {
                        permissions.Add(reader["PermissionCode"].ToString());
                    }
                }
            }

            return permissions;
        }

        public List<UserRecord> GetAllUsersWithRoles()
        {
            var users = new List<UserRecord>();

            using (var conn = DbHelper.GetConnection())
            using (var cmd = new SqlCommand("dbo.usp_GetAllUsersWithRoles", conn))
            {
                cmd.CommandType = CommandType.StoredProcedure;

                conn.Open();
                using (var reader = cmd.ExecuteReader())
                {
                    while (reader.Read())
                    {
                        users.Add(new UserRecord
                        {
                            UserId = Convert.ToInt32(reader["UserId"]),
                            Username = reader["Username"].ToString(),
                            Email = reader["Email"].ToString(),
                            FullName = reader["FullName"].ToString(),
                            RoleName = reader["RoleName"].ToString(),
                            BranchId = reader["BranchId"] != DBNull.Value ? Convert.ToInt32(reader["BranchId"]) : (int?)null,
                            BranchCode = reader["BranchCode"] != DBNull.Value ? reader["BranchCode"].ToString() : null,
                            BranchName = reader["BranchName"] != DBNull.Value ? reader["BranchName"].ToString() : null,
                            IsActive = Convert.ToBoolean(reader["IsActive"]),
                            FailedLoginCount = Convert.ToInt32(reader["FailedLoginCount"]),
                            LockedUntilUtc = reader["LockedUntilUtc"] != DBNull.Value ? Convert.ToDateTime(reader["LockedUntilUtc"]) : (DateTime?)null,
                            LastLoginUtc = reader["LastLoginAtUtc"] != DBNull.Value ? Convert.ToDateTime(reader["LastLoginAtUtc"]) : (DateTime?)null,
                            MfaEnabled = Convert.ToBoolean(reader["MfaEnabled"]),
                            CreatedAtUtc = Convert.ToDateTime(reader["CreatedAtUtc"])
                        });
                    }
                }
            }

            return users;
        }

        public AuthResult AssignUserRole(int targetUserId, string roleName, int actorUserId)
        {
            var result = new AuthResult();

            using (var conn = DbHelper.GetConnection())
            using (var cmd = new SqlCommand("dbo.usp_AssignUserRole", conn))
            {
                cmd.CommandType = CommandType.StoredProcedure;
                cmd.Parameters.Add(new SqlParameter("@TargetUserId", SqlDbType.Int) { Value = targetUserId });
                cmd.Parameters.Add(new SqlParameter("@RoleName", SqlDbType.VarChar, 50) { Value = roleName });
                cmd.Parameters.Add(new SqlParameter("@ActorUserId", SqlDbType.Int) { Value = actorUserId });

                var pStatusCode = new SqlParameter("@StatusCode", SqlDbType.Int) { Direction = ParameterDirection.Output };
                var pStatusMessage = new SqlParameter("@StatusMessage", SqlDbType.VarChar, 255) { Direction = ParameterDirection.Output };
                cmd.Parameters.Add(pStatusCode);
                cmd.Parameters.Add(pStatusMessage);

                conn.Open();
                cmd.ExecuteNonQuery();

                result.StatusCode = pStatusCode.Value != DBNull.Value ? Convert.ToInt32(pStatusCode.Value) : 2;
                result.Success = result.StatusCode == 0;
                result.Message = pStatusMessage.Value != DBNull.Value ? pStatusMessage.Value.ToString() : string.Empty;
            }

            return result;
        }

        public AuthResult ToggleUserStatus(int targetUserId, bool isActive, int actorUserId)
        {
            var result = new AuthResult();

            using (var conn = DbHelper.GetConnection())
            using (var cmd = new SqlCommand("dbo.usp_ToggleUserStatus", conn))
            {
                cmd.CommandType = CommandType.StoredProcedure;
                cmd.Parameters.Add(new SqlParameter("@TargetUserId", SqlDbType.Int) { Value = targetUserId });
                cmd.Parameters.Add(new SqlParameter("@IsActive", SqlDbType.Bit) { Value = isActive });
                cmd.Parameters.Add(new SqlParameter("@ActorUserId", SqlDbType.Int) { Value = actorUserId });

                var pStatusCode = new SqlParameter("@StatusCode", SqlDbType.Int) { Direction = ParameterDirection.Output };
                var pStatusMessage = new SqlParameter("@StatusMessage", SqlDbType.VarChar, 255) { Direction = ParameterDirection.Output };
                cmd.Parameters.Add(pStatusCode);
                cmd.Parameters.Add(pStatusMessage);

                conn.Open();
                cmd.ExecuteNonQuery();

                result.StatusCode = pStatusCode.Value != DBNull.Value ? Convert.ToInt32(pStatusCode.Value) : 2;
                result.Success = result.StatusCode == 0;
                result.Message = pStatusMessage.Value != DBNull.Value ? pStatusMessage.Value.ToString() : string.Empty;
            }

            return result;
        }

        public void LogAuditEvent(AuditEventRecord audit)
        {
            if (audit == null)
            {
                throw new ArgumentNullException(nameof(audit));
            }

            using (var conn = DbHelper.GetConnection())
            using (var cmd = new SqlCommand("dbo.usp_LogAuditEvent", conn))
            {
                cmd.CommandType = CommandType.StoredProcedure;
                cmd.Parameters.Add(new SqlParameter("@ActorUserId", SqlDbType.Int)
                {
                    Value = audit.ActorUserId.HasValue ? (object)audit.ActorUserId.Value : DBNull.Value
                });
                cmd.Parameters.Add(new SqlParameter("@ActorRoleSnapshot", SqlDbType.VarChar, 100)
                {
                    Value = !string.IsNullOrWhiteSpace(audit.ActorRoleSnapshot) ? (object)audit.ActorRoleSnapshot : DBNull.Value
                });
                cmd.Parameters.Add(new SqlParameter("@BranchId", SqlDbType.Int)
                {
                    Value = audit.BranchId.HasValue ? (object)audit.BranchId.Value : DBNull.Value
                });
                cmd.Parameters.Add(new SqlParameter("@ActionCode", SqlDbType.VarChar, 60) { Value = audit.ActionCode });
                cmd.Parameters.Add(new SqlParameter("@EntityType", SqlDbType.VarChar, 50) { Value = audit.EntityType });
                cmd.Parameters.Add(new SqlParameter("@EntityId", SqlDbType.VarChar, 50)
                {
                    Value = !string.IsNullOrWhiteSpace(audit.EntityId) ? (object)audit.EntityId : DBNull.Value
                });
                cmd.Parameters.Add(new SqlParameter("@CorrelationId", SqlDbType.VarChar, 64)
                {
                    Value = !string.IsNullOrWhiteSpace(audit.CorrelationId) ? (object)audit.CorrelationId : DBNull.Value
                });
                cmd.Parameters.Add(new SqlParameter("@Outcome", SqlDbType.VarChar, 20) { Value = audit.Outcome });
                cmd.Parameters.Add(new SqlParameter("@ReasonCode", SqlDbType.VarChar, 100)
                {
                    Value = !string.IsNullOrWhiteSpace(audit.ReasonCode) ? (object)audit.ReasonCode : DBNull.Value
                });
                cmd.Parameters.Add(new SqlParameter("@SourceIp", SqlDbType.VarChar, 45)
                {
                    Value = !string.IsNullOrWhiteSpace(audit.SourceIp) ? (object)audit.SourceIp : DBNull.Value
                });
                cmd.Parameters.Add(new SqlParameter("@DetailsJson", SqlDbType.NVarChar, -1)
                {
                    Value = !string.IsNullOrWhiteSpace(audit.Details) ? (object)audit.Details : DBNull.Value
                });

                conn.Open();
                cmd.ExecuteNonQuery();
            }
        }

        public List<AuditEventRecord> GetAuditEvents(string actionCode = null, int? actorUserId = null, int topN = 200)
        {
            var events = new List<AuditEventRecord>();

            using (var conn = DbHelper.GetConnection())
            using (var cmd = new SqlCommand("dbo.usp_GetAuditEvents", conn))
            {
                cmd.CommandType = CommandType.StoredProcedure;
                cmd.Parameters.Add(new SqlParameter("@ActionCode", SqlDbType.VarChar, 60)
                {
                    Value = !string.IsNullOrWhiteSpace(actionCode) ? (object)actionCode : DBNull.Value
                });
                cmd.Parameters.Add(new SqlParameter("@ActorUserId", SqlDbType.Int)
                {
                    Value = actorUserId.HasValue ? (object)actorUserId.Value : DBNull.Value
                });
                cmd.Parameters.Add(new SqlParameter("@TopN", SqlDbType.Int) { Value = topN });

                conn.Open();
                using (var reader = cmd.ExecuteReader())
                {
                    while (reader.Read())
                    {
                        events.Add(new AuditEventRecord
                        {
                            AuditEventId = Convert.ToInt64(reader["AuditEventId"]),
                            OccurredAtUtc = Convert.ToDateTime(reader["OccurredAtUtc"]),
                            ActorUserId = reader["ActorUserId"] != DBNull.Value ? Convert.ToInt32(reader["ActorUserId"]) : (int?)null,
                            ActorUsername = reader["ActorUsername"] != DBNull.Value ? reader["ActorUsername"].ToString() : null,
                            ActorRoleSnapshot = reader["ActorRoleSnapshot"] != DBNull.Value ? reader["ActorRoleSnapshot"].ToString() : null,
                            BranchId = reader["BranchId"] != DBNull.Value ? Convert.ToInt32(reader["BranchId"]) : (int?)null,
                            ActionCode = reader["ActionCode"].ToString(),
                            EntityType = reader["EntityType"].ToString(),
                            EntityId = reader["EntityId"] != DBNull.Value ? reader["EntityId"].ToString() : null,
                            CorrelationId = reader["CorrelationId"] != DBNull.Value ? reader["CorrelationId"].ToString() : null,
                            Outcome = reader["Outcome"].ToString(),
                            ReasonCode = reader["ReasonCode"] != DBNull.Value ? reader["ReasonCode"].ToString() : null,
                            SourceIp = reader["SourceIp"] != DBNull.Value ? reader["SourceIp"].ToString() : null,
                            Details = reader["DetailsJson"] != DBNull.Value ? reader["DetailsJson"].ToString() : null
                        });
                    }
                }
            }

            return events;
        }

        public List<PendingUserRegistration> GetPendingUserRegistrations(int actorUserId)
        {
            var list = new List<PendingUserRegistration>();

            using (var conn = DbHelper.GetConnection())
            using (var cmd = new SqlCommand("dbo.usp_GetPendingUserRegistrations", conn))
            {
                cmd.CommandType = CommandType.StoredProcedure;
                cmd.Parameters.Add(new SqlParameter("@ApproverUserId", SqlDbType.Int) { Value = actorUserId });

                conn.Open();
                using (var reader = cmd.ExecuteReader())
                {
                    while (reader.Read())
                    {
                        list.Add(new PendingUserRegistration
                        {
                            UserId = Convert.ToInt32(reader["UserId"]),
                            Username = reader["Username"].ToString(),
                            Email = reader["Email"].ToString(),
                            FullName = reader["FullName"].ToString(),
                            RoleName = reader["RequestedRoleName"] != DBNull.Value ? reader["RequestedRoleName"].ToString() : reader["RoleName"].ToString(),
                            BranchId = reader["BranchId"] != DBNull.Value ? Convert.ToInt32(reader["BranchId"]) : (int?)null,
                            BranchCode = reader["BranchCode"] != DBNull.Value ? reader["BranchCode"].ToString() : null,
                            BranchName = reader["BranchName"] != DBNull.Value ? reader["BranchName"].ToString() : null,
                            RegistrationApprovalStatus = reader["RegistrationStatus"] != DBNull.Value
                                ? reader["RegistrationStatus"].ToString()
                                : reader["RegistrationApprovalStatus"].ToString(),
                            CreatedAtUtc = Convert.ToDateTime(reader["CreatedAtUtc"])
                        });
                    }
                }
            }

            return list;
        }

        public AuthResult ApproveOrRejectUserRegistration(int targetUserId, int actorUserId, string decision, string reason)
        {
            var result = new AuthResult();

            using (var conn = DbHelper.GetConnection())
            using (var cmd = new SqlCommand("dbo.usp_ApproveOrRejectUserRegistration", conn))
            {
                cmd.CommandType = CommandType.StoredProcedure;
                cmd.Parameters.Add(new SqlParameter("@TargetUserId", SqlDbType.Int) { Value = targetUserId });
                cmd.Parameters.Add(new SqlParameter("@ActorUserId", SqlDbType.Int) { Value = actorUserId });
                cmd.Parameters.Add(new SqlParameter("@Decision", SqlDbType.VarChar, 20) { Value = decision });
                cmd.Parameters.Add(new SqlParameter("@Reason", SqlDbType.NVarChar, 255)
                {
                    Value = !string.IsNullOrWhiteSpace(reason) ? (object)reason.Trim() : DBNull.Value
                });

                var pStatusCode = new SqlParameter("@StatusCode", SqlDbType.Int) { Direction = ParameterDirection.Output };
                var pStatusMessage = new SqlParameter("@StatusMessage", SqlDbType.VarChar, 255) { Direction = ParameterDirection.Output };
                cmd.Parameters.Add(pStatusCode);
                cmd.Parameters.Add(pStatusMessage);

                conn.Open();
                cmd.ExecuteNonQuery();

                result.StatusCode = pStatusCode.Value != DBNull.Value ? Convert.ToInt32(pStatusCode.Value) : 2;
                result.Success = result.StatusCode == 0;
                result.Message = pStatusMessage.Value != DBNull.Value ? pStatusMessage.Value.ToString() : string.Empty;
            }

            return result;
        }
    }
}
