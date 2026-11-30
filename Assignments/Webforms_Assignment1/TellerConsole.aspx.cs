using System;
using System.Collections.Generic;
using System.Data;
using System.Globalization;
using System.Web.UI;
using System.Web.UI.WebControls;
using Webforms_Assignment1.BLL;
using Webforms_Assignment1.Models;

namespace Webforms_Assignment1
{
    public partial class TellerConsole : Page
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

            if (!HasAnyTellerAccess())
            {
                Response.Redirect("~/Error.aspx?code=403", true);
                return;
            }

            if (!IsPostBack)
            {
                ViewState["LedgerSortCol"] = "CreatedAtUtc";
                ViewState["LedgerSortDir"] = "DESC";

                lblCurrentBranch.Text = AuthSession.CurrentBranchCode ?? "ALL";
                ConfigureInitiationPermissions();
                LoadSummary();
                LoadAccountDropdowns();
                BindLedgerGrid();
                hfIdempotencyKey.Value = Guid.NewGuid().ToString("D");
            }
        }

        private bool HasAnyTellerAccess()
        {
            return AuthSession.HasPermission("TXN.DEPOSIT.INITIATE")
                || AuthSession.HasPermission("TXN.WITHDRAW.INITIATE")
                || AuthSession.HasPermission("TXN.TRANSFER.INITIATE")
                || AuthSession.HasPermission("TXN.READ_BRANCH")
                || AuthSession.HasPermission("TXN.READ_ALL")
                || AuthSession.HasPermission("ACCOUNT.READ");
        }

        private void ConfigureInitiationPermissions()
        {
            bool canDeposit = AuthSession.HasPermission("TXN.DEPOSIT.INITIATE");
            bool canWithdraw = AuthSession.HasPermission("TXN.WITHDRAW.INITIATE");
            bool canTransfer = AuthSession.HasPermission("TXN.TRANSFER.INITIATE");

            ddlTxnType.Items.Clear();
            if (canDeposit) ddlTxnType.Items.Add(new ListItem("Deposit", "Deposit"));
            if (canWithdraw) ddlTxnType.Items.Add(new ListItem("Withdrawal", "Withdrawal"));
            if (canTransfer) ddlTxnType.Items.Add(new ListItem("Fund Transfer", "Transfer"));

            bool canInitiateAny = ddlTxnType.Items.Count > 0;
            pnlTxnInputs.Visible = canInitiateAny;
            pnlNoInitiatePerm.Visible = !canInitiateAny;

            UpdateTransferVisibility();
        }

        private void LoadSummary()
        {
            try
            {
                if (AuthSession.HasPermission("REPORT.BRANCH.READ"))
                {
                    ReconciliationRow report = _ledgerBLL.GetReconciliationReport();
                    lblTotalCredits.Text = report.TotalCredits.ToString("N2");
                    lblTotalDebits.Text = report.TotalDebits.ToString("N2");
                    lblPostedCount.Text = report.PostedTransactionCount.ToString();
                    lblPendingCount.Text = report.PendingApprovalCount.ToString();
                    lblActiveAccounts.Text = report.ActiveAccountCount.ToString();
                    lblNetImbalance.Text = report.IsBalanced ? "Balanced" : "Imbalance: " + report.NetImbalance.ToString("N2");
                }
                else
                {
                    var accounts = _ledgerBLL.GetAccountsByBranch();
                    lblActiveAccounts.Text = accounts.Count.ToString();
                    lblTotalCredits.Text = "-";
                    lblTotalDebits.Text = "-";
                    lblPostedCount.Text = "-";
                    lblPendingCount.Text = "-";
                    lblNetImbalance.Text = "Restricted";
                }
            }
            catch (Exception)
            {
                lblNetImbalance.Text = "Unavailable";
            }
        }

        private void LoadAccountDropdowns()
        {
            try
            {
                List<BranchAccountInfo> accounts = _ledgerBLL.GetAccountsByBranch();

                ddlSourceAccount.DataSource = accounts;
                ddlSourceAccount.DataTextField = "DisplayText";
                ddlSourceAccount.DataValueField = "AccountId";
                ddlSourceAccount.DataBind();
                ddlSourceAccount.Items.Insert(0, new ListItem("-- Select Source Account --", ""));

                ddlTargetAccount.DataSource = accounts;
                ddlTargetAccount.DataTextField = "DisplayText";
                ddlTargetAccount.DataValueField = "AccountId";
                ddlTargetAccount.DataBind();
                ddlTargetAccount.Items.Insert(0, new ListItem("-- Select Target Account --", ""));
            }
            catch (Exception)
            {
                ShowFormAlert("Unable to load branch accounts.", false);
            }
        }

        protected void ddlTxnType_SelectedIndexChanged(object sender, EventArgs e)
        {
            UpdateTransferVisibility();
        }

        private void UpdateTransferVisibility()
        {
            bool isTransfer = string.Equals(ddlTxnType.SelectedValue, "Transfer", StringComparison.OrdinalIgnoreCase);
            pnlTargetAccount.Visible = isTransfer;
            rfvTargetAccount.Enabled = isTransfer;
            cvSelfTransfer.Enabled = isTransfer;
        }

        protected void ddlSourceAccount_SelectedIndexChanged(object sender, EventArgs e)
        {
            if (int.TryParse(ddlSourceAccount.SelectedValue, out int accountId) && accountId > 0)
            {
                var accounts = _ledgerBLL.GetAccountsByBranch();
                BranchAccountInfo acc = accounts.Find(a => a.AccountId == accountId);
                if (acc != null)
                {
                    lblBannerCustomer.Text = acc.CustomerName;
                    lblBannerPAN.Text = acc.PANNumber;
                    lblBannerType.Text = acc.AccountType;
                    lblBannerBalance.Text = acc.Balance.ToString("N2");
                    lblBannerLimit.Text = acc.DailyWithdrawalLimit.ToString("N2");
                    lblBannerStatus.Text = acc.AccountStatus;
                    lblBannerStatus.CssClass = string.Equals(acc.AccountStatus, "Active", StringComparison.OrdinalIgnoreCase)
                        ? "badge bg-success"
                        : "badge bg-danger";
                    pnlAccountBanner.Visible = true;
                    return;
                }
            }
            pnlAccountBanner.Visible = false;
        }

        protected void btnSubmitTxn_Click(object sender, EventArgs e)
        {
            AuthSession.RequireAuth();
            if (!Page.IsValid)
            {
                return;
            }

            string txnType = ddlTxnType.SelectedValue;
            string requiredPerm = txnType == "Deposit"
                ? "TXN.DEPOSIT.INITIATE"
                : (txnType == "Withdrawal" ? "TXN.WITHDRAW.INITIATE" : "TXN.TRANSFER.INITIATE");

            if (!AuthSession.HasPermission(requiredPerm))
            {
                ShowFormAlert("Access denied: you do not have permission to initiate " + txnType + " transactions.", false);
                return;
            }

            if (!int.TryParse(ddlSourceAccount.SelectedValue, out int sourceId) || sourceId <= 0)
            {
                ShowFormAlert("Please select a valid source account.", false);
                return;
            }

            if (!decimal.TryParse(txtAmount.Text.Trim(), NumberStyles.Number, CultureInfo.InvariantCulture, out decimal amount) || amount <= 0m)
            {
                ShowFormAlert("Please enter a valid positive amount.", false);
                return;
            }

            int? targetId = null;
            if (string.Equals(txnType, "Transfer", StringComparison.OrdinalIgnoreCase))
            {
                if (!int.TryParse(ddlTargetAccount.SelectedValue, out int tid) || tid <= 0)
                {
                    ShowFormAlert("Please select a valid target account.", false);
                    return;
                }
                if (tid == sourceId)
                {
                    ShowFormAlert("Source and target accounts cannot be the same.", false);
                    return;
                }
                targetId = tid;
            }

            string idempKey = string.IsNullOrWhiteSpace(hfIdempotencyKey.Value)
                ? Guid.NewGuid().ToString("D")
                : hfIdempotencyKey.Value.Trim();

            var request = new LedgerTransactionRequest
            {
                SourceAccountId = sourceId,
                TargetAccountId = targetId,
                TxnType = txnType,
                Amount = amount,
                Currency = "INR",
                Remarks = txtRemarks.Text.Trim(),
                IdempotencyKey = idempKey
            };

            LedgerTransactionResult result = _ledgerBLL.PostTransaction(request);
            if (result.IsSuccess)
            {
                ShowFormAlert($"Transaction {result.ReferenceNo} processed: {result.StatusMessage}", true);
                txtAmount.Text = string.Empty;
                txtRemarks.Text = string.Empty;
                hfIdempotencyKey.Value = Guid.NewGuid().ToString("D");

                LoadAccountDropdowns();
                if (ddlSourceAccount.Items.FindByValue(sourceId.ToString()) != null)
                {
                    ddlSourceAccount.SelectedValue = sourceId.ToString();
                    ddlSourceAccount_SelectedIndexChanged(null, EventArgs.Empty);
                }

                LoadSummary();
                BindLedgerGrid();
                upSummary.Update();
                upLedgerGrid.Update();
            }
            else
            {
                ShowFormAlert(result.StatusMessage ?? "Transaction failed.", false);
            }
        }

        private void BindLedgerGrid()
        {
            try
            {
                var filter = new LedgerTransactionFilter
                {
                    TxnType = ddlFilterType.SelectedValue == "All" ? null : ddlFilterType.SelectedValue,
                    Status = ddlFilterStatus.SelectedValue == "All" ? null : ddlFilterStatus.SelectedValue
                };

                if (DateTime.TryParse(txtFromDate.Text, out DateTime fromDt))
                {
                    filter.FromDate = fromDt.Date;
                }
                if (DateTime.TryParse(txtToDate.Text, out DateTime toDt))
                {
                    filter.ToDate = toDt.Date.AddDays(1).AddSeconds(-1);
                }

                DataTable dt = _ledgerBLL.GetLedgerTransactions(filter);
                string sortCol = ViewState["LedgerSortCol"] as string ?? "CreatedAtUtc";
                string sortDir = ViewState["LedgerSortDir"] as string ?? "DESC";

                DataView dv = dt.DefaultView;
                if (dt.Columns.Contains(sortCol))
                {
                    dv.Sort = sortCol + " " + sortDir;
                }

                gvLedger.DataSource = dv;
                gvLedger.DataBind();
            }
            catch (Exception)
            {
                ShowGridAlert("Unable to load ledger transactions.", false);
            }
        }

        protected void btnApplyFilter_Click(object sender, EventArgs e)
        {
            gvLedger.PageIndex = 0;
            BindLedgerGrid();
        }

        protected void btnResetFilter_Click(object sender, EventArgs e)
        {
            ddlFilterType.SelectedValue = "All";
            ddlFilterStatus.SelectedValue = "All";
            txtFromDate.Text = string.Empty;
            txtToDate.Text = string.Empty;
            gvLedger.PageIndex = 0;
            BindLedgerGrid();
        }

        protected void gvLedger_PageIndexChanging(object sender, GridViewPageEventArgs e)
        {
            gvLedger.PageIndex = e.NewPageIndex;
            BindLedgerGrid();
        }

        protected void gvLedger_Sorting(object sender, GridViewSortEventArgs e)
        {
            string currentCol = ViewState["LedgerSortCol"] as string ?? "CreatedAtUtc";
            string currentDir = ViewState["LedgerSortDir"] as string ?? "DESC";

            if (string.Equals(currentCol, e.SortExpression, StringComparison.OrdinalIgnoreCase))
            {
                ViewState["LedgerSortDir"] = currentDir == "ASC" ? "DESC" : "ASC";
            }
            else
            {
                ViewState["LedgerSortCol"] = e.SortExpression;
                ViewState["LedgerSortDir"] = "ASC";
            }

            BindLedgerGrid();
        }

        protected bool CanShowReverse(object statusObj)
        {
            string status = statusObj != null ? statusObj.ToString() : string.Empty;
            return string.Equals(status, "Posted", StringComparison.OrdinalIgnoreCase)
                && AuthSession.HasPermission("TXN.REVERSE");
        }

        protected void gvLedger_RowCommand(object sender, GridViewCommandEventArgs e)
        {
            AuthSession.RequireAuth();
            if (e.CommandName == "ReverseTxn")
            {
                if (!AuthSession.HasPermission("TXN.REVERSE"))
                {
                    ShowGridAlert("Access denied: TXN.REVERSE permission is required.", false);
                    return;
                }

                string[] parts = (e.CommandArgument?.ToString() ?? string.Empty).Split('|');
                if (parts.Length >= 1 && long.TryParse(parts[0], out long txnId))
                {
                    hfReverseTxnId.Value = txnId.ToString();
                    lblReverseRef.Text = parts.Length > 1 ? parts[1] : ("#" + txnId);
                    txtReverseReason.Text = string.Empty;
                    pnlReverseConfirm.Visible = true;
                }
            }
        }

        protected void btnConfirmReverse_Click(object sender, EventArgs e)
        {
            AuthSession.RequireAuth();
            if (!AuthSession.HasPermission("TXN.REVERSE"))
            {
                ShowGridAlert("Access denied: TXN.REVERSE permission is required.", false);
                return;
            }

            if (!long.TryParse(hfReverseTxnId.Value, out long txnId) || txnId <= 0)
            {
                ShowGridAlert("Invalid transaction selected for reversal.", false);
                return;
            }

            string reason = txtReverseReason.Text.Trim();
            if (string.IsNullOrWhiteSpace(reason))
            {
                ShowGridAlert("A reversal reason is mandatory.", false);
                return;
            }

            LedgerTransactionResult res = _ledgerBLL.ReverseTransaction(txnId, reason);
            pnlReverseConfirm.Visible = false;
            ShowGridAlert(res.StatusMessage, res.IsSuccess);

            if (res.IsSuccess)
            {
                LoadSummary();
                LoadAccountDropdowns();
                BindLedgerGrid();
                upSummary.Update();
                upTransactionForm.Update();
            }
        }

        protected void btnCancelReverse_Click(object sender, EventArgs e)
        {
            pnlReverseConfirm.Visible = false;
            hfReverseTxnId.Value = string.Empty;
        }

        private void ShowFormAlert(string message, bool success)
        {
            pnlFormAlert.Visible = true;
            pnlFormAlert.CssClass = success ? "alert alert-success mb-3 small" : "alert alert-danger mb-3 small";
            lblFormAlert.Text = Server.HtmlEncode(message);
        }

        private void ShowGridAlert(string message, bool success)
        {
            pnlGridAlert.Visible = true;
            pnlGridAlert.CssClass = success ? "alert alert-success mb-3 small" : "alert alert-danger mb-3 small";
            lblGridAlert.Text = Server.HtmlEncode(message);
        }
    }
}
