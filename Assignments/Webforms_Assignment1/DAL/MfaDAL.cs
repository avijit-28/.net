using System;
using System.Collections.Generic;
using System.Data;
using System.Data.SqlClient;
using Webforms_Assignment1.Models;

namespace Webforms_Assignment1.DAL
{
    public class MfaDAL
    {
        public void BeginMfaEnrollment(int userId, Guid challengeId, string secretEncrypted, DateTime expiresAtUtc)
        {
            using (var conn = DbHelper.GetConnection())
            using (var cmd = new SqlCommand("dbo.usp_BeginMfaEnrollment", conn))
            {
                cmd.CommandType = CommandType.StoredProcedure;
                cmd.Parameters.Add(new SqlParameter("@UserId", SqlDbType.Int) { Value = userId });
                cmd.Parameters.Add(new SqlParameter("@ChallengeId", SqlDbType.UniqueIdentifier) { Value = challengeId });
                cmd.Parameters.Add(new SqlParameter("@SecretEncrypted", SqlDbType.NVarChar, 512) { Value = secretEncrypted });
                cmd.Parameters.Add(new SqlParameter("@ExpiresAtUtc", SqlDbType.DateTime2, 3) { Value = expiresAtUtc });

                conn.Open();
                cmd.ExecuteNonQuery();
            }
        }

        public AuthResult ConfirmMfaEnrollment(int userId, Guid challengeId, long timeStep)
        {
            var result = new AuthResult();

            using (var conn = DbHelper.GetConnection())
            using (var cmd = new SqlCommand("dbo.usp_ConfirmMfaEnrollment", conn))
            {
                cmd.CommandType = CommandType.StoredProcedure;
                cmd.Parameters.Add(new SqlParameter("@UserId", SqlDbType.Int) { Value = userId });
                cmd.Parameters.Add(new SqlParameter("@ChallengeId", SqlDbType.UniqueIdentifier) { Value = challengeId });
                cmd.Parameters.Add(new SqlParameter("@TimeStep", SqlDbType.BigInt) { Value = timeStep });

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

        public MfaState GetUserMfaState(int userId)
        {
            using (var conn = DbHelper.GetConnection())
            using (var cmd = new SqlCommand("dbo.usp_GetUserMfaState", conn))
            {
                cmd.CommandType = CommandType.StoredProcedure;
                cmd.Parameters.Add(new SqlParameter("@UserId", SqlDbType.Int) { Value = userId });

                conn.Open();
                using (var reader = cmd.ExecuteReader())
                {
                    if (!reader.Read())
                    {
                        return null;
                    }

                    return new MfaState
                    {
                        UserId = Convert.ToInt32(reader["UserId"]),
                        IsEnabled = Convert.ToBoolean(reader["IsEnabled"]),
                        SecretEncrypted = reader["SecretEncrypted"] != DBNull.Value ? reader["SecretEncrypted"].ToString() : null,
                        LastAcceptedTimeStep = Convert.ToInt64(reader["LastAcceptedTimeStep"]),
                        EnabledAtUtc = reader["EnabledAtUtc"] != DBNull.Value ? Convert.ToDateTime(reader["EnabledAtUtc"]) : (DateTime?)null,
                        UpdatedAtUtc = reader["UpdatedAtUtc"] != DBNull.Value ? Convert.ToDateTime(reader["UpdatedAtUtc"]) : (DateTime?)null,
                        FailedAttemptCount = Convert.ToInt32(reader["FailedAttemptCount"]),
                        LockedUntilUtc = reader["LockedUntilUtc"] != DBNull.Value ? Convert.ToDateTime(reader["LockedUntilUtc"]) : (DateTime?)null,
                        PendingChallengeId = reader["PendingChallengeId"] != DBNull.Value ? (Guid)reader["PendingChallengeId"] : (Guid?)null,
                        PendingSecretEncrypted = reader["PendingSecretEncrypted"] != DBNull.Value ? reader["PendingSecretEncrypted"].ToString() : null
                    };
                }
            }
        }

        public void UpdateMfaTimeStep(int userId, long timeStep)
        {
            using (var conn = DbHelper.GetConnection())
            using (var cmd = new SqlCommand("dbo.usp_UpdateMfaTimeStep", conn))
            {
                cmd.CommandType = CommandType.StoredProcedure;
                cmd.Parameters.Add(new SqlParameter("@UserId", SqlDbType.Int) { Value = userId });
                cmd.Parameters.Add(new SqlParameter("@TimeStep", SqlDbType.BigInt) { Value = timeStep });

                conn.Open();
                cmd.ExecuteNonQuery();
            }
        }

        public void RecordMfaFailure(int userId, int maxAttempts = 5, int lockoutMinutes = 10)
        {
            using (var conn = DbHelper.GetConnection())
            using (var cmd = new SqlCommand("dbo.usp_RecordMfaFailure", conn))
            {
                cmd.CommandType = CommandType.StoredProcedure;
                cmd.Parameters.Add(new SqlParameter("@UserId", SqlDbType.Int) { Value = userId });
                cmd.Parameters.Add(new SqlParameter("@MaxAttempts", SqlDbType.Int) { Value = maxAttempts });
                cmd.Parameters.Add(new SqlParameter("@LockoutMinutes", SqlDbType.Int) { Value = lockoutMinutes });

                conn.Open();
                cmd.ExecuteNonQuery();
            }
        }

        public void SaveRecoveryCodes(int userId, IEnumerable<string> codeHashes)
        {
            string joined = codeHashes != null ? string.Join(",", codeHashes) : string.Empty;

            using (var conn = DbHelper.GetConnection())
            using (var cmd = new SqlCommand("dbo.usp_SaveRecoveryCodes", conn))
            {
                cmd.CommandType = CommandType.StoredProcedure;
                cmd.Parameters.Add(new SqlParameter("@UserId", SqlDbType.Int) { Value = userId });
                cmd.Parameters.Add(new SqlParameter("@CodeHashes", SqlDbType.NVarChar, -1) { Value = joined });

                conn.Open();
                cmd.ExecuteNonQuery();
            }
        }

        public bool ConsumeRecoveryCode(int userId, string codeHash)
        {
            using (var conn = DbHelper.GetConnection())
            using (var cmd = new SqlCommand("dbo.usp_ConsumeRecoveryCode", conn))
            {
                cmd.CommandType = CommandType.StoredProcedure;
                cmd.Parameters.Add(new SqlParameter("@UserId", SqlDbType.Int) { Value = userId });
                cmd.Parameters.Add(new SqlParameter("@CodeHash", SqlDbType.VarChar, 128) { Value = codeHash });

                var pIsConsumed = new SqlParameter("@IsConsumed", SqlDbType.Bit) { Direction = ParameterDirection.Output };
                cmd.Parameters.Add(pIsConsumed);

                conn.Open();
                cmd.ExecuteNonQuery();

                return pIsConsumed.Value != DBNull.Value && Convert.ToBoolean(pIsConsumed.Value);
            }
        }

        public AuthResult DisableMfa(int targetUserId, int actorUserId)
        {
            var result = new AuthResult();

            using (var conn = DbHelper.GetConnection())
            using (var cmd = new SqlCommand("dbo.usp_DisableMfa", conn))
            {
                cmd.CommandType = CommandType.StoredProcedure;
                cmd.Parameters.Add(new SqlParameter("@TargetUserId", SqlDbType.Int) { Value = targetUserId });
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
    }
}
