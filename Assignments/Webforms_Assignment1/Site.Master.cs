using System;
using System.IO;
using System.Web;
using System.Web.UI;
using System.Web.UI.HtmlControls;
using Webforms_Assignment1.BLL;

namespace Webforms_Assignment1
{
    public partial class SiteMaster : MasterPage
    {
        protected void Page_Init(object sender, EventArgs e)
        {
            if (Page != null && Context != null && Context.Session != null)
            {
                Page.ViewStateUserKey = AuthSession.IsAuthenticated
                    ? AuthSession.CurrentUserId.Value.ToString()
                    : Context.Session.SessionID;
            }
        }

        protected void Page_Load(object sender, EventArgs e)
        {
            ConfigureNavigation();
            HighlightActiveLink();
        }

        private void ConfigureNavigation()
        {
            bool isAuthenticated = AuthSession.IsAuthenticated;

            phAuthNav.Visible = isAuthenticated;
            phAnonNav.Visible = !isAuthenticated;
            phTopAuth.Visible = isAuthenticated;
            phTopAnon.Visible = !isAuthenticated;

            if (!isAuthenticated)
            {
                return;
            }

            string displayName = !string.IsNullOrWhiteSpace(AuthSession.CurrentFullName)
                ? AuthSession.CurrentFullName
                : AuthSession.CurrentUsername;

            lblTopUser.Text = HttpUtility.HtmlEncode(displayName ?? "Authenticated User");
            lblTopRole.Text = HttpUtility.HtmlEncode(AuthSession.CurrentRole ?? "User");
            lblTopBranch.Text = HttpUtility.HtmlEncode(
                string.IsNullOrWhiteSpace(AuthSession.CurrentBranchCode) ? "DEL-01" : AuthSession.CurrentBranchCode);

            bool isCustomer = AuthSession.IsCustomer;

            phNavCustomerPortal.Visible = isCustomer;

            if (isCustomer)
            {
                phNavTeller.Visible = false;
                phNavAccounts.Visible = false;
                phNavApprovals.Visible = false;
                phNavAudit.Visible = false;
                phNavUsers.Visible = false;
                return;
            }

            if (!AuthSession.IsStaff)
            {
                return;
            }

            phNavTeller.Visible = AuthSession.HasPermission("TXN.READ_BRANCH");

            phNavAccounts.Visible = AuthSession.HasPermission("ACCOUNT.READ_BRANCH");

            phNavApprovals.Visible =
                AuthSession.HasPermission("TXN.APPROVE") ||
                AuthSession.HasPermission("TXN.REJECT");

            phNavAudit.Visible = AuthSession.HasPermission("AUDIT.READ");

            phNavUsers.Visible =
                AuthSession.HasPermission("USER.CREATE") ||
                AuthSession.HasPermission("ROLE.ASSIGN") ||
                AuthSession.HasPermission("USER.DISABLE");
        }

        private void HighlightActiveLink()
        {
            string pageName = Path.GetFileName(Request.AppRelativeCurrentExecutionFilePath ?? string.Empty).ToLowerInvariant();

            SetActive(navHome, pageName == "default.aspx" || string.IsNullOrEmpty(pageName));
            SetActive(navDashboard, pageName == "dashboard.aspx");
            SetActive(navCustomerPortal, pageName == "customerportal.aspx");
            SetActive(navTeller, pageName == "tellerconsole.aspx");
            SetActive(navAccounts, pageName == "accounts.aspx");
            SetActive(navApprovals, pageName == "approvals.aspx");
            SetActive(navAudit, pageName == "auditlogs.aspx");
            SetActive(navUsers, pageName == "usersroles.aspx");
            SetActive(navSecurity, pageName == "security.aspx" || pageName == "mfasetup.aspx");
            SetActive(navLogin, pageName == "login.aspx" || pageName == "mfaverify.aspx");
            SetActive(navRegister, pageName == "register.aspx");
        }

        private static void SetActive(HtmlAnchor anchor, bool isActive)
        {
            if (anchor == null)
            {
                return;
            }

            anchor.Attributes["class"] = isActive ? "vp-nav-link active" : "vp-nav-link";
        }

        protected void btnLogout_Click(object sender, EventArgs e)
        {
            var authBll = new AuthBLL();
            authBll.Logout();
            Response.Redirect("~/Default.aspx", true);
        }
    }
}
