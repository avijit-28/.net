using System;
using System.Collections.Generic;
using System.Data;
using Webforms_Assignment1.DAL;
using Webforms_Assignment1.Models;

namespace Webforms_Assignment1.BLL
{
    public class AuditBLL
    {
        private readonly AuditDAL _auditDAL;

        public AuditBLL()
        {
            _auditDAL = new AuditDAL();
        }

        public void LogEvent(
            string actionCode,
            string entityType,
            string entityId,
            string outcome,
            string reasonCode = null,
            string detailsJson = null,
            string correlationId = null)
        {
            if (string.IsNullOrWhiteSpace(actionCode) || string.IsNullOrWhiteSpace(entityType) || string.IsNullOrWhiteSpace(outcome))
            {
                return;
            }

            _auditDAL.LogAuditEvent(
                AuthSession.CurrentUserId,
                AuthSession.CurrentRole,
                AuthSession.CurrentBranchId,
                actionCode,
                entityType,
                entityId,
                correlationId ?? Guid.NewGuid().ToString("N"),
                outcome,
                reasonCode,
                AuthSession.GetClientIp(),
                detailsJson);
        }

        public List<AuditEventRecord> GetAuditEvents(AuditLogFilter filter)
        {
            if (!AuthSession.IsAuthenticated || !AuthSession.HasPermission("AUDIT.READ"))
            {
                throw new UnauthorizedAccessException("Access denied: AUDIT.READ permission is required.");
            }

            return _auditDAL.GetAuditEvents(filter ?? new AuditLogFilter());
        }

        public DataTable GetAuditEventsTable(AuditLogFilter filter)
        {
            if (!AuthSession.IsAuthenticated || !AuthSession.HasPermission("AUDIT.READ"))
            {
                throw new UnauthorizedAccessException("Access denied: AUDIT.READ permission is required.");
            }

            return _auditDAL.GetAuditEventsTable(filter ?? new AuditLogFilter());
        }
    }
}
