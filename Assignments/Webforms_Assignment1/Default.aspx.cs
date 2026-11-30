using System;
using System.Web;
using System.Web.UI;
using System.Web.UI.WebControls;
using Webforms_Assignment1.BLL;

namespace Webforms_Assignment1
{
    public partial class _Default : Page
    {
        protected void Page_Load(object sender, EventArgs e)
        {
            if (!IsPostBack)
            {
                bool isAuth = AuthSession.IsAuthenticated;
                phHeroAnon.Visible = !isAuth;
                phHeroAuth.Visible = isAuth;

                if (isAuth)
                {
                    string displayName = !string.IsNullOrWhiteSpace(AuthSession.CurrentFullName)
                        ? AuthSession.CurrentFullName
                        : AuthSession.CurrentUsername;
                    lblHeroUser.Text = HttpUtility.HtmlEncode(displayName);
                    lblAuthBadge.Text = HttpUtility.HtmlEncode(
                        string.Format("{0} ({1})", AuthSession.CurrentUsername, AuthSession.CurrentRole));
                }
                else
                {
                    lblAuthBadge.Text = "Guest Session (Sign In Required)";
                }

                if (string.Equals(Request.QueryString["error"], "unauthorized", StringComparison.OrdinalIgnoreCase))
                {
                    pnlNotice.Visible = true;
                    lblNotice.Text = "Access denied: your current role does not have permission for that module.";
                }
            }
        }

        protected void ModuleCard_Click(object sender, EventArgs e)
        {
            var button = sender as LinkButton;
            string targetUrl = button != null ? button.CommandArgument : "~/Dashboard.aspx";
            if (string.IsNullOrWhiteSpace(targetUrl))
            {
                targetUrl = "~/Dashboard.aspx";
            }

            if (!AuthSession.IsAuthenticated)
            {
                string resolvedTarget = ResolveUrl(targetUrl);
                Response.Redirect("~/Login.aspx?ReturnUrl=" + HttpUtility.UrlEncode(resolvedTarget), true);
                return;
            }

            if (string.Equals(AuthSession.CurrentRole, "Customer", StringComparison.OrdinalIgnoreCase) &&
                (targetUrl.StartsWith("~/TellerConsole.aspx", StringComparison.OrdinalIgnoreCase) ||
                 targetUrl.StartsWith("~/Accounts.aspx", StringComparison.OrdinalIgnoreCase)))
            {
                Response.Redirect("~/CustomerPortal.aspx", true);
                return;
            }

            Response.Redirect(targetUrl, true);
        }
    }
}
