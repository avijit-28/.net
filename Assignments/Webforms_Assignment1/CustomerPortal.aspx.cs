using System;
using System.Collections.Generic;
using System.Data;
using System.Globalization;
using System.Linq;
using System.Web.UI;
using System.Web.UI.WebControls;
using Webforms_Assignment1.BLL;
using Webforms_Assignment1.Models;

namespace Webforms_Assignment1
{
    public partial class CustomerPortal : Page
    {
        private readonly LedgerBLL _ledgerBLL = new LedgerBLL();
        private readonly AccountBLL _accountBLL = new AccountBLL();

        protected void Page_Load(object sender, EventArgs e)
        {
            AuthSession.RequireAuth();

            if (!AuthSession.IsCustomer)
            {
                Response.Redirect("~/TellerConsole.aspx", true);
                return;
            }

            if (!AuthSession.HasPermission("ACCOUNT.READ") && !AuthSession.HasPermission("TXN.TRANSFER.INITIATE"))
            {
                Response.Redirect("~/Error.aspx?code=403", true);
                return;
            }

            if (!IsPostBack)
            {
                lblCustomerName.Text = string.IsNullOrWhiteSpace(AuthSession.CurrentFullName)
                    ? AuthSession.CurrentUsername
                    : AuthSession.CurrentFullName;
                txtReqFullName.Text = lblCustomerName.Text;
                hfIdempotencyKey.Value = Guid.NewGuid().ToString("D");
                LoadOwnAccounts();
                LoadBeneficiaries();
                BindOwnTransactions();
                BindMyAccountRequests();
            }
        }

        private void LoadOwnAccounts()
        {
            List<BranchAccountInfo> myAccounts = _ledgerBLL.GetCustomerOwnAccounts();
            lblTotalBalance.Text = myAccounts.Sum(a => a.Balance).ToString("N2");

            gvMyAccounts.DataSource = myAccounts;
            gvMyAccounts.DataBind();

            ddlSourceAccount.DataSource = myAccounts.Where(a => string.Equals(a.AccountStatus, "Active", StringComparison.OrdinalIgnoreCase)).ToList();
            ddlSourceAccount.DataTextField = "DisplayText";
            ddlSourceAccount.DataValueField = "AccountId";
            ddlSourceAccount.DataBind();
            ddlSourceAccount.Items.Insert(0, new ListItem("-- Select Your Account --", ""));
        }

        private void LoadBeneficiaries()
        {
            List<Account> allAccounts = _accountBLL.GetAccountsForTeller();
            var beneficiaries = allAccounts
                .Where(a => string.Equals(a.AccountStatus, "Active", StringComparison.OrdinalIgnoreCase))
                .Select(a => new
                {
                    a.AccountId,
                    Label = a.AccountNumber + " - " + a.CustomerName
                })
                .ToList();

            ddlTargetAccount.DataSource = beneficiaries;
            ddlTargetAccount.DataTextField = "Label";
            ddlTargetAccount.DataValueField = "AccountId";
            ddlTargetAccount.DataBind();
            ddlTargetAccount.Items.Insert(0, new ListItem("-- Select Beneficiary Account --", ""));
        }

        private void BindOwnTransactions()
        {
            DataTable dt = _ledgerBLL.GetCustomerOwnTransactions();
            gvMyTransactions.DataSource = dt;
            gvMyTransactions.DataBind();
        }

        protected void btnTransfer_Click(object sender, EventArgs e)
        {
            AuthSession.RequireAuth();
            if (!Page.IsValid)
            {
                return;
            }

            if (!AuthSession.HasPermission("TXN.TRANSFER.INITIATE"))
            {
                ShowAlert("Access denied: TXN.TRANSFER.INITIATE permission is required.", false);
                return;
            }

            if (!int.TryParse(ddlSourceAccount.SelectedValue, out int sourceId) || sourceId <= 0)
            {
                ShowAlert("Please select a valid source account.", false);
                return;
            }

            if (!int.TryParse(ddlTargetAccount.SelectedValue, out int targetId) || targetId <= 0)
            {
                ShowAlert("Please select a valid beneficiary account.", false);
                return;
            }

            if (sourceId == targetId)
            {
                ShowAlert("Source and beneficiary accounts cannot be the same.", false);
                return;
            }

            if (!decimal.TryParse(txtAmount.Text.Trim(), NumberStyles.Number, CultureInfo.InvariantCulture, out decimal amount) || amount <= 0m)
            {
                ShowAlert("Please enter a valid positive amount.", false);
                return;
            }

            string idempKey = string.IsNullOrWhiteSpace(hfIdempotencyKey.Value)
                ? Guid.NewGuid().ToString("D")
                : hfIdempotencyKey.Value.Trim();

            var request = new LedgerTransactionRequest
            {
                SourceAccountId = sourceId,
                TargetAccountId = targetId,
                TxnType = "Transfer",
                Amount = amount,
                Currency = "INR",
                Remarks = txtRemarks.Text.Trim(),
                IdempotencyKey = idempKey
            };

            LedgerTransactionResult res = _ledgerBLL.PostTransaction(request);
            ShowAlert(res.IsSuccess ? $"Transfer {res.ReferenceNo} submitted: {res.StatusMessage}" : (res.StatusMessage ?? "Transfer failed."), res.IsSuccess);

            if (res.IsSuccess)
            {
                txtAmount.Text = string.Empty;
                txtRemarks.Text = string.Empty;
                hfIdempotencyKey.Value = Guid.NewGuid().ToString("D");
                LoadOwnAccounts();
                BindOwnTransactions();
            }
        }

        protected void btnRefreshTxns_Click(object sender, EventArgs e)
        {
            LoadOwnAccounts();
            BindOwnTransactions();
        }

        protected void gvMyTransactions_PageIndexChanging(object sender, GridViewPageEventArgs e)
        {
            gvMyTransactions.PageIndex = e.NewPageIndex;
            BindOwnTransactions();
        }

        private void ShowAlert(string message, bool success)
        {
            pnlTransferAlert.Visible = true;
            pnlTransferAlert.CssClass = success ? "alert alert-success mb-3 small" : "alert alert-danger mb-3 small";
            lblTransferAlert.Text = Server.HtmlEncode(message);
        }

        private void BindMyAccountRequests()
        {
            gvMyAccountRequests.DataSource = _ledgerBLL.GetMyAccountOpeningRequests();
            gvMyAccountRequests.DataBind();
        }

        protected void btnSubmitAccountReq_Click(object sender, EventArgs e)
        {
            AuthSession.RequireAuth();
            Page.Validate("CustOpenAcc");
            if (!Page.IsValid)
            {
                return;
            }

            if (!DateTime.TryParseExact(txtReqDob.Text.Trim(), "yyyy-MM-dd", CultureInfo.InvariantCulture, DateTimeStyles.None, out DateTime dob))
            {
                ShowAccReqAlert("Please enter a valid Date of Birth.", false);
                return;
            }

            if (!decimal.TryParse(txtReqInitialDeposit.Text.Trim(), NumberStyles.Number, CultureInfo.InvariantCulture, out decimal initDep))
            {
                ShowAccReqAlert("Please enter a valid initial deposit amount.", false);
                return;
            }

            var req = new AccountOpeningRequestInput
            {
                FullName = txtReqFullName.Text.Trim(),
                DateOfBirth = dob,
                Gender = ddlReqGender.SelectedValue,
                Bio = txtReqBio.Text.Trim(),
                AadhaarNumber = txtReqAadhaar.Text.Trim(),
                PANNumber = txtReqPAN.Text.Trim().ToUpperInvariant(),
                MobileNo = txtReqMobile.Text.Trim(),
                Email = txtReqEmail.Text.Trim(),
                ResidentialAddress = txtReqAddress.Text.Trim(),
                AccountType = ddlReqAccountType.SelectedValue,
                BranchCode = ddlReqBranch.SelectedValue,
                InitialDeposit = initDep
            };

            LedgerTransactionResult res = _ledgerBLL.SubmitAccountOpeningRequest(req);
            ShowAccReqAlert(res.StatusMessage ?? "Failed to submit application.", res.IsSuccess);

            if (res.IsSuccess)
            {
                txtReqBio.Text = string.Empty;
                txtReqAadhaar.Text = string.Empty;
                txtReqPAN.Text = string.Empty;
                txtReqMobile.Text = string.Empty;
                txtReqAddress.Text = string.Empty;
                BindMyAccountRequests();
            }
        }

        private void ShowAccReqAlert(string message, bool success)
        {
            pnlAccReqAlert.Visible = true;
            pnlAccReqAlert.CssClass = success ? "alert alert-success mb-3 small" : "alert alert-danger mb-3 small";
            lblAccReqAlert.Text = Server.HtmlEncode(message);
        }
    }
}
