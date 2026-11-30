<%@ Page Title="Accounts & Reconciliation" Language="C#" MasterPageFile="~/Site.Master" AutoEventWireup="true" CodeBehind="Accounts.aspx.cs" Inherits="Webforms_Assignment1.Accounts" %>

<asp:Content ID="BodyContent" ContentPlaceHolderID="MainContent" runat="server">
    <div class="py-2">
        <div class="d-flex flex-wrap justify-content-between align-items-center mb-3 pb-2 border-bottom">
            <div>
                <h4 class="fw-bold mb-1 text-dark">
                    <i class="bi bi-journal-bookmark me-2 text-primary"></i>Accounts Directory &amp; Ledger Reconciliation
                </h4>
                <p class="text-muted small mb-0">Inspect branch accounts, manage account freeze/unfreeze lifecycle, and verify double-entry ledger balance.</p>
            </div>
            <div>
                <span class="badge bg-white text-dark border px-3 py-2 shadow-sm font-mono">
                    Branch Scope: <asp:Label ID="lblBranchScope" runat="server" Text="DEL-01" />
                </span>
            </div>
        </div>

        <asp:Panel ID="pnlAlert" runat="server" Visible="false" CssClass="alert mb-3">
            <asp:Label ID="lblAlert" runat="server" />
        </asp:Panel>

        <!-- Reconciliation Report -->
        <asp:Panel ID="pnlReconciliation" runat="server" Visible="false" CssClass="card border-0 shadow-sm rounded-3 mb-4">
            <div class="card-header bg-white py-3 border-bottom d-flex justify-content-between align-items-center">
                <h6 class="mb-0 fw-bold text-dark"><i class="bi bi-check2-all me-2 text-success"></i>Double-Entry Reconciliation Report</h6>
                <asp:Label ID="lblBalanceBadge" runat="server" CssClass="badge bg-success" Text="BALANCED" />
            </div>
            <div class="card-body">
                <div class="row g-3 text-center">
                    <div class="col-6 col-md-2">
                        <div class="p-2 rounded bg-light border">
                            <div class="small text-muted">Total Debits</div>
                            <div class="fw-bold font-mono text-primary">&#8377;<asp:Label ID="lblRecDebits" runat="server" Text="0.00" /></div>
                        </div>
                    </div>
                    <div class="col-6 col-md-2">
                        <div class="p-2 rounded bg-light border">
                            <div class="small text-muted">Total Credits</div>
                            <div class="fw-bold font-mono text-success">&#8377;<asp:Label ID="lblRecCredits" runat="server" Text="0.00" /></div>
                        </div>
                    </div>
                    <div class="col-6 col-md-2">
                        <div class="p-2 rounded bg-light border">
                            <div class="small text-muted">Net Imbalance</div>
                            <div class="fw-bold font-mono"><asp:Label ID="lblRecImbalance" runat="server" Text="0.00" /></div>
                        </div>
                    </div>
                    <div class="col-6 col-md-2">
                        <div class="p-2 rounded bg-light border">
                            <div class="small text-muted">Account Balances Sum</div>
                            <div class="fw-bold font-mono text-dark">&#8377;<asp:Label ID="lblTotalAccountBalances" runat="server" Text="0.00" /></div>
                        </div>
                    </div>
                    <div class="col-6 col-md-2">
                        <div class="p-2 rounded bg-light border">
                            <div class="small text-muted">Posted Txns</div>
                            <div class="fw-bold font-mono"><asp:Label ID="lblRecPosted" runat="server" Text="0" /></div>
                        </div>
                    </div>
                    <div class="col-6 col-md-2">
                        <div class="p-2 rounded bg-light border">
                            <div class="small text-muted">Active Accounts</div>
                            <div class="fw-bold font-mono"><asp:Label ID="lblRecActiveAccs" runat="server" Text="0" /></div>
                        </div>
                    </div>
                </div>
            </div>
        </asp:Panel>

        <!-- Freeze / Unfreeze Confirmation Modal Panel -->
        <asp:Panel ID="pnlStatusModal" runat="server" Visible="false" CssClass="modal d-block" style="background: rgba(0,0,0,0.45);">
            <div class="modal-dialog modal-dialog-centered">
                <div class="modal-content border-0 shadow">
                    <div class="modal-header bg-dark text-white">
                        <h6 class="modal-title fw-bold">
                            <i class="bi bi-shield-exclamation text-warning me-2"></i>Confirm Account Status Change
                        </h6>
                        <asp:Button ID="btnCloseModal" runat="server" CssClass="btn-close btn-close-white" OnClick="btnCancelModal_Click" CausesValidation="false" />
                    </div>
                    <div class="modal-body">
                        <asp:HiddenField ID="hfModalAccountId" runat="server" />
                        <asp:HiddenField ID="hfModalNewStatus" runat="server" />
                        <p class="mb-2">
                            You are about to change account <strong class="font-mono"><asp:Label ID="lblModalAccountNo" runat="server" /></strong>
                            to status <span class="badge bg-warning text-dark"><asp:Label ID="lblModalNewStatus" runat="server" /></span>.
                        </p>
                        <div class="mb-2">
                            <label class="form-label small fw-semibold">Mandatory Reason</label>
                            <asp:TextBox ID="txtStatusReason" runat="server" CssClass="form-control" MaxLength="200" placeholder="Enter audit reason for freeze/unfreeze..." />
                        </div>
                    </div>
                    <div class="modal-footer">
                        <asp:Button ID="btnCancelModal" runat="server" Text="Cancel" CssClass="btn btn-outline-secondary btn-sm" OnClick="btnCancelModal_Click" CausesValidation="false" />
                        <asp:Button ID="btnConfirmStatusChange" runat="server" Text="Confirm Change" CssClass="btn btn-danger btn-sm" OnClick="btnConfirmStatusChange_Click" CausesValidation="false" />
                    </div>
                </div>
            </div>
        </asp:Panel>

        <!-- Accounts Grid -->
        <div class="card border-0 shadow-sm rounded-3">
            <div class="card-header bg-white py-3 border-bottom d-flex flex-wrap justify-content-between align-items-center gap-2">
                <h6 class="mb-0 fw-bold text-dark"><i class="bi bi-table me-2 text-primary"></i>Branch Accounts</h6>
                <div class="d-flex gap-2 align-items-center">
                    <asp:TextBox ID="txtSearchAccount" runat="server" CssClass="form-control form-control-sm" placeholder="Search account or customer..." />
                    <asp:Button ID="btnSearch" runat="server" Text="Filter" CssClass="btn btn-sm btn-primary" OnClick="btnSearch_Click" CausesValidation="false" />
                    <asp:Button ID="btnClearSearch" runat="server" Text="Reset" CssClass="btn btn-sm btn-outline-secondary" OnClick="btnClearSearch_Click" CausesValidation="false" />
                </div>
            </div>
            <div class="card-body p-0">
                <div class="table-responsive">
                    <asp:GridView ID="gvAccounts" runat="server" AutoGenerateColumns="false"
                        AllowPaging="true" PageSize="15"
                        CssClass="table table-hover align-middle mb-0" GridLines="None"
                        OnPageIndexChanging="gvAccounts_PageIndexChanging"
                        OnRowCommand="gvAccounts_RowCommand"
                        EmptyDataText="No accounts found for your branch scope.">
                        <Columns>
                            <asp:BoundField DataField="AccountNumber" HeaderText="Account No" ItemStyle-CssClass="font-mono fw-semibold" />
                            <asp:BoundField DataField="CustomerName" HeaderText="Customer" />
                            <asp:BoundField DataField="PANNumber" HeaderText="PAN" ItemStyle-CssClass="font-mono small" />
                            <asp:BoundField DataField="AccountType" HeaderText="Type" />
                            <asp:BoundField DataField="BranchCode" HeaderText="Branch" ItemStyle-CssClass="font-mono small" />
                            <asp:BoundField DataField="Balance" HeaderText="Ledger Balance (&#8377;)" DataFormatString="{0:N2}" ItemStyle-CssClass="font-mono text-end fw-semibold" HeaderStyle-CssClass="text-end" />
                            <asp:BoundField DataField="AvailableBalance" HeaderText="Available (&#8377;)" DataFormatString="{0:N2}" ItemStyle-CssClass="font-mono text-end" HeaderStyle-CssClass="text-end" />
                            <asp:TemplateField HeaderText="Status">
                                <ItemTemplate>
                                    <span class='<%# Eval("AccountStatus").ToString() == "Active" ? "badge bg-success-subtle text-success border border-success-subtle" : "badge bg-danger-subtle text-danger border border-danger-subtle" %>'>
                                        <%# Eval("AccountStatus") %>
                                    </span>
                                </ItemTemplate>
                            </asp:TemplateField>
                            <asp:TemplateField HeaderText="Lifecycle Action" ItemStyle-CssClass="text-end">
                                <ItemTemplate>
                                    <asp:LinkButton ID="lnkFreeze" runat="server" CommandName="PromptFreeze"
                                        CommandArgument='<%# Eval("AccountId") + "|" + Eval("AccountNumber") %>'
                                        CssClass="btn btn-sm btn-outline-danger py-0 px-2"
                                        Visible='<%# CanFreeze(Eval("AccountStatus")) %>'
                                        CausesValidation="false">
                                        Freeze
                                    </asp:LinkButton>
                                    <asp:LinkButton ID="lnkUnfreeze" runat="server" CommandName="PromptUnfreeze"
                                        CommandArgument='<%# Eval("AccountId") + "|" + Eval("AccountNumber") %>'
                                        CssClass="btn btn-sm btn-outline-success py-0 px-2"
                                        Visible='<%# CanUnfreeze(Eval("AccountStatus")) %>'
                                        CausesValidation="false">
                                        Unfreeze
                                    </asp:LinkButton>
                                </ItemTemplate>
                            </asp:TemplateField>
                        </Columns>
                    </asp:GridView>
                </div>
            </div>
        </div>
    </div>
</asp:Content>
