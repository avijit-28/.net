using System;
using System.Web;
using System.Web.UI;
using Webforms_Assignment1.BLL;
using Webforms_Assignment1.Models;

namespace Webforms_Assignment1
{
    public partial class Login : Page
    {
        private readonly AuthBLL _authBll = new AuthBLL();

        protected void Page_Load(object sender, EventArgs e)
        {
            ApplyNoCacheHeaders();

            if (!IsPostBack)
            {
                string returnUrl = GetSafeReturnUrl();
                if (!string.IsNullOrEmpty(returnUrl))
                {
                    lnkRegister.NavigateUrl = "~/Register.aspx?ReturnUrl=" + HttpUtility.UrlEncode(returnUrl);
                }

                if (AuthSession.IsAuthenticated)
                {
                    Response.Redirect(string.IsNullOrEmpty(returnUrl) ? "~/Dashboard.aspx" : returnUrl, true);
                    return;
                }

                if (string.Equals(Request.QueryString["registered"], "1", StringComparison.Ordinal))
                {
                    pnlSuccess.Visible = true;
                    lblSuccess.Text = "Account created successfully. Please sign in with your credentials.";
                }
            }
        }

        protected void btnLogin_Click(object sender, EventArgs e)
        {
            if (!Page.IsValid)
            {
                return;
            }

            pnlError.Visible = false;
            pnlSuccess.Visible = false;

            string usernameOrEmail = txtUsername.Text.Trim();
            string password = txtPassword.Text;

            LoginResult result = _authBll.LoginWithPassword(usernameOrEmail, password);

            if (!result.Success)
            {
                pnlError.Visible = true;
                if (result.IsLockedOut && result.LockedUntilUtc.HasValue)
                {
                    lblError.Text = HttpUtility.HtmlEncode(result.Message) +
                        " Locked until " + result.LockedUntilUtc.Value.ToString("HH:mm 'UTC'") + ".";
                }
                else
                {
                    lblError.Text = HttpUtility.HtmlEncode(
                        string.IsNullOrWhiteSpace(result.Message) ? "Invalid username or password." : result.Message);
                }
                return;
            }

            string returnUrl = GetSafeReturnUrl();

            if (result.RequiresMfa)
            {
                string mfaUrl = "~/MfaVerify.aspx";
                if (!string.IsNullOrEmpty(returnUrl))
                {
                    mfaUrl += "?ReturnUrl=" + HttpUtility.UrlEncode(returnUrl);
                }
                Response.Redirect(mfaUrl, true);
                return;
            }

            Response.Redirect(string.IsNullOrEmpty(returnUrl) ? "~/Dashboard.aspx" : returnUrl, true);
        }

        private string GetSafeReturnUrl()
        {
            string returnUrl = Request.QueryString["ReturnUrl"];
            if (IsSafeLocalUrl(returnUrl))
            {
                return returnUrl;
            }
            return null;
        }

        private static bool IsSafeLocalUrl(string url)
        {
            if (string.IsNullOrWhiteSpace(url))
            {
                return false;
            }

            if (url.StartsWith("/", StringComparison.Ordinal) &&
                !url.StartsWith("//", StringComparison.Ordinal) &&
                !url.StartsWith("/\\", StringComparison.Ordinal))
            {
                return true;
            }

            return url.StartsWith("~/", StringComparison.Ordinal);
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
