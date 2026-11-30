using System;
using System.Web;
using System.Web.UI;
using System.Web.UI.WebControls;
using Webforms_Assignment1.BLL;
using Webforms_Assignment1.Models;

namespace Webforms_Assignment1
{
    public partial class Register : Page
    {
        private readonly AuthBLL _authBll = new AuthBLL();

        protected void Page_Load(object sender, EventArgs e)
        {
            ApplyNoCacheHeaders();

            if (!IsPostBack)
            {
                if (AuthSession.IsAuthenticated)
                {
                    Response.Redirect("~/Dashboard.aspx", true);
                    return;
                }

                string returnUrl = Request.QueryString["ReturnUrl"];
                if (!string.IsNullOrWhiteSpace(returnUrl) && returnUrl.StartsWith("/", StringComparison.Ordinal))
                {
                    lnkLogin.NavigateUrl = "~/Login.aspx?ReturnUrl=" + HttpUtility.UrlEncode(returnUrl);
                }
            }
        }

        protected void cvPasswordStrength_ServerValidate(object source, ServerValidateEventArgs args)
        {
            string errorMessage;
            bool isValid = AuthBLL.ValidatePasswordStrength(args.Value, out errorMessage);
            args.IsValid = isValid;
            if (!isValid)
            {
                cvPasswordStrength.ErrorMessage = errorMessage;
            }
        }

        protected void btnRegister_Click(object sender, EventArgs e)
        {
            if (!Page.IsValid)
            {
                return;
            }

            pnlError.Visible = false;

            string username = txtUsername.Text.Trim();
            string email = txtEmail.Text.Trim();
            string fullName = txtFullName.Text.Trim();
            string password = txtPassword.Text;
            string branchCode = ddlBranch.SelectedValue;
            string requestedRole = ddlRequestedRole.SelectedValue;
            string panNumber = txtPAN.Text.Trim().ToUpperInvariant();
            string mobileNo = txtMobile.Text.Trim();

            AuthResult result = _authBll.RegisterUser(
                username,
                email,
                fullName,
                password,
                roleName: requestedRole,
                branchCode: branchCode,
                mustChangePassword: false,
                panNumber: panNumber,
                mobileNo: mobileNo);

            if (!result.Success)
            {
                pnlError.Visible = true;
                lblError.Text = HttpUtility.HtmlEncode(
                    string.IsNullOrWhiteSpace(result.Message) ? "Unable to complete registration." : result.Message);
                return;
            }

            if (!string.Equals(requestedRole, "Customer", StringComparison.OrdinalIgnoreCase))
            {
                pnlRegisterForm.Visible = false;
                pnlPendingApproval.Visible = true;
                lblPendingApproval.Text = HttpUtility.HtmlEncode(GetPendingApprovalGuidance(requestedRole, branchCode));
                return;
            }

            string loginUrl = "~/Login.aspx?registered=1";
            string returnUrl = Request.QueryString["ReturnUrl"];
            if (!string.IsNullOrWhiteSpace(returnUrl) && returnUrl.StartsWith("/", StringComparison.Ordinal))
            {
                loginUrl += "&ReturnUrl=" + HttpUtility.UrlEncode(returnUrl);
            }

            Response.Redirect(loginUrl, true);
        }

        private static string GetPendingApprovalGuidance(string roleName, string branchCode)
        {
            if (string.Equals(roleName, "Teller", StringComparison.OrdinalIgnoreCase))
            {
                return string.Format("Your Teller registration for branch {0} is pending approval by a Supervisor or BranchManager in {0}. You will be able to sign in once approved.", branchCode);
            }
            if (string.Equals(roleName, "Supervisor", StringComparison.OrdinalIgnoreCase))
            {
                return string.Format("Your Supervisor registration for branch {0} is pending approval by a BranchManager in {0}. You will be able to sign in once approved.", branchCode);
            }
            return string.Format("Your {0} registration is pending approval by a SecurityAdmin or SystemAdmin. You will be able to sign in once approved.", roleName);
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
