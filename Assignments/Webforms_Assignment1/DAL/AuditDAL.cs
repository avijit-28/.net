using System;
using System.Collections.Generic;
using System.Data;
using System.Data.SqlClient;
using Webforms_Assignment1.Models;

namespace Webforms_Assignment1.DAL
{
    public class AuditDAL
    {
        public void LogAuditEvent(
            int? actorUserId,
            string actorRoleSnapshot,
            int? branchId,
            string actionCode,
            string entityType,
            string entityId,
            string correlationId,
            string outcome,
            string reasonCode,
            string sourceIp,
            string detailsJson)
        {
            using (SqlConnection conn = DbHelper.GetConnection())
            using (SqlCommand cmd = new SqlCommand("dbo.usp_LogAuditEvent", conn))
            {
                cmd.CommandType = CommandType.StoredProcedure;

                cmd.Parameters.Add("@ActorUserId", SqlDbType.Int).Value =
                    actorUserId.HasValue ? (object)actorUserId.Value : DBNull.Value;

                cmd.Parameters.Add("@ActorRoleSnapshot", SqlDbType.VarChar, 100).Value =
                    string.IsNullOrWhiteSpace(actorRoleSnapshot) ? (object)DBNull.Value : actorRoleSnapshot.Trim();

                cmd.Parameters.Add("@BranchId", SqlDbType.Int).Value =
                    branchId.HasValue ? (object)branchId.Value : DBNull.Value;

                cmd.Parameters.Add("@ActionCode", SqlDbType.VarChar, 60).Value = actionCode.Trim();
                cmd.Parameters.Add("@EntityType", SqlDbType.VarChar, 50).Value = entityType.Trim();

                cmd.Parameters.Add("@EntityId", SqlDbType.VarChar, 50).Value =
                    string.IsNullOrWhiteSpace(entityId) ? (object)DBNull.Value : entityId.Trim();

                cmd.Parameters.Add("@CorrelationId", SqlDbType.VarChar, 64).Value =
                    string.IsNullOrWhiteSpace(correlationId) ? (object)DBNull.Value : correlationId.Trim();

                cmd.Parameters.Add("@Outcome", SqlDbType.VarChar, 20).Value = outcome.Trim();

                cmd.Parameters.Add("@ReasonCode", SqlDbType.VarChar, 100).Value =
                    string.IsNullOrWhiteSpace(reasonCode) ? (object)DBNull.Value : reasonCode.Trim();

                cmd.Parameters.Add("@SourceIp", SqlDbType.VarChar, 45).Value =
                    string.IsNullOrWhiteSpace(sourceIp) ? (object)DBNull.Value : sourceIp.Trim();

                cmd.Parameters.Add("@DetailsJson", SqlDbType.NVarChar, -1).Value =
                    string.IsNullOrWhiteSpace(detailsJson) ? (object)DBNull.Value : detailsJson;

                conn.Open();
                cmd.ExecuteNonQuery();
            }
        }

        public List<AuditEventRecord> GetAuditEvents(AuditLogFilter filter)
        {
            var events = new List<AuditEventRecord>();
            int topN = (filter != null && filter.TopN > 0) ? Math.Min(filter.TopN, 1000) : 200;

            using (SqlConnection conn = DbHelper.GetConnection())
            using (SqlCommand cmd = new SqlCommand("dbo.usp_GetAuditEvents", conn))
            {
                cmd.CommandType = CommandType.StoredProcedure;

                cmd.Parameters.Add("@ActionCode", SqlDbType.VarChar, 60).Value =
                    string.IsNullOrWhiteSpace(filter?.ActionCode) || filter.ActionCode == "All"
                        ? (object)DBNull.Value
                        : filter.ActionCode.Trim();

                cmd.Parameters.Add("@ActorUserId", SqlDbType.Int).Value =
                    (filter != null && filter.ActorUserId.HasValue && filter.ActorUserId.Value > 0)
                        ? (object)filter.ActorUserId.Value
                        : DBNull.Value;

                cmd.Parameters.Add("@TopN", SqlDbType.Int).Value = topN;

                conn.Open();
                using (SqlDataReader reader = cmd.ExecuteReader())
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
                            DetailsJson = reader["DetailsJson"] != DBNull.Value ? reader["DetailsJson"].ToString() : null
                        });
                    }
                }
            }

            return events;
        }

        public DataTable GetAuditEventsTable(AuditLogFilter filter)
        {
            DataTable dt = new DataTable();
            int topN = (filter != null && filter.TopN > 0) ? Math.Min(filter.TopN, 1000) : 200;

            using (SqlConnection conn = DbHelper.GetConnection())
            using (SqlCommand cmd = new SqlCommand("dbo.usp_GetAuditEvents", conn))
            using (SqlDataAdapter da = new SqlDataAdapter(cmd))
            {
                cmd.CommandType = CommandType.StoredProcedure;

                cmd.Parameters.Add("@ActionCode", SqlDbType.VarChar, 60).Value =
                    string.IsNullOrWhiteSpace(filter?.ActionCode) || filter.ActionCode == "All"
                        ? (object)DBNull.Value
                        : filter.ActionCode.Trim();

                cmd.Parameters.Add("@ActorUserId", SqlDbType.Int).Value =
                    (filter != null && filter.ActorUserId.HasValue && filter.ActorUserId.Value > 0)
                        ? (object)filter.ActorUserId.Value
                        : DBNull.Value;

                cmd.Parameters.Add("@TopN", SqlDbType.Int).Value = topN;

                conn.Open();
                da.Fill(dt);
            }

            return dt;
        }
    }
}
