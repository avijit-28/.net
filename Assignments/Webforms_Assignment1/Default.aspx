<%@ Page Title="VaultPulse Core Banking Portal" Language="C#" MasterPageFile="~/Site.Master" AutoEventWireup="true" CodeBehind="Default.aspx.cs" Inherits="Webforms_Assignment1._Default" %>

<asp:Content ID="BodyContent" ContentPlaceHolderID="MainContent" runat="server">
    <div class="py-2">

        <!-- Optional Unauthorized / Status Alert -->
        <asp:Panel ID="pnlNotice" runat="server" Visible="false" CssClass="alert alert-warning d-flex align-items-center justify-content-between shadow-sm mb-4" role="alert">
            <div>
                <i class="bi bi-exclamation-triangle-fill me-2"></i>
                <asp:Label ID="lblNotice" runat="server" />
            </div>
            <a runat="server" href="~/Dashboard.aspx" class="btn btn-sm btn-outline-dark ms-3">Return to Dashboard</a>
        </asp:Panel>

        <!-- Hero Overview Banner -->
        <div class="vp-hero-banner mb-4">
            <div class="row align-items-center g-4">
                <div class="col-lg-8">
                    <div class="d-inline-flex align-items-center gap-2 px-3 py-1 rounded-pill mb-3" style="background: rgba(255,255,255,0.14); font-size:0.8rem; font-weight:600;">
                        <i class="bi bi-shield-lock-fill text-info"></i>
                        <span>Enterprise Retail Banking &amp; Double-Entry Ledger</span>
                    </div>
                    <h2 class="fw-bold mb-2">Welcome to VaultPulse Core Banking Operations</h2>
                    <p class="mb-0 opacity-75" style="max-width: 680px;">
                        A secure, role-based banking platform featuring maker-checker transaction approvals, idempotent double-entry ledger posting, TOTP multi-factor authentication, and immutable audit trails.
                    </p>
                </div>
                <div class="col-lg-4 text-lg-end">
                    <asp:PlaceHolder ID="phHeroAnon" runat="server" Visible="true">
                        <div class="d-flex flex-wrap gap-2 justify-content-lg-end">
                            <a runat="server" href="~/Login.aspx" class="btn btn-light fw-bold px-4 py-2 text-primary">
                                <i class="bi bi-box-arrow-in-right me-1"></i>Sign In
                            </a>
                            <a runat="server" href="~/Register.aspx" class="btn btn-outline-light fw-semibold px-4 py-2">
                                <i class="bi bi-person-plus me-1"></i>Register
                            </a>
                        </div>
                        <div class="small mt-2 opacity-75">Sign in to access branch teller &amp; ledger modules</div>
                    </asp:PlaceHolder>

                    <asp:PlaceHolder ID="phHeroAuth" runat="server" Visible="false">
                        <div class="d-flex flex-column align-items-lg-end gap-2">
                            <div class="small opacity-75">
                                Signed in as <strong><asp:Label ID="lblHeroUser" runat="server" /></strong>
                            </div>
                            <a runat="server" href="~/Dashboard.aspx" class="btn btn-light fw-bold px-4 py-2 text-primary">
                                <i class="bi bi-speedometer2 me-1"></i>Go to My Dashboard
                            </a>
                        </div>
                    </asp:PlaceHolder>
                </div>
            </div>
        </div>

        <!-- Module Directory Header -->
        <div class="d-flex flex-wrap justify-content-between align-items-center mb-3">
            <div>
                <h5 class="fw-bold text-dark mb-1">Core Banking Modules</h5>
                <p class="text-muted small mb-0">Select any module below to open it. Unauthenticated requests will prompt you to sign in first.</p>
            </div>
            <span class="badge bg-white text-dark border px-3 py-2 font-mono">
                <i class="bi bi-lock-fill text-primary me-1"></i>
                <asp:Label ID="lblAuthBadge" runat="server" Text="Guest Session" />
            </span>
        </div>

        <!-- Clickable Module Cards -->
        <div class="row g-4">
            <!-- 1. Teller Counter -->
            <div class="col-md-6 col-xl-4">
                <asp:LinkButton ID="lnkTellerCounter" runat="server" CssClass="vp-module-card" CommandArgument="~/TellerConsole.aspx" OnClick="ModuleCard_Click">
                    <div>
                        <div class="d-flex justify-content-between align-items-start">
                            <div class="vp-module-icon vp-icon-blue">
                                <i class="bi bi-cash-coin"></i>
                            </div>
                            <span class="badge bg-primary-subtle text-primary border border-primary-subtle">Front Office</span>
                        </div>
                        <h5 class="fw-bold text-dark mb-2">Teller Counter</h5>
                        <p class="text-muted small mb-3">
                            Process branch cash deposits, withdrawals, and real-time balance checks with daily limit enforcement and idempotency protection.
                        </p>
                    </div>
                    <div class="d-flex align-items-center justify-content-between pt-2 border-top small fw-semibold text-primary">
                        <span>Open Teller Counter</span>
                        <i class="bi bi-arrow-right"></i>
                    </div>
                </asp:LinkButton>
            </div>

            <!-- 2. Accounts -->
            <div class="col-md-6 col-xl-4">
                <asp:LinkButton ID="lnkAccounts" runat="server" CssClass="vp-module-card" CommandArgument="~/Accounts.aspx" OnClick="ModuleCard_Click">
                    <div>
                        <div class="d-flex justify-content-between align-items-start">
                            <div class="vp-module-icon vp-icon-teal">
                                <i class="bi bi-bank"></i>
                            </div>
                            <span class="badge bg-success-subtle text-success border border-success-subtle">Directory &amp; Recon</span>
                        </div>
                        <h5 class="fw-bold text-dark mb-2">Accounts</h5>
                        <p class="text-muted small mb-3">
                            View branch customer accounts, manage account freeze/unfreeze controls, and verify account balances against double-entry ledger sums.
                        </p>
                    </div>
                    <div class="d-flex align-items-center justify-content-between pt-2 border-top small fw-semibold text-primary">
                        <span>Open Accounts Directory</span>
                        <i class="bi bi-arrow-right"></i>
                    </div>
                </asp:LinkButton>
            </div>

            <!-- 3. Fund Transfer -->
            <div class="col-md-6 col-xl-4">
                <asp:LinkButton ID="lnkFundTransfer" runat="server" CssClass="vp-module-card" CommandArgument="~/TellerConsole.aspx?mode=Transfer" OnClick="ModuleCard_Click">
                    <div>
                        <div class="d-flex justify-content-between align-items-start">
                            <div class="vp-module-icon vp-icon-emerald">
                                <i class="bi bi-arrow-left-right"></i>
                            </div>
                            <span class="badge bg-info-subtle text-info-emphasis border border-info-subtle">ACID Ledger</span>
                        </div>
                        <h5 class="fw-bold text-dark mb-2">Fund Transfer</h5>
                        <p class="text-muted small mb-3">
                            Execute intra-bank transfers with balanced debit/credit ledger entries, self-transfer prevention, and automatic high-value risk flagging.
                        </p>
                    </div>
                    <div class="d-flex align-items-center justify-content-between pt-2 border-top small fw-semibold text-primary">
                        <span>Initiate Fund Transfer</span>
                        <i class="bi bi-arrow-right"></i>
                    </div>
                </asp:LinkButton>
            </div>

            <!-- 4. Approvals Queue -->
            <div class="col-md-6 col-xl-4">
                <asp:LinkButton ID="lnkApprovals" runat="server" CssClass="vp-module-card" CommandArgument="~/Approvals.aspx" OnClick="ModuleCard_Click">
                    <div>
                        <div class="d-flex justify-content-between align-items-start">
                            <div class="vp-module-icon vp-icon-amber">
                                <i class="bi bi-check2-square"></i>
                            </div>
                            <span class="badge bg-warning-subtle text-warning-emphasis border border-warning-subtle">Maker-Checker</span>
                        </div>
                        <h5 class="fw-bold text-dark mb-2">Approvals Queue</h5>
                        <p class="text-muted small mb-3">
                            Review flagged high-value transactions, enforce strict maker-checker separation of duties, and approve or reject with audit reasons.
                        </p>
                    </div>
                    <div class="d-flex align-items-center justify-content-between pt-2 border-top small fw-semibold text-primary">
                        <span>Open Approvals Queue</span>
                        <i class="bi bi-arrow-right"></i>
                    </div>
                </asp:LinkButton>
            </div>

            <!-- 5. Audit Logs -->
            <div class="col-md-6 col-xl-4">
                <asp:LinkButton ID="lnkAuditLogs" runat="server" CssClass="vp-module-card" CommandArgument="~/AuditLogs.aspx" OnClick="ModuleCard_Click">
                    <div>
                        <div class="d-flex justify-content-between align-items-start">
                            <div class="vp-module-icon vp-icon-navy">
                                <i class="bi bi-journal-text"></i>
                            </div>
                            <span class="badge bg-secondary-subtle text-secondary border border-secondary-subtle">Compliance</span>
                        </div>
                        <h5 class="fw-bold text-dark mb-2">Audit Logs</h5>
                        <p class="text-muted small mb-3">
                            Inspect immutable security and ledger audit events filtered by actor, action code, outcome, and correlation ID.
                        </p>
                    </div>
                    <div class="d-flex align-items-center justify-content-between pt-2 border-top small fw-semibold text-primary">
                        <span>View Audit Logs</span>
                        <i class="bi bi-arrow-right"></i>
                    </div>
                </asp:LinkButton>
            </div>

            <!-- 6. Security & MFA -->
            <div class="col-md-6 col-xl-4">
                <asp:LinkButton ID="lnkSecurityMfa" runat="server" CssClass="vp-module-card" CommandArgument="~/Security.aspx" OnClick="ModuleCard_Click">
                    <div>
                        <div class="d-flex justify-content-between align-items-start">
                            <div class="vp-module-icon vp-icon-rose">
                                <i class="bi bi-shield-lock"></i>
                            </div>
                            <span class="badge bg-danger-subtle text-danger border border-danger-subtle">TOTP &amp; Recovery</span>
                        </div>
                        <h5 class="fw-bold text-dark mb-2">Security &amp; MFA</h5>
                        <p class="text-muted small mb-3">
                            Enroll TOTP authenticator apps, manage one-time recovery codes, and review recent account authentication activity.
                        </p>
                    </div>
                    <div class="d-flex align-items-center justify-content-between pt-2 border-top small fw-semibold text-primary">
                        <span>Manage Security &amp; MFA</span>
                        <i class="bi bi-arrow-right"></i>
                    </div>
                </asp:LinkButton>
            </div>
        </div>
    </div>
</asp:Content>
