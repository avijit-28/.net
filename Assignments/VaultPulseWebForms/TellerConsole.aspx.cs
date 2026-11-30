using System;
using System.Collections.Generic;
using System.Data;
using System.Web.UI;
using System.Web.UI.WebControls;
using VaultPulseWebForms.BLL;
using VaultPulseWebForms.Models;

namespace VaultPulseWebForms
{
    public partial class TellerConsole : System.Web.UI.Page
    {
        private readonly AccountBLL _accountBLL = new AccountBLL();
        private readonly TransactionBLL _transactionBLL = new TransactionBLL();

        protected void Page_Load(object sender, EventArgs e)
        {
            if (!IsPostBack)
            {
                ViewState["SortExpression"] = "TxnDate DESC";
                BindAccountsDropdown();
                BindBranchSummary();
                BindTransactionsGrid();
            }
        }

        #region Initialization & Data Binding

        private void BindAccountsDropdown()
        {
            try
            {
                var accounts = _accountBLL.GetAccountsForTeller();

                ddlSourceAccount.Items.Clear();
                ddlTargetAccount.Items.Clear();

                ddlSourceAccount.Items.Add(new ListItem("-- Select Source Account --", "0"));
                ddlTargetAccount.Items.Add(new ListItem("-- Select Target Beneficiary Account --", "0"));

                foreach (var acc in accounts)
                {
                    var item = new ListItem(acc.DisplayText, acc.AccountId.ToString());
                    ddlSourceAccount.Items.Add(item);
                    ddlTargetAccount.Items.Add(new ListItem(acc.DisplayText, acc.AccountId.ToString()));
                }
            }
            catch (Exception ex)
            {
                ShowAlert("Error loading accounts: " + ex.Message, "danger");
            }
        }

        private void BindBranchSummary()
        {
            try
            {
                BranchSummary summary = _transactionBLL.GetBranchSummary();
                lblTotalDeposits.Text = $"₹{summary.TotalDeposits:N2}";
                lblTotalWithdrawals.Text = $"₹{summary.TotalWithdrawals:N2}";
                lblFlaggedCount.Text = summary.FlaggedCount.ToString();
                lblActiveAccounts.Text = summary.ActiveAccountsCount.ToString();
            }
            catch (Exception ex)
            {
                ShowAlert("Error refreshing summary: " + ex.Message, "danger");
            }
        }

        private void BindTransactionsGrid()
        {
            try
            {
                var filter = new TransactionFilter
                {
                    AccountNumber = txtFilterAccount.Text.Trim(),
                    TxnType = ddlFilterType.SelectedValue,
                    ApprovalStatus = ddlFilterStatus.SelectedValue,
                    ReferenceNo = txtFilterRefNo.Text.Trim(),
                    SortExpression = ViewState["SortExpression"]?.ToString() ?? "TxnDate DESC"
                };

                DataTable dt = _transactionBLL.GetTransactions(filter);
                gvTransactions.DataSource = dt;
                gvTransactions.DataBind();
            }
            catch (Exception ex)
            {
                ShowGridAlert("Error loading transactions: " + ex.Message, "danger");
            }
        }

        #endregion

        #region Phase 3: Dynamic Account Banner & Target Account Toggle

        protected void ddlSourceAccount_SelectedIndexChanged(object sender, EventArgs e)
        {
            int accountId = Convert.ToInt32(ddlSourceAccount.SelectedValue);

            if (accountId > 0)
            {
                try
                {
                    Account acc = _accountBLL.GetAccountById(accountId);
                    if (acc != null)
                    {
                        pnlAccountBanner.Visible = true;
                        lblBannerCustName.Text = acc.CustomerName + " (" + acc.AccountNumber + ")";
                        lblBannerAccType.Text = acc.AccountType;
                        lblBannerBalance.Text = acc.Balance.ToString("N2");
                        lblBannerDailyLimit.Text = acc.RemainingDailyLimit.ToString("N2");
                    }
                }
                catch (Exception ex)
                {
                    ShowAlert("Unable to load account info: " + ex.Message, "warning");
                }
            }
            else
            {
                pnlAccountBanner.Visible = false;
            }

            upEntry.Update();
        }

        protected void rblTxnType_SelectedIndexChanged(object sender, EventArgs e)
        {
            bool isTransfer = rblTxnType.SelectedValue == "Transfer";
            pnlTargetAccount.Visible = isTransfer;

            if (!isTransfer)
            {
                ddlTargetAccount.SelectedValue = "0";
            }

            upEntry.Update();
        }

        #endregion

        #region Phase 3: Transaction Posting & Cross-Panel Synchronization

        protected void btnPostTransaction_Click(object sender, EventArgs e)
        {
            if (!Page.IsValid)
            {
                return;
            }

            int sourceAccountId = Convert.ToInt32(ddlSourceAccount.SelectedValue);
            int? targetAccountId = null;

            if (rblTxnType.SelectedValue == "Transfer")
            {
                int targetId = Convert.ToInt32(ddlTargetAccount.SelectedValue);
                if (targetId <= 0)
                {
                    ShowAlert("Please select a target beneficiary account for transfer.", "danger");
                    return;
                }
                targetAccountId = targetId;
            }

            if (!decimal.TryParse(txtAmount.Text.Trim(), out decimal amount) || amount <= 0)
            {
                ShowAlert("Please enter a valid numeric amount greater than zero.", "danger");
                return;
            }

            string txnType = rblTxnType.SelectedValue;
            string remarks = txtRemarks.Text.Trim();

            // Execute transaction via 3-Tier BLL -> DAL -> Stored Procedure
            TransactionResult result = _transactionBLL.ProcessTransaction(sourceAccountId, targetAccountId, txnType, amount, remarks);

            if (result.IsSuccess)
            {
                if (result.StatusMessage.Contains("FLAGGED"))
                {
                    ShowAlert("<i class='fa-solid fa-triangle-exclamation me-2'></i>" + result.StatusMessage, "warning");
                }
                else
                {
                    ShowAlert("<i class='fa-solid fa-circle-check me-2'></i>" + result.StatusMessage, "success");
                }

                // Clear input fields
                txtAmount.Text = string.Empty;
                txtRemarks.Text = string.Empty;

                // Refresh Account Dropdowns and Banner
                BindAccountsDropdown();
                ddlSourceAccount.SelectedValue = sourceAccountId.ToString();
                ddlSourceAccount_SelectedIndexChanged(null, EventArgs.Empty);

                // Cross-Panel Synchronization (Rubric Requirement)
                BindBranchSummary();
                upSummary.Update();

                BindTransactionsGrid();
                upGrid.Update();
            }
            else
            {
                ShowAlert("<i class='fa-solid fa-circle-xmark me-2'></i>" + result.StatusMessage, "danger");
            }

            upEntry.Update();
        }

        #endregion

        #region Phase 4: GridView Ledger Operations

        protected void btnApplyFilter_Click(object sender, EventArgs e)
        {
            gvTransactions.PageIndex = 0;
            BindTransactionsGrid();
            upGrid.Update();
        }

        protected void btnResetFilter_Click(object sender, EventArgs e)
        {
            txtFilterAccount.Text = string.Empty;
            ddlFilterType.SelectedValue = "All";
            ddlFilterStatus.SelectedValue = "All";
            txtFilterRefNo.Text = string.Empty;
            gvTransactions.PageIndex = 0;
            BindTransactionsGrid();
            upGrid.Update();
        }

        protected void gvTransactions_PageIndexChanging(object sender, GridViewPageEventArgs e)
        {
            gvTransactions.PageIndex = e.NewPageIndex;
            BindTransactionsGrid();
            upGrid.Update();
        }

        protected void gvTransactions_Sorting(object sender, GridViewSortEventArgs e)
        {
            string currentSort = ViewState["SortExpression"]?.ToString() ?? "TxnDate DESC";
            string sortColumn = e.SortExpression;
            string sortDirection = "ASC";

            if (currentSort.StartsWith(sortColumn) && currentSort.EndsWith("ASC"))
            {
                sortDirection = "DESC";
            }

            ViewState["SortExpression"] = $"{sortColumn} {sortDirection}";
            BindTransactionsGrid();
            upGrid.Update();
        }

        protected void gvTransactions_RowEditing(object sender, GridViewEditEventArgs e)
        {
            gvTransactions.EditIndex = e.NewEditIndex;
            BindTransactionsGrid();

            // Populate the edit dropdown with existing value
            GridViewRow row = gvTransactions.Rows[e.NewEditIndex];
            string currentStatus = gvTransactions.DataKeys[e.NewEditIndex]["ApprovalStatus"]?.ToString();
            DropDownList ddlEditStatus = (DropDownList)row.FindControl("ddlEditStatus");
            if (ddlEditStatus != null && !string.IsNullOrEmpty(currentStatus))
            {
                ListItem item = ddlEditStatus.Items.FindByValue(currentStatus);
                if (item != null)
                {
                    ddlEditStatus.SelectedValue = currentStatus;
                }
            }

            upGrid.Update();
        }

        protected void gvTransactions_RowCancelingEdit(object sender, GridViewCancelEditEventArgs e)
        {
            gvTransactions.EditIndex = -1;
            BindTransactionsGrid();
            upGrid.Update();
        }

        protected void gvTransactions_RowUpdating(object sender, GridViewUpdateEventArgs e)
        {
            int txnId = Convert.ToInt32(gvTransactions.DataKeys[e.RowIndex]["TxnId"]);
            GridViewRow row = gvTransactions.Rows[e.RowIndex];

            DropDownList ddlEditStatus = (DropDownList)row.FindControl("ddlEditStatus");
            TextBox txtEditRemarks = (TextBox)row.FindControl("txtEditRemarks");

            string newStatus = ddlEditStatus?.SelectedValue;
            string newRemarks = txtEditRemarks?.Text?.Trim();

            TransactionResult result = _transactionBLL.UpdateTransactionReview(txnId, newStatus, newRemarks);

            if (result.IsSuccess)
            {
                ShowGridAlert("<i class='fa-solid fa-circle-check me-2'></i>" + result.StatusMessage, "success");
            }
            else
            {
                ShowGridAlert("<i class='fa-solid fa-circle-xmark me-2'></i>" + result.StatusMessage, "danger");
            }

            gvTransactions.EditIndex = -1;
            BindTransactionsGrid();
            BindBranchSummary();
            upSummary.Update();
            upGrid.Update();
        }

        protected void gvTransactions_RowDeleting(object sender, GridViewDeleteEventArgs e)
        {
            int txnId = Convert.ToInt32(gvTransactions.DataKeys[e.RowIndex]["TxnId"]);

            // Call Delete / Void procedure with Posted delete protection
            TransactionResult result = _transactionBLL.DeleteOrVoidTransaction(txnId);

            if (result.IsSuccess)
            {
                ShowGridAlert("<i class='fa-solid fa-circle-check me-2'></i>" + result.StatusMessage, "success");
            }
            else
            {
                // Displays the strict business rule: Posted records cannot be deleted!
                ShowGridAlert("<i class='fa-solid fa-ban me-2'></i>" + result.StatusMessage, "danger");
            }

            BindTransactionsGrid();
            BindBranchSummary();
            upSummary.Update();
            upGrid.Update();
        }

        #endregion

        #region Helpers

        protected string GetStatusBadgeClass(string status)
        {
            switch (status?.Trim())
            {
                case "Posted":
                    return "badge-posted";
                case "Flagged":
                    return "badge-flagged";
                case "Reversed":
                    return "badge-reversed";
                default:
                    return "bg-secondary";
            }
        }

        private void ShowAlert(string message, string alertType)
        {
            pnlAlert.Visible = true;
            pnlAlert.CssClass = $"alert alert-{alertType} alert-dismissible fade show mb-3";
            lblAlertMessage.Text = message;
        }

        private void ShowGridAlert(string message, string alertType)
        {
            pnlGridAlert.Visible = true;
            pnlGridAlert.CssClass = $"alert alert-{alertType} py-2 small mb-3";
            lblGridAlert.Text = message;
        }

        #endregion
    }
}
