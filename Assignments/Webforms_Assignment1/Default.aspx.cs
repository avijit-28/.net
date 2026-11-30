using System;
using System.Data;
using System.Web.UI;
using System.Web.UI.WebControls;
using Webforms_Assignment1.BLL;
using Webforms_Assignment1.Models;

namespace Webforms_Assignment1
{
    public partial class _Default : Page
    {
        private readonly AccountBLL _accountBLL = new AccountBLL();
        private readonly TransactionBLL _transactionBLL = new TransactionBLL();

        protected void Page_Load(object sender, EventArgs e)
        {
            if (!IsPostBack)
            {
                ViewState["SortColumn"] = "TxnDate";
                ViewState["SortDirection"] = "DESC";

                LoadBranchSummary();
                LoadAccountDropdowns();
                BindTransactionsGrid();
            }
        }

        #region Zone 1: Summary Panel

        private void LoadBranchSummary()
        {
            try
            {
                BranchSummary summary = _transactionBLL.GetBranchSummary();
                lblTotalDeposits.Text = summary.TotalDeposits.ToString("N2");
                lblTotalWithdrawals.Text = summary.TotalWithdrawals.ToString("N2");
                lblFlaggedCount.Text = summary.FlaggedCount.ToString();
                lblActiveAccounts.Text = summary.ActiveAccountsCount.ToString();
            }
            catch (Exception)
            {
                lblTotalDeposits.Text = "0.00";
                lblTotalWithdrawals.Text = "0.00";
                lblFlaggedCount.Text = "0";
                lblActiveAccounts.Text = "0";
            }
        }

        #endregion

        #region Zone 2: Transaction Entry & Dynamic Info

        private void LoadAccountDropdowns()
        {
            try
            {
                var accounts = _accountBLL.GetAccountsForTeller();

                // Bind Source Account Dropdown
                ddlSourceAccount.DataSource = accounts;
                ddlSourceAccount.DataTextField = "DisplayText";
                ddlSourceAccount.DataValueField = "AccountId";
                ddlSourceAccount.DataBind();
                ddlSourceAccount.Items.Insert(0, new ListItem("-- Select Source Account --", ""));

                // Bind Target Account Dropdown
                ddlTargetAccount.DataSource = accounts;
                ddlTargetAccount.DataTextField = "DisplayText";
                ddlTargetAccount.DataValueField = "AccountId";
                ddlTargetAccount.DataBind();
                ddlTargetAccount.Items.Insert(0, new ListItem("-- Select Target Beneficiary Account --", ""));
            }
            catch (Exception ex)
            {
                ShowAlert("Failed to load accounts: " + ex.Message, false);
            }
        }

        protected void ddlSourceAccount_SelectedIndexChanged(object sender, EventArgs e)
        {
            UpdateAccountBanner();
        }

        private void UpdateAccountBanner()
        {
            if (int.TryParse(ddlSourceAccount.SelectedValue, out int accountId) && accountId > 0)
            {
                Account acc = _accountBLL.GetAccountById(accountId);
                if (acc != null)
                {
                    lblBannerCustomer.Text = acc.CustomerName;
                    lblBannerPAN.Text = acc.PANNumber;
                    lblBannerType.Text = acc.AccountType;
                    lblBannerBalance.Text = acc.Balance.ToString("N2");
                    lblBannerDailyLimit.Text = acc.RemainingDailyLimit.ToString("N2");
                    lblBannerMaxLimit.Text = acc.DailyWithdrawalLimit.ToString("N2");
                    pnlAccountBanner.Visible = true;
                    return;
                }
            }

            pnlAccountBanner.Visible = false;
        }

        protected void rblTxnType_SelectedIndexChanged(object sender, EventArgs e)
        {
            bool isTransfer = rblTxnType.SelectedValue == "Transfer";
            divTargetAccount.Visible = isTransfer;
            rfvTargetAccount.Enabled = isTransfer;
            cvTargetAccount.Enabled = isTransfer;

            if (!isTransfer)
            {
                ddlTargetAccount.SelectedIndex = 0;
            }
        }

        protected void btnSubmitTxn_Click(object sender, EventArgs e)
        {
            if (!Page.IsValid)
                return;

            if (!int.TryParse(ddlSourceAccount.SelectedValue, out int sourceAccountId) || sourceAccountId <= 0)
            {
                ShowAlert("Please select a valid source account.", false);
                return;
            }

            string txnType = rblTxnType.SelectedValue;
            int? targetAccountId = null;

            if (txnType == "Transfer")
            {
                if (int.TryParse(ddlTargetAccount.SelectedValue, out int targetId) && targetId > 0)
                {
                    targetAccountId = targetId;
                }
                else
                {
                    ShowAlert("Please select a valid target beneficiary account for transfer.", false);
                    return;
                }

                if (sourceAccountId == targetAccountId.Value)
                {
                    ShowAlert("Self-Transfer Blocked: Source and Target account cannot be identical.", false);
                    return;
                }
            }

            if (!decimal.TryParse(txtAmount.Text.Trim(), out decimal amount) || amount <= 0.00m)
            {
                ShowAlert("Please enter a valid positive transaction amount.", false);
                return;
            }

            string remarks = txtRemarks.Text.Trim();

            // Execute Transaction via BLL
            TransactionResult result = _transactionBLL.ProcessTransaction(sourceAccountId, targetAccountId, txnType, amount, remarks);

            if (result.IsSuccess)
            {
                // Clear input controls
                txtAmount.Text = string.Empty;
                txtRemarks.Text = string.Empty;

                bool isFlagged = result.StatusMessage.Contains("FLAGGED");
                ShowAlert(result.StatusMessage, true, isFlagged);

                // Refresh Account info banner
                UpdateAccountBanner();
                LoadAccountDropdowns();

                // Re-select source account in dropdown
                ddlSourceAccount.SelectedValue = sourceAccountId.ToString();
                UpdateAccountBanner();

                // Cross-Panel Synchronization (Update Zone 1 & Zone 3)
                LoadBranchSummary();
                upSummary.Update();

                BindTransactionsGrid();
                upGrid.Update();
            }
            else
            {
                ShowAlert(result.StatusMessage, false);
            }
        }

        private void ShowAlert(string message, bool isSuccess, bool isFlagged = false)
        {
            pnlStatus.Visible = true;
            litStatusMessage.Text = message;

            if (isSuccess)
            {
                divAlertClass.Attributes["class"] = isFlagged 
                    ? "alert alert-warning alert-dismissible fade show mb-0 fw-bold" 
                    : "alert alert-success alert-dismissible fade show mb-0 fw-bold";
            }
            else
            {
                divAlertClass.Attributes["class"] = "alert alert-danger alert-dismissible fade show mb-0 fw-bold";
            }
        }

        #endregion

        #region Zone 3: Audit Ledger GridView

        private void BindTransactionsGrid()
        {
            try
            {
                var filter = new TransactionFilter
                {
                    AccountNumber = txtFilterAccount.Text.Trim(),
                    TxnType = ddlFilterTxnType.SelectedValue,
                    ApprovalStatus = ddlFilterStatus.SelectedValue,
                    ReferenceNo = txtFilterRefNo.Text.Trim(),
                    SortExpression = $"{ViewState["SortColumn"]} {ViewState["SortDirection"]}"
                };

                DataTable dt = _transactionBLL.GetTransactions(filter);
                gvTransactions.DataSource = dt;
                gvTransactions.DataBind();
            }
            catch (Exception ex)
            {
                lblGridMessage.Text = $"<div class='alert alert-danger py-1 small mb-2'>Error loading ledger: {ex.Message}</div>";
            }
        }

        protected void btnApplyFilter_Click(object sender, EventArgs e)
        {
            gvTransactions.PageIndex = 0;
            BindTransactionsGrid();
        }

        protected void btnResetFilter_Click(object sender, EventArgs e)
        {
            txtFilterAccount.Text = string.Empty;
            ddlFilterTxnType.SelectedIndex = 0;
            ddlFilterStatus.SelectedIndex = 0;
            txtFilterRefNo.Text = string.Empty;
            gvTransactions.PageIndex = 0;
            BindTransactionsGrid();
        }

        protected void gvTransactions_PageIndexChanging(object sender, GridViewPageEventArgs e)
        {
            gvTransactions.PageIndex = e.NewPageIndex;
            BindTransactionsGrid();
        }

        protected void gvTransactions_Sorting(object sender, GridViewSortEventArgs e)
        {
            string sortColumn = e.SortExpression;
            string sortDirection = "ASC";

            if (ViewState["SortColumn"]?.ToString() == sortColumn)
            {
                sortDirection = ViewState["SortDirection"]?.ToString() == "ASC" ? "DESC" : "ASC";
            }

            ViewState["SortColumn"] = sortColumn;
            ViewState["SortDirection"] = sortDirection;

            BindTransactionsGrid();
        }

        protected void gvTransactions_RowEditing(object sender, GridViewEditEventArgs e)
        {
            gvTransactions.EditIndex = e.NewEditIndex;
            BindTransactionsGrid();

            // Set current approval status in Edit DropDownList
            GridViewRow row = gvTransactions.Rows[e.NewEditIndex];
            string currentStatus = gvTransactions.DataKeys[e.NewEditIndex].Values["ApprovalStatus"]?.ToString();
            DropDownList ddlEditStatus = row.FindControl("ddlEditStatus") as DropDownList;
            if (ddlEditStatus != null && !string.IsNullOrEmpty(currentStatus))
            {
                ListItem item = ddlEditStatus.Items.FindByValue(currentStatus);
                if (item != null)
                {
                    ddlEditStatus.SelectedValue = currentStatus;
                }
            }
        }

        protected void gvTransactions_RowCancelingEdit(object sender, GridViewCancelEditEventArgs e)
        {
            gvTransactions.EditIndex = -1;
            BindTransactionsGrid();
        }

        protected void gvTransactions_RowUpdating(object sender, GridViewUpdateEventArgs e)
        {
            try
            {
                int txnId = Convert.ToInt32(gvTransactions.DataKeys[e.RowIndex].Values["TxnId"]);
                GridViewRow row = gvTransactions.Rows[e.RowIndex];

                DropDownList ddlEditStatus = row.FindControl("ddlEditStatus") as DropDownList;
                TextBox txtEditRemarks = row.FindControl("txtEditRemarks") as TextBox;

                string newStatus = ddlEditStatus?.SelectedValue ?? "Posted";
                string newRemarks = txtEditRemarks?.Text?.Trim() ?? string.Empty;

                TransactionResult result = _transactionBLL.UpdateTransactionReview(txnId, newStatus, newRemarks);

                if (result.IsSuccess)
                {
                    gvTransactions.EditIndex = -1;
                    lblGridMessage.Text = $"<div class='alert alert-success py-1 small mb-2'><strong>Success:</strong> {result.StatusMessage}</div>";

                    // Refresh both grid and summary metrics
                    BindTransactionsGrid();
                    LoadBranchSummary();
                    upSummary.Update();

                    // Refresh account balances
                    LoadAccountDropdowns();
                    UpdateAccountBanner();
                    upEntry.Update();
                }
                else
                {
                    lblGridMessage.Text = $"<div class='alert alert-danger py-1 small mb-2'><strong>Review Failed:</strong> {result.StatusMessage}</div>";
                }
            }
            catch (Exception ex)
            {
                lblGridMessage.Text = $"<div class='alert alert-danger py-1 small mb-2'><strong>Exception:</strong> {ex.Message}</div>";
            }
        }

        protected void gvTransactions_RowDeleting(object sender, GridViewDeleteEventArgs e)
        {
            try
            {
                int txnId = Convert.ToInt32(gvTransactions.DataKeys[e.RowIndex].Values["TxnId"]);
                string status = gvTransactions.DataKeys[e.RowIndex].Values["ApprovalStatus"]?.ToString();

                TransactionResult result = _transactionBLL.DeleteOrVoidTransaction(txnId);

                if (result.IsSuccess)
                {
                    lblGridMessage.Text = $"<div class='alert alert-success py-1 small mb-2'><strong>Voided:</strong> {result.StatusMessage}</div>";
                    BindTransactionsGrid();
                    LoadBranchSummary();
                    upSummary.Update();
                }
                else
                {
                    // Business rule warning (Posted records cannot be deleted)
                    lblGridMessage.Text = $"<div class='alert alert-warning py-1 small mb-2'><strong>Action Blocked:</strong> {result.StatusMessage}</div>";
                }
            }
            catch (Exception ex)
            {
                lblGridMessage.Text = $"<div class='alert alert-danger py-1 small mb-2'><strong>Error:</strong> {ex.Message}</div>";
            }
        }

        #endregion

        #region Helper Styling Methods

        public string GetTxnTypeBadge(string txnType)
        {
            switch (txnType)
            {
                case "Deposit":
                    return "bg-success text-white";
                case "Withdrawal":
                    return "bg-primary text-white";
                case "Transfer":
                    return "bg-info text-dark";
                default:
                    return "bg-secondary text-white";
            }
        }

        public string GetStatusBadge(string status)
        {
            switch (status)
            {
                case "Posted":
                    return "vp-badge-posted";
                case "Flagged":
                    return "vp-badge-flagged";
                case "Reversed":
                    return "vp-badge-reversed";
                default:
                    return "bg-secondary text-white";
            }
        }

        #endregion
    }
}
