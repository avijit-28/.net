using System;
using System.Collections.Generic;
using System.Data;
using System.Web.UI;
using System.Web.UI.WebControls;
using Webforms_Assignment1.BLL;
using Webforms_Assignment1.Models;

namespace Webforms_Assignment1
{
    public partial class Approvals : Page
    {
        private readonly LedgerBLL _ledgerBLL = new LedgerBLL();
        private readonly AuthBLL _authBLL = new AuthBLL();

        protected void Page_Load(object sender, EventArgs e)
        {
            AuthSession.RequireAuth();

            if (!AuthSession.HasPermission("TXN.APPROVE")
                && !AuthSession.HasPermission("TXN.REJECT")
                && !AuthSession.HasPermission("ROLE.ASSIGN"))
            {
                Response.Redirect("~/Error.aspx?code=403", true);
                return;
            }

            if (!IsPostBack)
            {
                BindApprovals();
                BindPendingRegistrations();
                BindPendingAccountOpenings();
            }
        }

        private void BindApprovals()
        {
            try
            {
                if (!AuthSession.HasPermission("TXN.APPROVE") && !AuthSession.HasPermission("TXN.REJECT"))
                {
                    lblPendingCount.Text = "0";
                    gvApprovals.DataSource = new List<ApprovalItem>();
                    gvApprovals.DataBind();
                    return;
                }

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

        private void BindPendingRegistrations()
        {
            try
            {
                List<PendingUserRegistration> regs = _authBLL.GetPendingUserRegistrations();
                lblPendingRegCount.Text = regs.Count.ToString();
                gvPendingRegistrations.DataSource = regs;
                gvPendingRegistrations.DataBind();
            }
            catch (Exception)
            {
                lblPendingRegCount.Text = "0";
                gvPendingRegistrations.DataSource = new List<PendingUserRegistration>();
                gvPendingRegistrations.DataBind();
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
            BindPendingRegistrations();
            BindPendingAccountOpenings();
        }

        private void BindPendingAccountOpenings()
        {
            try
            {
                string role = AuthSession.CurrentRole;
                bool canReviewAcc = role == "BranchManager" || role == "SecurityAdmin" || role == "SystemAdmin";
                pnlPendingAccountOpenings.Visible = canReviewAcc;
                if (!canReviewAcc)
                {
                    return;
                }

                DataTable dt = _ledgerBLL.GetPendingAccountOpeningRequests();
                lblPendingAccOpenCount.Text = dt.Rows.Count.ToString();
                gvPendingAccountOpenings.DataSource = dt;
                gvPendingAccountOpenings.DataBind();
            }
            catch (Exception)
            {
                lblPendingAccOpenCount.Text = "0";
                gvPendingAccountOpenings.DataSource = new DataTable();
                gvPendingAccountOpenings.DataBind();
            }
        }

        protected void gvPendingAccountOpenings_RowCommand(object sender, GridViewCommandEventArgs e)
        {
            if (e.CommandName != "ApproveAccOpen" && e.CommandName != "RejectAccOpen")
            {
                return;
            }

            string[] parts = (e.CommandArgument?.ToString() ?? string.Empty).Split('|');
            if (parts.Length < 2 || !int.TryParse(parts[0], out int reqId))
            {
                return;
            }

            string action = e.CommandName == "ApproveAccOpen" ? "Approve" : "Reject";
            hfDecisionType.Value = "AccountOpening";
            hfDecisionTxnId.Value = reqId.ToString();
            hfDecisionAction.Value = action;
            lblDecisionTitle.Text = action + " Customer Bank Account Request";
            lblDecisionRef.Text = "Application #" + reqId + " - " + parts[1];
            txtDecisionReason.Text = action == "Approve" ? "KYC verified and approved by Bank Manager." : string.Empty;
            pnlDecisionModal.Visible = true;
        }
            BindPendingRegistrations();
        }

        protected void gvPendingRegistrations_RowCommand(object sender, GridViewCommandEventArgs e)
        {
            AuthSession.RequireAuth();
            if (e.CommandName != "ApproveReg" && e.CommandName != "RejectReg")
            {
                return;
            }

            string action = e.CommandName == "ApproveReg" ? "Approve" : "Reject";
            string[] parts = (e.CommandArgument?.ToString() ?? string.Empty).Split('|');
            if (parts.Length >= 1 && int.TryParse(parts[0], out int targetUserId))
            {
                hfDecisionType.Value = "Reg";
                hfDecisionTxnId.Value = targetUserId.ToString();
                hfDecisionAction.Value = action;
                lblDecisionTitle.Text = action == "Approve" ? "Approve Staff Role Registration" : "Reject Staff Role Registration";
                lblDecisionRef.Text = parts.Length > 1 ? parts[1] : ("User #" + targetUserId);
                txtDecisionReason.Text = string.Empty;
                btnConfirmDecision.CssClass = action == "Approve" ? "btn btn-success btn-sm" : "btn btn-danger btn-sm";
                btnConfirmDecision.Text = action == "Approve" ? "Approve Registration" : "Reject Registration";
                pnlDecisionModal.Visible = true;
            }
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

                hfDecisionType.Value = "Txn";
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

            string decisionType = hfDecisionType.Value;
            string action = hfDecisionAction.Value;
            string reason = txtDecisionReason.Text.Trim();

            if (decisionType == "AccountOpening")
            {
                if (!int.TryParse(hfDecisionTxnId.Value, out int accReqId) || accReqId <= 0)
                {
                    ShowAlert("Invalid account request ID.", false);
                    pnlDecisionModal.Visible = false;
                    return;
                }

                LedgerTransactionResult accRes = _ledgerBLL.ApproveOrRejectAccountOpeningRequest(accReqId, action, reason);
                pnlDecisionModal.Visible = false;
                ShowAlert(accRes.StatusMessage, accRes.IsSuccess);
                BindPendingAccountOpenings();
                return;
            }

            if (decisionType == "Reg")
            {
                if (!int.TryParse(hfDecisionTxnId.Value, out int targetUserId) || targetUserId <= 0)
                {
                    ShowAlert("Invalid user ID.", false);
                    pnlDecisionModal.Visible = false;
                    return;
                }

                if (string.IsNullOrWhiteSpace(reason))
                {
                    ShowAlert("A reason is mandatory for registration approval/rejection.", false);
                    return;
                }

                AuthResult regRes = _authBLL.ApproveOrRejectUserRegistration(targetUserId, action, reason);
                pnlDecisionModal.Visible = false;
                ShowAlert(regRes.Message, regRes.Success);
                BindPendingRegistrations();
                return;
            }

            if (!long.TryParse(hfDecisionTxnId.Value, out long txnId) || txnId <= 0)
            {
                ShowAlert("Invalid transaction ID.", false);
                pnlDecisionModal.Visible = false;
                return;
            }

            string requiredPerm = action == "Approve" ? "TXN.APPROVE" : "TXN.REJECT";
            if (!AuthSession.HasPermission(requiredPerm))
            {
                ShowAlert("Access denied: " + requiredPerm + " permission is required.", false);
                pnlDecisionModal.Visible = false;
                return;
            }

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
