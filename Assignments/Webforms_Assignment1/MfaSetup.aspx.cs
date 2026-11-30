using System;
using System.Web;
using System.Web.UI;
using Webforms_Assignment1.BLL;
using Webforms_Assignment1.Models;

namespace Webforms_Assignment1
{
    public partial class MfaSetup : Page
    {
        private readonly MfaService _mfaService = new MfaService();

        protected void Page_Load(object sender, EventArgs e)
        {
            ApplyNoCacheHeaders();
            AuthSession.RequireAuth();

            if (!IsPostBack)
            {
                InitializeEnrollment();
            }
        }

        private void InitializeEnrollment()
        {
            int userId = AuthSession.CurrentUserId.Value;
            MfaState state = _mfaService.GetMfaState(userId);

            if (state != null && state.IsEnabled)
            {
                pnlAlreadyEnabled.Visible = true;
                pnlEnrollment.Visible = false;
                pnlRecoveryCodes.Visible = false;
                return;
            }

            EnrollmentChallengeResult challenge = _mfaService.BeginEnrollment(
                userId,
                AuthSession.CurrentUsername,
                "VaultPulse");

            if (!challenge.Success)
            {
                pnlError.Visible = true;
                lblError.Text = HttpUtility.HtmlEncode(challenge.Message);
                return;
            }

            ViewState["MfaChallengeId"] = challenge.ChallengeId.ToString();
            imgQrCode.ImageUrl = "data:image/png;base64," + challenge.QrCodeBase64;
            lblManualKey.Text = HttpUtility.HtmlEncode(challenge.ManualEntryKey);
            lblExpiresAt.Text = challenge.ExpiresAtUtc.ToString("HH:mm 'UTC'");

            pnlEnrollment.Visible = true;
            pnlAlreadyEnabled.Visible = false;
            pnlRecoveryCodes.Visible = false;
        }

        protected void btnVerifyEnable_Click(object sender, EventArgs e)
        {
            if (!Page.IsValid)
            {
                return;
            }

            pnlError.Visible = false;

            string challengeRaw = ViewState["MfaChallengeId"] as string;
            Guid challengeId;
            if (string.IsNullOrWhiteSpace(challengeRaw) || !Guid.TryParse(challengeRaw, out challengeId))
            {
                pnlError.Visible = true;
                lblError.Text = "Enrollment session expired. Please refresh and scan the new QR code.";
                InitializeEnrollment();
                return;
            }

            int userId = AuthSession.CurrentUserId.Value;
            MfaVerifyResult result = _mfaService.ConfirmEnrollment(userId, challengeId, txtVerifyCode.Text.Trim());

            if (!result.Success)
            {
                pnlError.Visible = true;
                lblError.Text = HttpUtility.HtmlEncode(result.Message);
                return;
            }

            pnlEnrollment.Visible = false;
            pnlAlreadyEnabled.Visible = false;
            pnlRecoveryCodes.Visible = true;

            rptRecoveryCodes.DataSource = result.RecoveryCodes;
            rptRecoveryCodes.DataBind();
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
