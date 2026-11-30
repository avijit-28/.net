using System;
using System.Collections.Generic;
using System.Data;
using System.Linq;
using System.Web.UI;
using Webforms_Assignment1.BLL;
using Webforms_Assignment1.Models;

namespace Webforms_Assignment1
{
    public partial class Dashboard : Page
    {
        private readonly LedgerBLL _ledgerBLL = new LedgerBLL();
        private readonly AuthBLL _authBLL = new AuthBLL();

        protected void Page_Load(object sender, EventArgs e)
        {
            AuthSession.RequireAuth();

            if (!IsPostBack)
            {
                BindUserHeader();
                ConfigureRoleModules();
                LoadKpis();
                LoadRecentActivity();
            }
        }

        private void BindUserHeader()
        {
            lblUserDisplay.Text = string.IsNullOrWhiteSpace(AuthSession.CurrentFullName)
                ? AuthSession.CurrentUsername
                : AuthSession.CurrentFullName;
            lblRoleDisplay.Text = AuthSession.CurrentRole ?? "User";
            lblBranchDisplay.Text = AuthSession.CurrentBranchCode ?? "ALL";
        }

        private void ConfigureRoleModules()
        {
            bool isCustomer = string.Equals(AuthSession.CurrentRole, "Customer", StringComparison.OrdinalIgnoreCase);

            pnlModCustomerPortal.Visible = isCustomer;
            pnlModTeller.Visible = !isCustomer && (AuthSession.HasPermission("TXN.READ_BRANCH") || AuthSession.HasPermission("TXN.READ_ALL"));
            pnlModAccounts.Visible = !isCustomer && (AuthSession.HasPermission("ACCOUNT.READ_BRANCH") || AuthSession.HasPermission("REPORT.BRANCH.READ"));
            pnlModApprovals.Visible = AuthSession.HasPermission("TXN.APPROVE") || AuthSession.HasPermission("TXN.REJECT");
            pnlModAudit.Visible = AuthSession.HasPermission("AUDIT.READ");
            pnlModUsers.Visible = AuthSession.HasPermission("USER.CREATE")
                || AuthSession.HasPermission("ROLE.ASSIGN")
                || AuthSession.HasPermission("USER.DISABLE");

            lnkRecentTxnsViewAll.NavigateUrl = isCustomer ? "~/CustomerPortal.aspx" : "~/TellerConsole.aspx";
        }

        private void LoadKpis()
        {
            try
            {
                bool isCustomer = string.Equals(AuthSession.CurrentRole, "Customer", StringComparison.OrdinalIgnoreCase);
                if (isCustomer)
                {
                    List<BranchAccountInfo> accounts = _ledgerBLL.GetCustomerAccounts();
                    lblMyAccountsCount.Text = accounts.Count.ToString();
                    lblMyTotalBalance.Text = accounts.Sum(a => a.AvailableBalance).ToString("N2");
                    pnlKpiPersonal.Visible = true;
                }
                else if (AuthSession.HasPermission("REPORT.BRANCH.READ"))
                {
                    ReconciliationRow report = _ledgerBLL.GetReconciliationReport();
                    lblTotalCredits.Text = report.TotalCredits.ToString("N2");
                    lblTotalDebits.Text = report.TotalDebits.ToString("N2");
                    lblPostedCount.Text = report.PostedTransactionCount.ToString();
                    lblPendingApprovals.Text = report.PendingApprovalCount.ToString();
                    lblActiveAccounts.Text = report.ActiveAccountCount.ToString();
                    lblBalanceState.Text = report.IsBalanced ? "Balanced (0.00)" : "Imbalance: " + report.NetImbalance.ToString("N2");
                    pnlKpiBranch.Visible = true;
                }
            }
            catch (Exception)
            {
                pnlAlert.Visible = true;
                lblAlertMessage.Text = "Some dashboard metrics could not be loaded right now.";
            }
        }

        private void LoadRecentActivity()
        {
            try
            {
                bool isCustomer = string.Equals(AuthSession.CurrentRole, "Customer", StringComparison.OrdinalIgnoreCase);
                if (isCustomer)
                {
                    DataTable dt = _ledgerBLL.GetCustomerTransactions();
                    BindTop10Txns(dt);
                }
                else if (AuthSession.HasPermission("TXN.READ_BRANCH") || AuthSession.HasPermission("TXN.READ_ALL"))
                {
                    DataTable dt = _ledgerBLL.GetLedgerTransactions(new LedgerTransactionFilter());
                    BindTop10Txns(dt);
                }
            }
            catch (Exception)
            {
                pnlRecentTxns.Visible = false;
            }

            try
            {
                int? targetUserId = AuthSession.HasPermission("AUDIT.READ") ? (int?)null : AuthSession.CurrentUserId;
                List<AuditEventRecord> events = _authBLL.GetRecentSecurityEvents(targetUserId, 10);
                gvRecentSecurity.DataSource = events;
                gvRecentSecurity.DataBind();
            }
            catch (Exception)
            {
                gvRecentSecurity.DataSource = new List<AuditEventRecord>();
                gvRecentSecurity.DataBind();
            }
        }

        private void BindTop10Txns(DataTable dt)
        {
            if (dt.Rows.Count > 10)
            {
                DataTable top10 = dt.Clone();
                for (int i = 0; i < 10; i++)
                {
                    top10.ImportRow(dt.Rows[i]);
                }
                gvRecentTxns.DataSource = top10;
            }
            else
            {
                gvRecentTxns.DataSource = dt;
            }
            gvRecentTxns.DataBind();
            pnlRecentTxns.Visible = true;
        }
    }
}
