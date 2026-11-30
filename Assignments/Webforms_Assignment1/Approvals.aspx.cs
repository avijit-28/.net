using System;
using System.Collections.Generic;
using System.Web.UI;
using System.Web.UI.WebControls;
using Webforms_Assignment1.BLL;
using Webforms_Assignment1.Models;

namespace Webforms_Assignment1
{
    public partial class Approvals : Page
    {
        private readonly LedgerBLL _ledgerBLL = new LedgerBLL();

        protected void Page_Load(object sender, EventArgs e)
        {
            AuthSession.RequireAuth();

            if (!AuthSession.HasPermission("TXN.APPROVE") && !AuthSession.HasPermission("TXN.REJECT"))
            {
                Response.Redirect("~/Error.aspx?code=403", true);
                return;
            }

            if (!IsPostBack)
            {
                BindApprovals();
            }
        }

        private void BindApprovals()
        {
            try
            {
                List<ApprovalItem> items = _ledgerBLL.GetPendingApprovals();
                lblPendingCount.Text = items.Count.ToString();
                gvApprovals.DataSource = items;
                gvApprovals.DataBind();
            }
            catch (Exception)
            {
                ShowAlert("Unable to load pending approval queue.", false);
            }
        }

        protected bool CanApprove()
        {
            return AuthSession.HasPermission("TXN.APPROVE");
        }

        protected bool CanReject()
        {
            return AuthSession.HasPermission("TXN.REJECT");
        }

        protected bool IsSelfInitiated(object initiatedByObj)
        {
            if (initiatedByObj == null || !AuthSession.CurrentUserId.HasValue)
            {
                return false;
            }

            if (int.TryParse(initiatedByObj.ToString(), out int makerId))
            {
                return makerId == AuthSession.CurrentUserId.Value;
            }
            return false;
        }

        protected void btnRefresh_Click(object sender, EventArgs e)
        {
            BindApprovals();
        }

        protected void gvApprovals_RowCommand(object sender, GridViewCommandEventArgs e)
        {
            AuthSession.RequireAuth();
            if (e.CommandName != "PromptApprove" && e.CommandName != "PromptReject")
            {
                return;
            }

            string action = e.CommandName == "PromptApprove" ? "Approve" : "Reject";
            string requiredPerm = action == "Approve" ? "TXN.APPROVE" : "TXN.REJECT";
            if (!AuthSession.HasPermission(requiredPerm))
            {
                ShowAlert("Access denied: " + requiredPerm + " permission is required.", false);
                return;
            }

            string[] parts = (e.CommandArgument?.ToString() ?? string.Empty).Split('|');
            if (parts.Length >= 1 && long.TryParse(parts[0], out long txnId))
            {
                // Server-side self-approval guard before opening modal
                List<ApprovalItem> items = _ledgerBLL.GetPendingApprovals();
                ApprovalItem target = items.Find(i => i.TransactionId == txnId);
                if (target != null && target.InitiatedByUserId.HasValue && AuthSession.CurrentUserId.HasValue
                    && target.InitiatedByUserId.Value == AuthSession.CurrentUserId.Value)
                {
                    ShowAlert("Maker-Checker violation: You cannot approve or reject a transaction you initiated.", false);
                    return;
                }

                hfDecisionTxnId.Value = txnId.ToString();
                hfDecisionAction.Value = action;
                lblDecisionTitle.Text = action == "Approve" ? "Confirm Transaction Approval" : "Confirm Transaction Rejection";
                lblDecisionRef.Text = parts.Length > 1 ? parts[1] : ("#" + txnId);
                txtDecisionReason.Text = string.Empty;
                btnConfirmDecision.CssClass = action == "Approve" ? "btn btn-success btn-sm" : "btn btn-danger btn-sm";
                btnConfirmDecision.Text = action == "Approve" ? "Approve Transaction" : "Reject Transaction";
                pnlDecisionModal.Visible = true;
            }
        }

        protected void btnConfirmDecision_Click(object sender, EventArgs e)
        {
            AuthSession.RequireAuth();

            if (!long.TryParse(hfDecisionTxnId.Value, out long txnId) || txnId <= 0)
            {
                ShowAlert("Invalid transaction ID.", false);
                pnlDecisionModal.Visible = false;
                return;
            }

            string action = hfDecisionAction.Value;
            string requiredPerm = action == "Approve" ? "TXN.APPROVE" : "TXN.REJECT";
            if (!AuthSession.HasPermission(requiredPerm))
            {
                ShowAlert("Access denied: " + requiredPerm + " permission is required.", false);
                pnlDecisionModal.Visible = false;
                return;
            }

            string reason = txtDecisionReason.Text.Trim();
            if (string.IsNullOrWhiteSpace(reason))
            {
                ShowAlert("A supervisor reason is mandatory for approval/rejection.", false);
                return;
            }

            LedgerTransactionResult res = action == "Approve"
                ? _ledgerBLL.ApproveTransaction(txnId, reason)
                : _ledgerBLL.RejectTransaction(txnId, reason);

            pnlDecisionModal.Visible = false;
            ShowAlert(res.StatusMessage, res.IsSuccess);
            BindApprovals();
        }

        protected void btnCancelDecision_Click(object sender, EventArgs e)
        {
            pnlDecisionModal.Visible = false;
        }

        private void ShowAlert(string message, bool success)
        {
            pnlAlert.Visible = true;
            pnlAlert.CssClass = success ? "alert alert-success mb-3 small" : "alert alert-danger mb-3 small";
            lblAlert.Text = Server.HtmlEncode(message);
        }
    }
}
