using System;
using System.Web;
using System.Web.UI;
using Webforms_Assignment1.BLL;

namespace Webforms_Assignment1
{
    public partial class Error : Page
    {
        protected void Page_Load(object sender, EventArgs e)
        {
            Response.Cache.SetCacheability(HttpCacheability.NoCache);
            Response.Cache.SetNoStore();

            if (!IsPostBack)
            {
                string code = (Request.QueryString["code"] ?? string.Empty).Trim().ToLowerInvariant();
                string cid = (Request.QueryString["cid"] ?? string.Empty).Trim();

                if (code == "403" || code == "unauthorized")
                {
                    lblErrorTitle.Text = "Access Denied";
                    lblErrorMessage.Text = "You do not have the required banking role or permission to access this resource. This attempt has been recorded.";
                }
                else if (code == "404")
                {
                    lblErrorTitle.Text = "Page Not Found";
                    lblErrorMessage.Text = "The requested VaultPulse page or resource could not be found.";
                }
                else
                {
                    lblErrorTitle.Text = "Unable to Complete Request";
                    lblErrorMessage.Text = "An unexpected error occurred while processing your request. No sensitive details are displayed for your security. Please contact support with the reference ID below if the issue persists.";
                }

                if (!string.IsNullOrEmpty(cid))
                {
                    // Only allow safe alphanumeric/hyphen correlation IDs to be displayed
                    lblCorrelationId.Text = cid.Length > 64 ? cid.Substring(0, 64) : cid;
                    pnlCorrelation.Visible = true;
                }

                lnkDashboard.Visible = AuthSession.IsAuthenticated;
            }
        }
    }
}
