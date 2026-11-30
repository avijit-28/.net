using System;
using System.Collections.Generic;
using System.Linq;
using System.Web.UI;
using System.Web.UI.WebControls;
using Webforms_Assignment1.BLL;
using Webforms_Assignment1.Models;

namespace Webforms_Assignment1
{
    public partial class AuditLogs : Page
    {
        private readonly AuditBLL _auditBLL = new AuditBLL();

        protected void Page_Load(object sender, EventArgs e)
        {
            AuthSession.RequireAuth();

            if (!AuthSession.HasPermission("AUDIT.READ"))
            {
                Response.Redirect("~/Error.aspx?code=403", true);
                return;
            }

            if (!IsPostBack)
            {
                BindAuditLogs();
            }
        }

        private void BindAuditLogs()
        {
            try
            {
                var filter = new AuditLogFilter
                {
                    TopN = 500
                };

                if (int.TryParse(txtActor.Text.Trim(), out int actorId) && actorId > 0)
                {
                    filter.ActorUserId = actorId;
                }

                List<AuditEventRecord> events = _auditBLL.GetAuditEvents(filter);

                // Apply date, actor username, action code prefix/substring, and outcome filters
                if (DateTime.TryParse(txtFromDate.Text, out DateTime fromDt))
                {
                    events = events.Where(ev => ev.OccurredAtUtc >= fromDt.Date).ToList();
                }

                if (DateTime.TryParse(txtToDate.Text, out DateTime toDt))
                {
                    DateTime endDt = toDt.Date.AddDays(1).AddSeconds(-1);
                    events = events.Where(ev => ev.OccurredAtUtc <= endDt).ToList();
                }

                string actorText = txtActor.Text.Trim();
                if (!string.IsNullOrEmpty(actorText) && !int.TryParse(actorText, out _))
                {
                    events = events.Where(ev =>
                        (!string.IsNullOrEmpty(ev.ActorUsername) && ev.ActorUsername.IndexOf(actorText, StringComparison.OrdinalIgnoreCase) >= 0) ||
                        (!string.IsNullOrEmpty(ev.ActorRoleSnapshot) && ev.ActorRoleSnapshot.IndexOf(actorText, StringComparison.OrdinalIgnoreCase) >= 0))
                        .ToList();
                }

                string actionFilter = txtActionCode.Text.Trim();
                if (!string.IsNullOrEmpty(actionFilter))
                {
                    events = events.Where(ev =>
                        !string.IsNullOrEmpty(ev.ActionCode) &&
                        ev.ActionCode.IndexOf(actionFilter, StringComparison.OrdinalIgnoreCase) >= 0)
                        .ToList();
                }

                string outcome = ddlOutcome.SelectedValue;
                if (!string.IsNullOrEmpty(outcome) && outcome != "All")
                {
                    events = events.Where(ev =>
                        string.Equals(ev.Outcome, outcome, StringComparison.OrdinalIgnoreCase))
                        .ToList();
                }

                lblResultCount.Text = events.Count.ToString();
                gvAuditLogs.DataSource = events;
                gvAuditLogs.DataBind();
            }
            catch (Exception)
            {
                pnlAlert.Visible = true;
                lblAlert.Text = "Unable to load audit events.";
            }
        }

        protected string GetOutcomeBadgeClass(object outcomeObj)
        {
            string o = (outcomeObj != null ? outcomeObj.ToString() : string.Empty).ToLowerInvariant();
            if (o == "success") return "badge bg-success-subtle text-success border border-success-subtle";
            if (o == "denied") return "badge bg-warning-subtle text-dark border border-warning-subtle";
            return "badge bg-danger-subtle text-danger border border-danger-subtle";
        }

        protected void btnFilter_Click(object sender, EventArgs e)
        {
            gvAuditLogs.PageIndex = 0;
            BindAuditLogs();
        }

        protected void btnReset_Click(object sender, EventArgs e)
        {
            txtFromDate.Text = string.Empty;
            txtToDate.Text = string.Empty;
            txtActor.Text = string.Empty;
            txtActionCode.Text = string.Empty;
            ddlOutcome.SelectedValue = "All";
            gvAuditLogs.PageIndex = 0;
            BindAuditLogs();
        }

        protected void gvAuditLogs_PageIndexChanging(object sender, GridViewPageEventArgs e)
        {
            gvAuditLogs.PageIndex = e.NewPageIndex;
            BindAuditLogs();
        }
    }
}
