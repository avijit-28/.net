using System;
using System.Collections.Generic;
using System.Linq;
using System.Web.UI;
using System.Web.UI.WebControls;
using Webforms_Assignment1.BLL;
using Webforms_Assignment1.Models;

namespace Webforms_Assignment1
{
    public partial class Accounts : Page
    {
        private readonly LedgerBLL _ledgerBLL = new LedgerBLL();

        protected void Page_Load(object sender, EventArgs e)
        {
            AuthSession.RequireAuth();

            if (string.Equals(AuthSession.CurrentRole, "Customer", StringComparison.OrdinalIgnoreCase))
            {
                Response.Redirect("~/CustomerPortal.aspx", true);
                return;
            }

            if (!AuthSession.HasPermission("ACCOUNT.READ_BRANCH")
                && !AuthSession.HasPermission("TXN.READ_ALL")
                && !AuthSession.HasPermission("REPORT.BRANCH.READ"))
            {
                Response.Redirect("~/Error.aspx?code=403", true);
                return;
            }

            pnlCreateAccount.Visible = AuthSession.HasPermission("ACCOUNT.CREATE");

            if (!IsPostBack)
            {
                lblBranchScope.Text = AuthSession.HasPermission("TXN.READ_ALL")
                    ? "ALL BRANCHES"
                    : (AuthSession.CurrentBranchCode ?? "OWN");
                LoadData();
            }
        }

        private void LoadData()
        {
            try
            {
                List<BranchAccountInfo> accounts = _ledgerBLL.GetAccountsByBranch();

                string search = txtSearchAccount.Text.Trim();
                if (!string.IsNullOrEmpty(search))
                {
                    accounts = accounts.Where(a =>
                        (!string.IsNullOrEmpty(a.AccountNumber) && a.AccountNumber.IndexOf(search, StringComparison.OrdinalIgnoreCase) >= 0) ||
                        (!string.IsNullOrEmpty(a.CustomerName) && a.CustomerName.IndexOf(search, StringComparison.OrdinalIgnoreCase) >= 0) ||
                        (!string.IsNullOrEmpty(a.PANNumber) && a.PANNumber.IndexOf(search, StringComparison.OrdinalIgnoreCase) >= 0))
                        .ToList();
                }

                gvAccounts.DataSource = accounts;
                gvAccounts.DataBind();

                if (AuthSession.HasPermission("REPORT.BRANCH.READ"))
                {
                    ReconciliationRow rec = _ledgerBLL.GetReconciliationReport();
                    lblRecDebits.Text = rec.TotalDebits.ToString("N2");
                    lblRecCredits.Text = rec.TotalCredits.ToString("N2");
                    lblRecImbalance.Text = rec.NetImbalance.ToString("N2");
                    lblRecPosted.Text = rec.PostedTransactionCount.ToString();
                    lblRecActiveAccs.Text = rec.ActiveAccountCount.ToString();
                    lblTotalAccountBalances.Text = accounts.Sum(a => a.Balance).ToString("N2");

                    lblBalanceBadge.Text = rec.IsBalanced ? "BALANCED (DEBITS = CREDITS)" : "IMBALANCE DETECTED";
                    lblBalanceBadge.CssClass = rec.IsBalanced ? "badge bg-success" : "badge bg-danger";
                    pnlReconciliation.Visible = true;
                }
            }
            catch (Exception)
            {
                ShowAlert("Unable to load account directory or reconciliation data.", false);
            }
        }

        protected bool CanFreeze(object statusObj)
        {
            string status = statusObj != null ? statusObj.ToString() : string.Empty;
            return string.Equals(status, "Active", StringComparison.OrdinalIgnoreCase)
                && AuthSession.HasPermission("ACCOUNT.FREEZE");
        }

        protected bool CanUnfreeze(object statusObj)
        {
            string status = statusObj != null ? statusObj.ToString() : string.Empty;
            return string.Equals(status, "Frozen", StringComparison.OrdinalIgnoreCase)
                && AuthSession.HasPermission("ACCOUNT.UNFREEZE");
        }

        protected void btnSearch_Click(object sender, EventArgs e)
        {
            gvAccounts.PageIndex = 0;
            LoadData();
        }

        protected void btnClearSearch_Click(object sender, EventArgs e)
        {
            txtSearchAccount.Text = string.Empty;
            gvAccounts.PageIndex = 0;
            LoadData();
        }

        protected void gvAccounts_PageIndexChanging(object sender, GridViewPageEventArgs e)
        {
            gvAccounts.PageIndex = e.NewPageIndex;
            LoadData();
        }

        protected void gvAccounts_RowCommand(object sender, GridViewCommandEventArgs e)
        {
            AuthSession.RequireAuth();
            if (e.CommandName != "PromptFreeze" && e.CommandName != "PromptUnfreeze")
            {
                return;
            }

            string newStatus = e.CommandName == "PromptFreeze" ? "Frozen" : "Active";
            string requiredPerm = newStatus == "Frozen" ? "ACCOUNT.FREEZE" : "ACCOUNT.UNFREEZE";
            if (!AuthSession.HasPermission(requiredPerm))
            {
                ShowAlert("Access denied: " + requiredPerm + " permission is required.", false);
                return;
            }

            string[] parts = (e.CommandArgument?.ToString() ?? string.Empty).Split('|');
            if (parts.Length >= 1 && int.TryParse(parts[0], out int accountId))
            {
                hfModalAccountId.Value = accountId.ToString();
                hfModalNewStatus.Value = newStatus;
                lblModalAccountNo.Text = parts.Length > 1 ? parts[1] : ("#" + accountId);
                lblModalNewStatus.Text = newStatus;
                txtStatusReason.Text = string.Empty;
                pnlStatusModal.Visible = true;
            }
        }

        protected void btnConfirmStatusChange_Click(object sender, EventArgs e)
        {
            AuthSession.RequireAuth();

            if (!int.TryParse(hfModalAccountId.Value, out int accountId) || accountId <= 0)
            {
                ShowAlert("Invalid account selected.", false);
                pnlStatusModal.Visible = false;
                return;
            }

            string newStatus = hfModalNewStatus.Value;
            string requiredPerm = newStatus == "Frozen" ? "ACCOUNT.FREEZE" : "ACCOUNT.UNFREEZE";
            if (!AuthSession.HasPermission(requiredPerm))
            {
                ShowAlert("Access denied: " + requiredPerm + " permission is required.", false);
                pnlStatusModal.Visible = false;
                return;
            }

            string reason = txtStatusReason.Text.Trim();
            if (string.IsNullOrWhiteSpace(reason))
            {
                ShowAlert("A mandatory reason is required to change account status.", false);
                return;
            }

            LedgerTransactionResult res = _ledgerBLL.FreezeOrUnfreezeAccount(accountId, newStatus, reason);
            pnlStatusModal.Visible = false;
            ShowAlert(res.StatusMessage, res.IsSuccess);
            LoadData();
        }

        protected void btnCancelModal_Click(object sender, EventArgs e)
        {
            pnlStatusModal.Visible = false;
        }

        protected void btnCreateAccount_Click(object sender, EventArgs e)
        {
            AuthSession.RequireAuth();
            if (!Page.IsValid)
            {
                return;
            }

            if (!AuthSession.HasPermission("ACCOUNT.CREATE"))
            {
                ShowAlert("Access denied: ACCOUNT.CREATE permission is required.", false);
                return;
            }

            if (!decimal.TryParse(txtNewInitialDeposit.Text.Trim(), System.Globalization.NumberStyles.Number,
                System.Globalization.CultureInfo.InvariantCulture, out decimal initialDeposit) || initialDeposit < 0m)
            {
                ShowAlert("Please enter a valid non-negative initial deposit.", false);
                return;
            }

            LedgerTransactionResult res = _ledgerBLL.CreateCustomerAccount(
                txtNewFullName.Text.Trim(),
                txtNewPAN.Text.Trim().ToUpperInvariant(),
                txtNewMobile.Text.Trim(),
                ddlNewAccountType.SelectedValue,
                initialDeposit);

            ShowAlert(res.StatusMessage, res.IsSuccess);
            if (res.IsSuccess)
            {
                txtNewFullName.Text = string.Empty;
                txtNewPAN.Text = string.Empty;
                txtNewMobile.Text = string.Empty;
                txtNewInitialDeposit.Text = "1000.00";
                LoadData();
            }
        }

        private void ShowAlert(string message, bool success)
        {
            pnlAlert.Visible = true;
            pnlAlert.CssClass = success ? "alert alert-success mb-3 small" : "alert alert-danger mb-3 small";
            lblAlert.Text = Server.HtmlEncode(message);
        }
    }
}
