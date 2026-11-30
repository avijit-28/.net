<%@ Page Title="Operations Dashboard" Language="C#" MasterPageFile="~/Site.Master" AutoEventWireup="true" CodeBehind="Dashboard.aspx.cs" Inherits="Webforms_Assignment1.Dashboard" %>

<asp:Content ID="BodyContent" ContentPlaceHolderID="MainContent" runat="server">
    <div class="py-2">
        <!-- Header -->
        <div class="d-flex flex-wrap justify-content-between align-items-center mb-4 pb-3 border-bottom">
            <div>
                <h4 class="fw-bold text-dark mb-1">
                    <i class="bi bi-speedometer2 me-2 text-primary"></i>Operations Dashboard
                </h4>
                <p class="text-muted small mb-0">
                    Welcome back, <strong><asp:Label ID="lblUserDisplay" runat="server" /></strong>
                    &bull; Role: <span class="badge bg-primary-subtle text-primary border border-primary-subtle"><asp:Label ID="lblRoleDisplay" runat="server" /></span>
                    &bull; Branch: <span class="badge bg-light text-dark border font-mono"><asp:Label ID="lblBranchDisplay" runat="server" /></span>
                </p>
            </div>
            <div class="d-flex gap-2 mt-2 mt-md-0">
                <span class="badge bg-white text-dark border px-3 py-2 shadow-sm font-mono">
                    <i class="bi bi-calendar3 me-1 text-primary"></i><%: DateTime.Now.ToString("dd MMM yyyy") %>
                </span>
            </div>
        </div>

        <asp:Panel ID="pnlAlert" runat="server" Visible="false" CssClass="alert alert-warning d-flex align-items-center gap-2 mb-4">
            <i class="bi bi-exclamation-triangle-fill"></i>
            <asp:Label ID="lblAlertMessage" runat="server" />
        </asp:Panel>

        <!-- Role-Specific KPI Cards -->
        <div class="row g-3 mb-4">
            <asp:Panel ID="pnlKpiBranch" runat="server" Visible="false" CssClass="col-12">
                <div class="row g-3">
                    <div class="col-sm-6 col-xl-3">
                        <div class="vp-kpi-card vp-kpi-deposit d-flex justify-content-between align-items-center p-3 bg-white rounded-3 border shadow-sm">
                            <div>
                                <div class="vp-kpi-title text-success small fw-semibold text-uppercase">Total Ledger Credits</div>
                                <div class="vp-kpi-value text-success font-mono fs-4 fw-bold">
                                    &#8377;<asp:Label ID="lblTotalCredits" runat="server" Text="0.00" />
                                </div>
                                <small class="text-muted">Posted: <asp:Label ID="lblPostedCount" runat="server" Text="0" /> txns</small>
                            </div>
                            <div class="vp-kpi-icon-wrapper text-success fs-2">
                                <i class="bi bi-arrow-down-left-circle"></i>
                            </div>
                        </div>
                    </div>

                    <div class="col-sm-6 col-xl-3">
                        <div class="vp-kpi-card vp-kpi-withdrawal d-flex justify-content-between align-items-center p-3 bg-white rounded-3 border shadow-sm">
                            <div>
                                <div class="vp-kpi-title text-primary small fw-semibold text-uppercase">Total Ledger Debits</div>
                                <div class="vp-kpi-value text-primary font-mono fs-4 fw-bold">
                                    &#8377;<asp:Label ID="lblTotalDebits" runat="server" Text="0.00" />
                                </div>
                                <small class="text-muted">Status: <asp:Label ID="lblBalanceState" runat="server" Text="Balanced" /></small>
                            </div>
                            <div class="vp-kpi-icon-wrapper text-primary fs-2">
                                <i class="bi bi-arrow-up-right-circle"></i>
                            </div>
                        </div>
                    </div>

                    <div class="col-sm-6 col-xl-3">
                        <div class="vp-kpi-card vp-kpi-flagged d-flex justify-content-between align-items-center p-3 bg-white rounded-3 border shadow-sm">
                            <div>
                                <div class="vp-kpi-title text-warning small fw-semibold text-uppercase">Pending Approvals</div>
                                <div class="vp-kpi-value text-warning font-mono fs-4 fw-bold">
                                    <asp:Label ID="lblPendingApprovals" runat="server" Text="0" />
                                </div>
                                <small class="text-muted">Maker-Checker Queue</small>
                            </div>
                            <div class="vp-kpi-icon-wrapper text-warning fs-2">
                                <i class="bi bi-shield-exclamation"></i>
                            </div>
                        </div>
                    </div>

                    <div class="col-sm-6 col-xl-3">
                        <div class="vp-kpi-card vp-kpi-accounts d-flex justify-content-between align-items-center p-3 bg-white rounded-3 border shadow-sm">
                            <div>
                                <div class="vp-kpi-title text-info small fw-semibold text-uppercase">Active Accounts</div>
                                <div class="vp-kpi-value text-dark font-mono fs-4 fw-bold">
                                    <asp:Label ID="lblActiveAccounts" runat="server" Text="0" />
                                </div>
                                <small class="text-muted">Branch Portfolio</small>
                            </div>
                            <div class="vp-kpi-icon-wrapper text-info fs-2">
                                <i class="bi bi-bank"></i>
                            </div>
                        </div>
                    </div>
                </div>
            </asp:Panel>

            <asp:Panel ID="pnlKpiPersonal" runat="server" Visible="false" CssClass="col-12">
                <div class="row g-3">
                    <div class="col-sm-6 col-xl-4">
                        <div class="p-3 bg-white rounded-3 border shadow-sm d-flex justify-content-between align-items-center">
                            <div>
                                <div class="text-muted small fw-semibold text-uppercase">My Active Accounts</div>
                                <div class="fs-4 fw-bold font-mono text-dark"><asp:Label ID="lblMyAccountsCount" runat="server" Text="0" /></div>
                            </div>
                            <i class="bi bi-wallet2 fs-2 text-primary"></i>
                        </div>
                    </div>
                    <div class="col-sm-6 col-xl-4">
                        <div class="p-3 bg-white rounded-3 border shadow-sm d-flex justify-content-between align-items-center">
                            <div>
                                <div class="text-muted small fw-semibold text-uppercase">Total Available Balance</div>
                                <div class="fs-4 fw-bold font-mono text-success">&#8377;<asp:Label ID="lblMyTotalBalance" runat="server" Text="0.00" /></div>
                            </div>
                            <i class="bi bi-cash-stack fs-2 text-success"></i>
                        </div>
                    </div>
                    <div class="col-sm-6 col-xl-4">
                        <div class="p-3 bg-white rounded-3 border shadow-sm d-flex justify-content-between align-items-center">
                            <div>
                                <div class="text-muted small fw-semibold text-uppercase">Security Status</div>
                                <div class="fs-6 fw-bold text-dark"><asp:Label ID="lblMfaStatusBadge" runat="server" Text="Active Session" /></div>
                            </div>
                            <i class="bi bi-shield-lock fs-2 text-info"></i>
                        </div>
                    </div>
                </div>
            </asp:Panel>
        </div>

        <!-- Quick Actions (Permission-Filtered) -->
        <div class="card border-0 shadow-sm rounded-3 mb-4">
            <div class="card-header bg-white py-3 border-bottom">
                <h6 class="mb-0 fw-bold text-dark"><i class="bi bi-grid-1x2 me-2 text-primary"></i>Authorized Modules</h6>
            </div>
            <div class="card-body">
                <div class="row g-3">
                    <asp:Panel ID="pnlModCustomerPortal" runat="server" Visible="false" CssClass="col-sm-6 col-lg-4">
                        <a href="CustomerPortal.aspx" class="btn btn-outline-primary w-100 text-start p-3 h-100 d-flex align-items-center gap-3">
                            <i class="bi bi-wallet2 fs-3"></i>
                            <div>
                                <div class="fw-bold">Self-Service Portal</div>
                                <small class="text-muted">My accounts, balances &amp; fund transfers</small>
                            </div>
                        </a>
                    </asp:Panel>
                    <asp:Panel ID="pnlModTeller" runat="server" Visible="false" CssClass="col-sm-6 col-lg-4">
                        <a href="TellerConsole.aspx" class="btn btn-outline-primary w-100 text-start p-3 h-100 d-flex align-items-center gap-3">
                            <i class="bi bi-cash-coin fs-3"></i>
                            <div>
                                <div class="fw-bold">Teller Console</div>
                                <small class="text-muted">Deposits, withdrawals, transfers &amp; ledger</small>
                            </div>
                        </a>
                    </asp:Panel>
                    <asp:Panel ID="pnlModAccounts" runat="server" Visible="false" CssClass="col-sm-6 col-lg-4">
                        <a href="Accounts.aspx" class="btn btn-outline-secondary w-100 text-start p-3 h-100 d-flex align-items-center gap-3">
                            <i class="bi bi-journal-bookmark fs-3"></i>
                            <div>
                                <div class="fw-bold">Accounts &amp; Reconciliation</div>
                                <small class="text-muted">Branch directory, freeze/unfreeze &amp; balance check</small>
                            </div>
                        </a>
                    </asp:Panel>
                    <asp:Panel ID="pnlModApprovals" runat="server" Visible="false" CssClass="col-sm-6 col-lg-4">
                        <a href="Approvals.aspx" class="btn btn-outline-warning text-dark w-100 text-start p-3 h-100 d-flex align-items-center gap-3">
                            <i class="bi bi-check2-square fs-3 text-warning"></i>
                            <div>
                                <div class="fw-bold">Approvals Queue</div>
                                <small class="text-muted">Maker-checker high-value review</small>
                            </div>
                        </a>
                    </asp:Panel>
                    <asp:Panel ID="pnlModAudit" runat="server" Visible="false" CssClass="col-sm-6 col-lg-4">
                        <a href="AuditLogs.aspx" class="btn btn-outline-info text-dark w-100 text-start p-3 h-100 d-flex align-items-center gap-3">
                            <i class="bi bi-clipboard-data fs-3 text-info"></i>
                            <div>
                                <div class="fw-bold">Audit Logs</div>
                                <small class="text-muted">Immutable security &amp; ledger event trail</small>
                            </div>
                        </a>
                    </asp:Panel>
                    <asp:Panel ID="pnlModUsers" runat="server" Visible="false" CssClass="col-sm-6 col-lg-4">
                        <a href="UsersRoles.aspx" class="btn btn-outline-dark w-100 text-start p-3 h-100 d-flex align-items-center gap-3">
                            <i class="bi bi-people-fill fs-3"></i>
                            <div>
                                <div class="fw-bold">Users &amp; Roles</div>
                                <small class="text-muted">RBAC assignments &amp; account status</small>
                            </div>
                        </a>
                    </asp:Panel>
                    <div class="col-sm-6 col-lg-4">
                        <a href="Security.aspx" class="btn btn-outline-success w-100 text-start p-3 h-100 d-flex align-items-center gap-3">
                            <i class="bi bi-shield-lock fs-3"></i>
                            <div>
                                <div class="fw-bold">Security &amp; MFA</div>
                                <small class="text-muted">Authenticator setup &amp; recovery codes</small>
                            </div>
                        </a>
                    </div>
                </div>
            </div>
        </div>

        <!-- Recent Activity -->
        <div class="row g-4">
            <asp:Panel ID="pnlRecentTxns" runat="server" Visible="false" CssClass="col-lg-7">
                <div class="card border-0 shadow-sm rounded-3 h-100">
                    <div class="card-header bg-white py-3 d-flex justify-content-between align-items-center">
                        <h6 class="mb-0 fw-bold text-dark"><i class="bi bi-arrow-left-right me-2 text-primary"></i>Recent Ledger Activity</h6>
                        <asp:HyperLink ID="lnkRecentTxnsViewAll" runat="server" NavigateUrl="~/TellerConsole.aspx" CssClass="btn btn-sm btn-link text-decoration-none">View All</asp:HyperLink>
                    </div>
                    <div class="card-body p-0">
                        <div class="table-responsive">
                            <asp:GridView ID="gvRecentTxns" runat="server" AutoGenerateColumns="false"
                                CssClass="table table-hover table-sm align-middle mb-0" GridLines="None"
                                EmptyDataText="No recent transactions found.">
                                <Columns>
                                    <asp:BoundField DataField="ReferenceNo" HeaderText="Reference" ItemStyle-CssClass="font-mono small fw-semibold" />
                                    <asp:BoundField DataField="TxnType" HeaderText="Type" />
                                    <asp:BoundField DataField="SourceAccountNumber" HeaderText="Source" ItemStyle-CssClass="font-mono small" />
                                    <asp:BoundField DataField="Amount" HeaderText="Amount (&#8377;)" DataFormatString="{0:N2}" ItemStyle-CssClass="font-mono text-end fw-semibold" HeaderStyle-CssClass="text-end" />
                                    <asp:BoundField DataField="TransactionStatus" HeaderText="Status" />
                                </Columns>
                            </asp:GridView>
                        </div>
                    </div>
                </div>
            </asp:Panel>

            <div class="col-lg-5">
                <div class="card border-0 shadow-sm rounded-3 h-100">
                    <div class="card-header bg-white py-3 d-flex justify-content-between align-items-center">
                        <h6 class="mb-0 fw-bold text-dark"><i class="bi bi-activity me-2 text-success"></i>Recent Security Events</h6>
                        <a href="Security.aspx" class="btn btn-sm btn-link text-decoration-none">Security Center</a>
                    </div>
                    <div class="card-body p-0">
                        <div class="table-responsive">
                            <asp:GridView ID="gvRecentSecurity" runat="server" AutoGenerateColumns="false"
                                CssClass="table table-hover table-sm align-middle mb-0" GridLines="None"
                                EmptyDataText="No security events recorded.">
                                <Columns>
                                    <asp:BoundField DataField="OccurredAtUtc" HeaderText="UTC Time" DataFormatString="{0:MM-dd HH:mm}" ItemStyle-CssClass="font-mono small" />
                                    <asp:BoundField DataField="ActionCode" HeaderText="Action" ItemStyle-CssClass="small fw-semibold" />
                                    <asp:BoundField DataField="Outcome" HeaderText="Outcome" ItemStyle-CssClass="small" />
                                </Columns>
                            </asp:GridView>
                        </div>
                    </div>
                </div>
            </div>
        </div>
    </div>
</asp:Content>
