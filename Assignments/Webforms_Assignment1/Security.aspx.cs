using System;
using System.Collections.Generic;
using System.Web;
using System.Web.UI;
using Webforms_Assignment1.BLL;
using Webforms_Assignment1.Models;

namespace Webforms_Assignment1
{
    public partial class Security : Page
    {
        private readonly MfaService _mfaService = new MfaService();
        private readonly AuthBLL _authBll = new AuthBLL();

        protected void Page_Load(object sender, EventArgs e)
        {
            ApplyNoCacheHeaders();
            AuthSession.RequireAuth();

            if (!IsPostBack)
            {
                LoadSecurityState();
                LoadSecurityEvents();
            }
        }

        private void LoadSecurityState()
        {
            int userId = AuthSession.CurrentUserId.Value;
            MfaState state = _mfaService.GetMfaState(userId);

            if (state != null && state.IsEnabled)
            {
                lblMfaBadge.Text = "Enabled";
                lblMfaBadge.CssClass = "badge bg-success";
                string enabledDate = state.EnabledAtUtc.HasValue
                    ? state.EnabledAtUtc.Value.ToString("yyyy-MM-dd HH:mm 'UTC'")
                    : "Active";
                lblMfaDetails.Text = HttpUtility.HtmlEncode(
                    string.Format("Enabled since {0} | Remaining recovery codes: {1}",
                        enabledDate,
                        state.RemainingRecoveryCodes));
                lnkEnrollMfa.Visible = false;
                btnRegenerateCodes.Visible = true;
                btnDisableMfa.Visible = true;
            }
            else
            {
                lblMfaBadge.Text = "Not Enrolled";
                lblMfaBadge.CssClass = "badge bg-warning text-dark";
                lblMfaDetails.Text = "Two-factor authentication is not yet enabled on your account. Enroll now for stronger protection.";
                lnkEnrollMfa.Visible = true;
                btnRegenerateCodes.Visible = false;
                btnDisableMfa.Visible = false;
            }
        }

        private void LoadSecurityEvents()
        {
            int userId = AuthSession.CurrentUserId.Value;
            List<AuditEventRecord> events = _authBll.GetRecentSecurityEvents(userId, 20);
            gvSecurityEvents.DataSource = events;
            gvSecurityEvents.DataBind();
        }

        protected void btnRegenerateCodes_Click(object sender, EventArgs e)
        {
            int userId = AuthSession.CurrentUserId.Value;
            MfaState state = _mfaService.GetMfaState(userId);
            if (state == null || !state.IsEnabled)
            {
                pnlStatusMsg.Visible = true;
                lblStatusMsg.Text = "Please enable MFA before generating recovery codes.";
                return;
            }

            List<string> newCodes = _mfaService.GenerateRecoveryCodes(userId, 8);
            pnlNewRecoveryCodes.Visible = true;
            rptNewRecoveryCodes.DataSource = newCodes;
            rptNewRecoveryCodes.DataBind();

            _authBll.LogAudit(
                userId,
                AuthSession.CurrentRole,
                AuthSession.CurrentBranchId,
                "MFA.RECOVERY_REGENERATED",
                "UserMfa",
                userId.ToString(),
                "Success",
                null,
                AuthSession.GetClientIp(),
                null);

            LoadSecurityState();
            LoadSecurityEvents();
        }

        protected void btnDisableMfa_Click(object sender, EventArgs e)
        {
            int userId = AuthSession.CurrentUserId.Value;
            AuthResult result = _mfaService.DisableMfa(userId, userId);

            pnlNewRecoveryCodes.Visible = false;
            pnlStatusMsg.Visible = true;

            if (result.Success)
            {
                lblStatusMsg.Text = "Two-factor authentication has been disabled for your account.";
                _authBll.LogAudit(
                    userId,
                    AuthSession.CurrentRole,
                    AuthSession.CurrentBranchId,
                    "MFA.DISABLED",
                    "UserMfa",
                    userId.ToString(),
                    "Success",
                    null,
                    AuthSession.GetClientIp(),
                    null);
            }
            else
            {
                lblStatusMsg.Text = HttpUtility.HtmlEncode(
                    string.IsNullOrWhiteSpace(result.Message) ? "Unable to disable MFA." : result.Message);
            }

            LoadSecurityState();
            LoadSecurityEvents();
        }

        private void ApplyNoCacheHeaders()
        {
            Response.Cache.SetCacheability(HttpCacheability.NoCache);
            Response.Cache.SetNoStore();
            Response.Cache.SetExpires(DateTime.UtcNow.AddDays(-1));
            Response.Expires = -1;
            Response.AddHeader("Pragma", "no-cache");
        }
    }
}
