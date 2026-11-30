<%@ Page Title="Teller Console & Double-Entry Ledger" Language="C#" MasterPageFile="~/Site.Master" AutoEventWireup="true" CodeBehind="TellerConsole.aspx.cs" Inherits="Webforms_Assignment1.TellerConsole" %>

<asp:Content ID="BodyContent" ContentPlaceHolderID="MainContent" runat="server">
    <div class="py-2">
        <!-- Header -->
        <div class="d-flex flex-wrap justify-content-between align-items-center mb-3 pb-2 border-bottom">
            <div>
                <h4 class="fw-bold mb-1 text-dark">
                    <i class="bi bi-cash-coin me-2 text-primary"></i>Teller Console &amp; Double-Entry Ledger
                </h4>
                <p class="text-muted small mb-0">Idempotent deposits, withdrawals, intra-bank transfers, and real-time double-entry ledger monitoring.</p>
            </div>
            <div class="d-flex gap-2 mt-2 mt-md-0">
                <span class="badge bg-white text-dark border px-3 py-2 shadow-sm font-mono">
                    Branch: <asp:Label ID="lblCurrentBranch" runat="server" Text="DEL-01" />
                </span>
            </div>
        </div>

        <!-- ZONE 1: upSummary (Conditional UpdatePanel) -->
        <asp:UpdatePanel ID="upSummary" runat="server" UpdateMode="Conditional">
            <ContentTemplate>
                <div class="row g-3 mb-4">
                    <div class="col-sm-6 col-xl-3">
                        <div class="vp-kpi-card vp-kpi-deposit p-3 bg-white rounded-3 border shadow-sm d-flex justify-content-between align-items-center">
                            <div>
                                <div class="text-success small fw-semibold text-uppercase">Total Credits</div>
                                <div class="fs-5 fw-bold font-mono text-success">&#8377;<asp:Label ID="lblTotalCredits" runat="server" Text="0.00" /></div>
                                <small class="text-muted">Posted: <asp:Label ID="lblPostedCount" runat="server" Text="0" /></small>
                            </div>
                            <i class="bi bi-box-arrow-in-down-left fs-2 text-success"></i>
                        </div>
                    </div>
                    <div class="col-sm-6 col-xl-3">
                        <div class="vp-kpi-card vp-kpi-withdrawal p-3 bg-white rounded-3 border shadow-sm d-flex justify-content-between align-items-center">
                            <div>
                                <div class="text-primary small fw-semibold text-uppercase">Total Debits</div>
                                <div class="fs-5 fw-bold font-mono text-primary">&#8377;<asp:Label ID="lblTotalDebits" runat="server" Text="0.00" /></div>
                                <small class="text-muted"><asp:Label ID="lblNetImbalance" runat="server" Text="Balanced" /></small>
                            </div>
                            <i class="bi bi-box-arrow-up-right fs-2 text-primary"></i>
                        </div>
                    </div>
                    <div class="col-sm-6 col-xl-3">
                        <div class="vp-kpi-card vp-kpi-flagged p-3 bg-white rounded-3 border shadow-sm d-flex justify-content-between align-items-center">
                            <div>
                                <div class="text-warning small fw-semibold text-uppercase">Pending Approvals</div>
                                <div class="fs-5 fw-bold font-mono text-warning"><asp:Label ID="lblPendingCount" runat="server" Text="0" /></div>
                                <small class="text-muted">Maker-Checker Queue</small>
                            </div>
                            <i class="bi bi-shield-exclamation fs-2 text-warning"></i>
                        </div>
                    </div>
                    <div class="col-sm-6 col-xl-3">
                        <div class="vp-kpi-card vp-kpi-accounts p-3 bg-white rounded-3 border shadow-sm d-flex justify-content-between align-items-center">
                            <div>
                                <div class="text-info small fw-semibold text-uppercase">Active Accounts</div>
                                <div class="fs-5 fw-bold font-mono text-dark"><asp:Label ID="lblActiveAccounts" runat="server" Text="0" /></div>
                                <small class="text-muted">Operational Portfolio</small>
                            </div>
                            <i class="bi bi-bank fs-2 text-info"></i>
                        </div>
                    </div>
                </div>
            </ContentTemplate>
        </asp:UpdatePanel>

        <div class="row g-4">
            <!-- ZONE 2: upTransactionForm (Conditional UpdatePanel) -->
            <div class="col-lg-5">
                <asp:UpdatePanel ID="upTransactionForm" runat="server" UpdateMode="Conditional">
                    <ContentTemplate>
                        <div class="card border-0 shadow-sm rounded-3">
                            <div class="card-header bg-white py-3 border-bottom d-flex justify-content-between align-items-center">
                                <h6 class="mb-0 fw-bold text-dark"><i class="bi bi-pencil-square me-2 text-primary"></i>Post Transaction</h6>
                                <span class="badge bg-light text-muted border font-mono small">Idempotent</span>
                            </div>
                            <div class="card-body">
                                <asp:Panel ID="pnlFormAlert" runat="server" Visible="false" CssClass="alert mb-3">
                                    <asp:Label ID="lblFormAlert" runat="server" />
                                </asp:Panel>

                                <asp:Panel ID="pnlNoInitiatePerm" runat="server" Visible="false" CssClass="alert alert-info small mb-0">
                                    <i class="bi bi-info-circle me-1"></i>Your role has read-only ledger access. Transaction initiation is disabled.
                                </asp:Panel>

                                <asp:Panel ID="pnlTxnInputs" runat="server">
                                    <asp:HiddenField ID="hfIdempotencyKey" runat="server" />

                                    <div class="mb-3">
                                        <label class="form-label fw-semibold small">Transaction Type</label>
                                        <asp:DropDownList ID="ddlTxnType" runat="server" CssClass="form-select" AutoPostBack="true" OnSelectedIndexChanged="ddlTxnType_SelectedIndexChanged">
                                            <asp:ListItem Text="Deposit" Value="Deposit" />
                                            <asp:ListItem Text="Withdrawal" Value="Withdrawal" />
                                            <asp:ListItem Text="Fund Transfer" Value="Transfer" />
                                        </asp:DropDownList>
                                    </div>

                                    <div class="mb-3">
                                        <label class="form-label fw-semibold small">Source Account</label>
                                        <asp:DropDownList ID="ddlSourceAccount" runat="server" CssClass="form-select" AutoPostBack="true" OnSelectedIndexChanged="ddlSourceAccount_SelectedIndexChanged" />
                                        <asp:RequiredFieldValidator ID="rfvSourceAccount" runat="server" ControlToValidate="ddlSourceAccount"
                                            InitialValue="" ErrorMessage="Please select a source account." CssClass="text-danger small d-block mt-1"
                                            Display="Dynamic" ValidationGroup="TxnSubmit" />
                                    </div>

                                    <!-- Dynamic Account Banner -->
                                    <asp:Panel ID="pnlAccountBanner" runat="server" Visible="false" CssClass="p-3 mb-3 rounded-3 bg-light border">
                                        <div class="d-flex justify-content-between align-items-center mb-2">
                                            <span class="fw-bold text-dark"><asp:Label ID="lblBannerCustomer" runat="server" /></span>
                                            <asp:Label ID="lblBannerStatus" runat="server" CssClass="badge bg-success" />
                                        </div>
                                        <div class="row g-2 small">
                                            <div class="col-6">
                                                <span class="text-muted">PAN:</span>
                                                <span class="font-mono fw-semibold"><asp:Label ID="lblBannerPAN" runat="server" /></span>
                                            </div>
                                            <div class="col-6">
                                                <span class="text-muted">Type:</span>
                                                <span class="fw-semibold"><asp:Label ID="lblBannerType" runat="server" /></span>
                                            </div>
                                            <div class="col-6">
                                                <span class="text-muted">Balance:</span>
                                                <span class="font-mono fw-bold text-success">&#8377;<asp:Label ID="lblBannerBalance" runat="server" /></span>
                                            </div>
                                            <div class="col-6">
                                                <span class="text-muted">Daily Limit:</span>
                                                <span class="font-mono fw-semibold">&#8377;<asp:Label ID="lblBannerLimit" runat="server" /></span>
                                            </div>
                                        </div>
                                    </asp:Panel>

                                    <asp:Panel ID="pnlTargetAccount" runat="server" Visible="false" CssClass="mb-3">
                                        <label class="form-label fw-semibold small">Target Beneficiary Account</label>
                                        <asp:DropDownList ID="ddlTargetAccount" runat="server" CssClass="form-select" />
                                        <asp:RequiredFieldValidator ID="rfvTargetAccount" runat="server" ControlToValidate="ddlTargetAccount"
                                            InitialValue="" ErrorMessage="Please select a target account." CssClass="text-danger small d-block mt-1"
                                            Display="Dynamic" ValidationGroup="TxnSubmit" Enabled="false" />
                                        <asp:CompareValidator ID="cvSelfTransfer" runat="server"
                                            ControlToValidate="ddlTargetAccount" ControlToCompare="ddlSourceAccount"
                                            Operator="NotEqual" Type="String"
                                            ErrorMessage="Source and target accounts cannot be the same."
                                            CssClass="text-danger small d-block mt-1" Display="Dynamic"
                                            ValidationGroup="TxnSubmit" Enabled="false" />
                                    </asp:Panel>

                                    <div class="mb-3">
                                        <label class="form-label fw-semibold small">Amount (&#8377; INR)</label>
                                        <asp:TextBox ID="txtAmount" runat="server" CssClass="form-control font-mono" placeholder="0.00" />
                                        <asp:RequiredFieldValidator ID="rfvAmount" runat="server" ControlToValidate="txtAmount"
                                            ErrorMessage="Amount is required." CssClass="text-danger small d-block mt-1"
                                            Display="Dynamic" ValidationGroup="TxnSubmit" />
                                        <asp:RegularExpressionValidator ID="revAmount" runat="server" ControlToValidate="txtAmount"
                                            ValidationExpression="^\d+(\.\d{1,6})?$"
                                            ErrorMessage="Enter a valid positive amount (up to 6 decimals)."
                                            CssClass="text-danger small d-block mt-1" Display="Dynamic" ValidationGroup="TxnSubmit" />
                                    </div>

                                    <div class="mb-3">
                                        <label class="form-label fw-semibold small">Remarks / Narration</label>
                                        <asp:TextBox ID="txtRemarks" runat="server" CssClass="form-control" MaxLength="200" placeholder="Optional teller narration" />
                                    </div>

                                    <div class="d-grid">
                                        <asp:Button ID="btnSubmitTxn" runat="server" Text="Submit Transaction"
                                            CssClass="btn btn-primary fw-semibold py-2" ValidationGroup="TxnSubmit"
                                            OnClick="btnSubmitTxn_Click" />
                                    </div>
                                </asp:Panel>
                            </div>
                        </div>
                    </ContentTemplate>
                </asp:UpdatePanel>
            </div>

            <!-- ZONE 3: upLedgerGrid (Conditional UpdatePanel) -->
            <div class="col-lg-7">
                <asp:UpdatePanel ID="upLedgerGrid" runat="server" UpdateMode="Conditional">
                    <ContentTemplate>
                        <div class="card border-0 shadow-sm rounded-3">
                            <div class="card-header bg-white py-3 border-bottom d-flex flex-wrap justify-content-between align-items-center gap-2">
                                <h6 class="mb-0 fw-bold text-dark"><i class="bi bi-journal-text me-2 text-primary"></i>Double-Entry Transaction Ledger</h6>
                                <asp:Button ID="btnRefreshLedger" runat="server" Text="Refresh" CssClass="btn btn-sm btn-outline-secondary" OnClick="btnApplyFilter_Click" CausesValidation="false" />
                            </div>
                            <div class="card-body">
                                <!-- Filters -->
                                <div class="row g-2 mb-3">
                                    <div class="col-sm-3">
                                        <asp:DropDownList ID="ddlFilterType" runat="server" CssClass="form-select form-select-sm">
                                            <asp:ListItem Text="All Types" Value="All" />
                                            <asp:ListItem Text="Deposit" Value="Deposit" />
                                            <asp:ListItem Text="Withdrawal" Value="Withdrawal" />
                                            <asp:ListItem Text="Transfer" Value="Transfer" />
                                            <asp:ListItem Text="Reversal" Value="Reversal" />
                                        </asp:DropDownList>
                                    </div>
                                    <div class="col-sm-3">
                                        <asp:DropDownList ID="ddlFilterStatus" runat="server" CssClass="form-select form-select-sm">
                                            <asp:ListItem Text="All Statuses" Value="All" />
                                            <asp:ListItem Text="Posted" Value="Posted" />
                                            <asp:ListItem Text="PendingApproval" Value="PendingApproval" />
                                            <asp:ListItem Text="Rejected" Value="Rejected" />
                                            <asp:ListItem Text="Reversed" Value="Reversed" />
                                        </asp:DropDownList>
                                    </div>
                                    <div class="col-sm-3">
                                        <asp:TextBox ID="txtFromDate" runat="server" CssClass="form-control form-control-sm" TextMode="Date" />
                                    </div>
                                    <div class="col-sm-3">
                                        <asp:TextBox ID="txtToDate" runat="server" CssClass="form-control form-control-sm" TextMode="Date" />
                                    </div>
                                    <div class="col-12 d-flex gap-2">
                                        <asp:Button ID="btnApplyFilter" runat="server" Text="Apply Filters" CssClass="btn btn-sm btn-primary" OnClick="btnApplyFilter_Click" CausesValidation="false" />
                                        <asp:Button ID="btnResetFilter" runat="server" Text="Reset" CssClass="btn btn-sm btn-outline-secondary" OnClick="btnResetFilter_Click" CausesValidation="false" />
                                    </div>
                                </div>

                                <asp:Panel ID="pnlGridAlert" runat="server" Visible="false" CssClass="alert mb-3">
                                    <asp:Label ID="lblGridAlert" runat="server" />
                                </asp:Panel>

                                <!-- Inline Reversal Confirmation Panel -->
                                <asp:Panel ID="pnlReverseConfirm" runat="server" Visible="false" CssClass="p-3 mb-3 rounded-3 border border-danger bg-light">
                                    <asp:HiddenField ID="hfReverseTxnId" runat="server" />
                                    <div class="fw-bold text-danger mb-2">
                                        <i class="bi bi-arrow-counterclockwise me-1"></i>Reverse Transaction:
                                        <asp:Label ID="lblReverseRef" runat="server" CssClass="font-mono" />
                                    </div>
                                    <div class="mb-2">
                                        <asp:TextBox ID="txtReverseReason" runat="server" CssClass="form-control form-control-sm" placeholder="Mandatory reversal reason..." MaxLength="200" />
                                    </div>
                                    <div class="d-flex gap-2">
                                        <asp:Button ID="btnConfirmReverse" runat="server" Text="Confirm Reversal" CssClass="btn btn-sm btn-danger" OnClick="btnConfirmReverse_Click" CausesValidation="false" />
                                        <asp:Button ID="btnCancelReverse" runat="server" Text="Cancel" CssClass="btn btn-sm btn-outline-secondary" OnClick="btnCancelReverse_Click" CausesValidation="false" />
                                    </div>
                                </asp:Panel>

                                <div class="table-responsive">
                                    <asp:GridView ID="gvLedger" runat="server" AutoGenerateColumns="false"
                                        AllowPaging="true" PageSize="10" AllowSorting="true"
                                        CssClass="table table-hover table-sm align-middle mb-0" GridLines="None"
                                        PagerStyle-CssClass="pagination-ys"
                                        OnPageIndexChanging="gvLedger_PageIndexChanging"
                                        OnSorting="gvLedger_Sorting"
                                        OnRowCommand="gvLedger_RowCommand"
                                        EmptyDataText="No ledger transactions match the selected filters.">
                                        <Columns>
                                            <asp:BoundField DataField="ReferenceNo" HeaderText="Reference" SortExpression="ReferenceNo" ItemStyle-CssClass="font-mono small fw-semibold" />
                                            <asp:BoundField DataField="TxnType" HeaderText="Type" SortExpression="TxnType" ItemStyle-CssClass="small" />
                                            <asp:BoundField DataField="SourceAccountNumber" HeaderText="Source" SortExpression="SourceAccountNumber" ItemStyle-CssClass="font-mono small" />
                                            <asp:BoundField DataField="TargetAccountNumber" HeaderText="Target" SortExpression="TargetAccountNumber" ItemStyle-CssClass="font-mono small" NullDisplayText="-" />
                                            <asp:BoundField DataField="Amount" HeaderText="Amount (&#8377;)" SortExpression="Amount" DataFormatString="{0:N2}" ItemStyle-CssClass="font-mono text-end fw-semibold" HeaderStyle-CssClass="text-end" />
                                            <asp:BoundField DataField="TransactionStatus" HeaderText="Status" SortExpression="TransactionStatus" ItemStyle-CssClass="small" />
                                            <asp:BoundField DataField="CreatedAtUtc" HeaderText="UTC Date" SortExpression="CreatedAtUtc" DataFormatString="{0:MM-dd HH:mm}" ItemStyle-CssClass="font-mono small" />
                                            <asp:TemplateField HeaderText="Action" ItemStyle-CssClass="text-end">
                                                <ItemTemplate>
                                                    <asp:LinkButton ID="lnkReverse" runat="server" CommandName="ReverseTxn"
                                                        CommandArgument='<%# Eval("TransactionId") + "|" + Eval("ReferenceNo") %>'
                                                        CssClass="btn btn-xs btn-outline-danger py-0 px-2 small"
                                                        Visible='<%# CanShowReverse(Eval("TransactionStatus")) %>'
                                                        CausesValidation="false">
                                                        Reverse
                                                    </asp:LinkButton>
                                                </ItemTemplate>
                                            </asp:TemplateField>
                                        </Columns>
                                    </asp:GridView>
                                </div>
                            </div>
                        </div>
                    </ContentTemplate>
                </asp:UpdatePanel>
            </div>
        </div>
    </div>

    <script type="text/javascript">
        function generateClientUuid() {
            if (window.crypto && typeof window.crypto.randomUUID === 'function') {
                return window.crypto.randomUUID();
            }
            return 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'.replace(/[xy]/g, function (c) {
                var r = Math.random() * 16 | 0, v = c === 'x' ? r : (r & 0x3 | 0x8);
                return v.toString(16);
            });
        }

        function ensureIdempotencyKey() {
            var hf = document.getElementById('<%= hfIdempotencyKey.ClientID %>');
            if (hf && !hf.value) {
                hf.value = generateClientUuid();
            }
        }

        document.addEventListener('DOMContentLoaded', ensureIdempotencyKey);
        if (typeof Sys !== 'undefined' && Sys.WebForms && Sys.WebForms.PageRequestManager) {
            Sys.WebForms.PageRequestManager.getInstance().add_endRequest(ensureIdempotencyKey);
        }
    </script>
</asp:Content>
