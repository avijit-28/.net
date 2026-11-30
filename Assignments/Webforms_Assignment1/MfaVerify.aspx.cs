using System;
using System.Web;
using System.Web.UI;
using Webforms_Assignment1.BLL;
using Webforms_Assignment1.Models;

namespace Webforms_Assignment1
{
    public partial class MfaVerify : Page
    {
        private readonly MfaService _mfaService = new MfaService();
        private readonly AuthBLL _authBll = new AuthBLL();

        protected void Page_Load(object sender, EventArgs e)
        {
            ApplyNoCacheHeaders();

            if (AuthSession.IsAuthenticated)
            {
                Response.Redirect(GetTargetRedirectUrl(), true);
                return;
            }

            if (!AuthSession.PendingMfaUserId.HasValue || string.IsNullOrWhiteSpace(AuthSession.PendingMfaUsername))
            {
                Response.Redirect("~/Login.aspx", true);
                return;
            }

            if (!IsPostBack)
            {
                lblPendingUser.Text = HttpUtility.HtmlEncode(AuthSession.PendingMfaUsername);
            }
        }

        protected void btnVerifyTotp_Click(object sender, EventArgs e)
        {
            if (!Page.IsValid)
            {
                return;
            }

            pnlError.Visible = false;
            int userId = AuthSession.PendingMfaUserId.Value;

            MfaVerifyResult mfaResult = _mfaService.VerifyLoginCode(userId, txtTotpCode.Text.Trim());
            if (!mfaResult.Success)
            {
                ShowMfaError(mfaResult);
                return;
            }

            CompleteSignIn();
        }

        protected void btnVerifyRecovery_Click(object sender, EventArgs e)
        {
            if (!Page.IsValid)
            {
                return;
            }

            pnlError.Visible = false;
            int userId = AuthSession.PendingMfaUserId.Value;

            MfaVerifyResult mfaResult = _mfaService.ConsumeRecoveryCode(userId, txtRecoveryCode.Text.Trim());
            if (!mfaResult.Success)
            {
                ShowMfaError(mfaResult);
                return;
            }

            CompleteSignIn();
        }

        protected void lnkUseRecovery_Click(object sender, EventArgs e)
        {
            pnlError.Visible = false;
            pnlTotp.Visible = false;
            pnlRecovery.Visible = true;
        }

        protected void lnkUseTotp_Click(object sender, EventArgs e)
        {
            pnlError.Visible = false;
            pnlRecovery.Visible = false;
            pnlTotp.Visible = true;
        }

        protected void lnkCancelMfa_Click(object sender, EventArgs e)
        {
            AuthSession.ClearSession();
            Response.Redirect("~/Login.aspx", true);
        }

        private void CompleteSignIn()
        {
            LoginResult loginResult = _authBll.CompleteMfaLogin();
            if (!loginResult.Success)
            {
                pnlError.Visible = true;
                lblError.Text = HttpUtility.HtmlEncode(loginResult.Message);
                return;
            }

            Response.Redirect(GetTargetRedirectUrl(), true);
        }

        private void ShowMfaError(MfaVerifyResult mfaResult)
        {
            pnlError.Visible = true;
            if (mfaResult.IsLockedOut && mfaResult.LockedUntilUtc.HasValue)
            {
                lblError.Text = HttpUtility.HtmlEncode(mfaResult.Message) +
                    " Locked until " + mfaResult.LockedUntilUtc.Value.ToString("HH:mm 'UTC'") + ".";
            }
            else
            {
                lblError.Text = HttpUtility.HtmlEncode(mfaResult.Message);
            }
        }

        private string GetTargetRedirectUrl()
        {
            string returnUrl = Request.QueryString["ReturnUrl"];
            if (!string.IsNullOrWhiteSpace(returnUrl) &&
                returnUrl.StartsWith("/", StringComparison.Ordinal) &&
                !returnUrl.StartsWith("//", StringComparison.Ordinal) &&
                !returnUrl.StartsWith("/\\", StringComparison.Ordinal))
            {
                return returnUrl;
            }

            return "~/Dashboard.aspx";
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
