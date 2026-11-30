<%@ Page Title="Core Branch Teller Console" Language="C#" MasterPageFile="~/Site.Master" AutoEventWireup="true" CodeBehind="Default.aspx.cs" Inherits="Webforms_Assignment1._Default" %>

<asp:Content ID="BodyContent" ContentPlaceHolderID="MainContent" runat="server">
    <div class="container-fluid py-3">

        <!-- Top Header & Subtitle -->
        <div class="d-flex justify-content-between align-items-center mb-3 pb-2 border-bottom">
            <div>
                <h3 class="fw-bold mb-0 text-primary">🏦 VaultPulse Branch Teller Console</h3>
                <small class="text-muted">Intra-Bank Real-Time Fund Transfer & Immutable Audit Ledger</small>
            </div>
            <div>
                <span class="badge bg-dark px-3 py-2 fs-6">Branch Code: <strong>DEL-CONN-01</strong></span>
                <span class="badge bg-primary px-3 py-2 fs-6">Teller: <strong>TLR-7701 (Active)</strong></span>
            </div>
        </div>

        <!-- ZONE 1: upSummary (Branch KPI Metrics Banner) -->
        <asp:UpdatePanel ID="upSummary" runat="server" UpdateMode="Conditional">
            <ContentTemplate>
                <div class="row g-3 mb-4">
                    <div class="col-md-3">
                        <div class="card shadow-sm border-0 border-start border-success border-4 h-100">
                            <div class="card-body py-2">
                                <span class="text-muted small text-uppercase fw-bold">Total Posted Deposits</span>
                                <h4 class="fw-bold text-success mb-0 mt-1">₹<asp:Label ID="lblTotalDeposits" runat="server" Text="0.00" /></h4>
                            </div>
                        </div>
                    </div>
                    <div class="col-md-3">
                        <div class="card shadow-sm border-0 border-start border-primary border-4 h-100">
                            <div class="card-body py-2">
                                <span class="text-muted small text-uppercase fw-bold">Total Withdrawals & Debits</span>
                                <h4 class="fw-bold text-primary mb-0 mt-1">₹<asp:Label ID="lblTotalWithdrawals" runat="server" Text="0.00" /></h4>
                            </div>
                        </div>
                    </div>
                    <div class="col-md-3">
                        <div class="card shadow-sm border-0 border-start border-warning border-4 h-100">
                            <div class="card-body py-2">
                                <span class="text-muted small text-uppercase fw-bold">Flagged High-Value (> ₹50k)</span>
                                <h4 class="fw-bold text-warning mb-0 mt-1">
                                    <asp:Label ID="lblFlaggedCount" runat="server" Text="0" />
                                    <span class="badge bg-warning text-dark fs-6 ms-2">Audit Queue</span>
                                </h4>
                            </div>
                        </div>
                    </div>
                    <div class="col-md-3">
                        <div class="card shadow-sm border-0 border-start border-info border-4 h-100">
                            <div class="card-body py-2">
                                <span class="text-muted small text-uppercase fw-bold">Active Branch Accounts</span>
                                <h4 class="fw-bold text-info mb-0 mt-1"><asp:Label ID="lblActiveAccounts" runat="server" Text="0" /></h4>
                            </div>
                        </div>
                    </div>
                </div>
            </ContentTemplate>
        </asp:UpdatePanel>

        <!-- ZONE 2: upEntry (Teller Transaction Entry & Dynamic Account Info) -->
        <asp:UpdatePanel ID="upEntry" runat="server" UpdateMode="Conditional">
            <ContentTemplate>
                <div class="card shadow-sm border-0 mb-4">
                    <div class="card-header bg-dark text-white d-flex justify-content-between align-items-center py-2">
                        <span class="fw-bold"><i class="bi bi-wallet2"></i> Process Teller Transaction</span>
                        <small class="text-info">Step 1: Select Source Account & Transaction Type</small>
                    </div>
                    <div class="card-body p-4">

                        <!-- Dynamic Account Info Banner -->
                        <asp:Panel ID="pnlAccountBanner" runat="server" Visible="false" CssClass="alert alert-light border border-info mb-3 p-3">
                            <div class="row align-items-center">
                                <div class="col-md-3">
                                    <small class="text-muted d-block">Account Holder:</small>
                                    <strong class="text-dark fs-6"><asp:Label ID="lblBannerCustomer" runat="server" /></strong>
                                    <span class="badge bg-secondary ms-1">PAN: <asp:Label ID="lblBannerPAN" runat="server" /></span>
                                </div>
                                <div class="col-md-2">
                                    <small class="text-muted d-block">Account Type:</small>
                                    <span class="badge bg-primary fs-6"><asp:Label ID="lblBannerType" runat="server" /></span>
                                </div>
                                <div class="col-md-3">
                                    <small class="text-muted d-block">Current Available Balance:</small>
                                    <span class="fs-5 fw-bold text-success">₹<asp:Label ID="lblBannerBalance" runat="server" /></span>
                                </div>
                                <div class="col-md-4">
                                    <small class="text-muted d-block">Today's Remaining Daily Limit:</small>
                                    <span class="fs-6 fw-bold text-danger">₹<asp:Label ID="lblBannerDailyLimit" runat="server" /></span>
                                    <small class="text-muted ms-1">(Max: ₹<asp:Label ID="lblBannerMaxLimit" runat="server" />)</small>
                                </div>
                            </div>
                        </asp:Panel>

                        <!-- Transaction Form Row -->
                        <div class="row g-3">
                            <!-- Source Account -->
                            <div class="col-md-4">
                                <label class="form-label fw-bold">Source Account <span class="text-danger">*</span></label>
                                <asp:DropDownList ID="ddlSourceAccount" runat="server" CssClass="form-select" AutoPostBack="true" 
                                    OnSelectedIndexChanged="ddlSourceAccount_SelectedIndexChanged">
                                </asp:DropDownList>
                                <asp:RequiredFieldValidator ID="rfvSourceAccount" runat="server" ControlToValidate="ddlSourceAccount" 
                                    InitialValue="" ErrorMessage="Please select a source account." CssClass="text-danger small" 
                                    Display="Dynamic" ValidationGroup="vgEntry" />
                            </div>

                            <!-- Transaction Type -->
                            <div class="col-md-4">
                                <label class="form-label fw-bold">Transaction Type <span class="text-danger">*</span></label>
                                <asp:RadioButtonList ID="rblTxnType" runat="server" RepeatDirection="Horizontal" CssClass="form-control d-flex justify-content-around py-1"
                                    AutoPostBack="true" OnSelectedIndexChanged="rblTxnType_SelectedIndexChanged">
                                    <asp:ListItem Text="Deposit" Value="Deposit" Selected="True" />
                                    <asp:ListItem Text="Withdrawal" Value="Withdrawal" />
                                    <asp:ListItem Text="Transfer" Value="Transfer" />
                                </asp:RadioButtonList>
                            </div>

                            <!-- Target Beneficiary Account (Conditional for Transfer) -->
                            <div class="col-md-4" id="divTargetAccount" runat="server" visible="false">
                                <label class="form-label fw-bold text-primary">Target Beneficiary Account <span class="text-danger">*</span></label>
                                <asp:DropDownList ID="ddlTargetAccount" runat="server" CssClass="form-select border-primary">
                                </asp:DropDownList>
                                <asp:RequiredFieldValidator ID="rfvTargetAccount" runat="server" ControlToValidate="ddlTargetAccount" 
                                    InitialValue="" ErrorMessage="Target beneficiary account is required for transfer." 
                                    CssClass="text-danger small" Display="Dynamic" ValidationGroup="vgEntry" Enabled="false" />
                                <asp:CompareValidator ID="cvTargetAccount" runat="server" ControlToValidate="ddlTargetAccount" 
                                    ControlToCompare="ddlSourceAccount" Operator="NotEqual" Type="String" 
                                    ErrorMessage="Self-Transfer Blocked: Target account cannot be identical to source account." 
                                    CssClass="text-danger small" Display="Dynamic" ValidationGroup="vgEntry" Enabled="false" />
                            </div>

                            <!-- Amount -->
                            <div class="col-md-3">
                                <label class="form-label fw-bold">Amount (₹) <span class="text-danger">*</span></label>
                                <div class="input-group">
                                    <span class="input-group-text">₹</span>
                                    <asp:TextBox ID="txtAmount" runat="server" CssClass="form-control fw-bold" placeholder="0.00" TextMode="Number" step="0.01" />
                                </div>
                                <asp:RequiredFieldValidator ID="rfvAmount" runat="server" ControlToValidate="txtAmount" 
                                    ErrorMessage="Amount is mandatory." CssClass="text-danger small" Display="Dynamic" ValidationGroup="vgEntry" />
                                <asp:RangeValidator ID="rvAmount" runat="server" ControlToValidate="txtAmount" Type="Double" 
                                    MinimumValue="1.00" MaximumValue="10000000.00" 
                                    ErrorMessage="Amount must be between ₹1.00 and ₹1,00,00,000.00." 
                                    CssClass="text-danger small" Display="Dynamic" ValidationGroup="vgEntry" />
                            </div>

                            <!-- Remarks -->
                            <div class="col-md-6">
                                <label class="form-label fw-bold">Transaction Narration / Remarks</label>
                                <asp:TextBox ID="txtRemarks" runat="server" CssClass="form-control" placeholder="E.g., Over-the-counter deposit / Vendor payment" MaxLength="250" />
                            </div>

                            <!-- Submit Button -->
                            <div class="col-md-3 d-flex align-items-end">
                                <asp:Button ID="btnSubmitTxn" runat="server" Text="⚡ Post Transaction" CssClass="btn btn-primary w-100 py-2 fw-bold" 
                                    ValidationGroup="vgEntry" OnClick="btnSubmitTxn_Click" />
                            </div>
                        </div>

                        <!-- Status Alert Message Banner -->
                        <asp:Panel ID="pnlStatus" runat="server" Visible="false" CssClass="mt-3">
                            <div class="alert alert-dismissible fade show mb-0" id="divAlertClass" runat="server" role="alert">
                                <asp:Literal ID="litStatusMessage" runat="server" />
                                <button type="button" class="btn-close" data-bs-dismiss="alert" aria-label="Close"></button>
                            </div>
                        </asp:Panel>

                    </div>
                </div>

                <!-- UpdateProgress Indicator -->
                <asp:UpdateProgress ID="upProgressEntry" runat="server" AssociatedUpdatePanelID="upEntry">
                    <ProgressTemplate>
                        <div class="alert alert-info d-flex align-items-center mb-3" role="alert">
                            <div class="spinner-border spinner-border-sm text-info me-2" role="status">
                                <span class="visually-hidden">Loading...</span>
                            </div>
                            <div>Executing Atomic Banking Transaction & Acquiring Locks... Please wait.</div>
                        </div>
                    </ProgressTemplate>
                </asp:UpdateProgress>
            </ContentTemplate>
        </asp:UpdatePanel>

        <!-- ZONE 3: upGrid (Live Ledger Entries, Filters, Sorting, Paging & Review) -->
        <asp:UpdatePanel ID="upGrid" runat="server" UpdateMode="Conditional">
            <ContentTemplate>
                <div class="card shadow-sm border-0">
                    <div class="card-header bg-secondary text-white py-2 d-flex justify-content-between align-items-center">
                        <span class="fw-bold"><i class="bi bi-journal-text"></i> Audit Ledger & Supervisor Verification</span>
                        <span class="small text-light">Real-Time Immutable Transaction Journal</span>
                    </div>

                    <div class="card-body p-3">
                        <!-- Ledger Filters Row -->
                        <div class="row g-2 mb-3 align-items-end p-2 bg-light rounded border">
                            <div class="col-md-2">
                                <label class="form-label small fw-bold mb-1">Search Account</label>
                                <asp:TextBox ID="txtFilterAccount" runat="server" CssClass="form-control form-control-sm" placeholder="Acc No..." />
                            </div>
                            <div class="col-md-2">
                                <label class="form-label small fw-bold mb-1">Transaction Type</label>
                                <asp:DropDownList ID="ddlFilterTxnType" runat="server" CssClass="form-select form-select-sm">
                                    <asp:ListItem Text="All Types" Value="All" />
                                    <asp:ListItem Text="Deposit" Value="Deposit" />
                                    <asp:ListItem Text="Withdrawal" Value="Withdrawal" />
                                    <asp:ListItem Text="Transfer" Value="Transfer" />
                                </asp:DropDownList>
                            </div>
                            <div class="col-md-2">
                                <label class="form-label small fw-bold mb-1">Approval Status</label>
                                <asp:DropDownList ID="ddlFilterStatus" runat="server" CssClass="form-select form-select-sm">
                                    <asp:ListItem Text="All Statuses" Value="All" />
                                    <asp:ListItem Text="Posted (Approved)" Value="Posted" />
                                    <asp:ListItem Text="Flagged (Review Queue)" Value="Flagged" />
                                    <asp:ListItem Text="Reversed" Value="Reversed" />
                                </asp:DropDownList>
                            </div>
                            <div class="col-md-2">
                                <label class="form-label small fw-bold mb-1">Reference No</label>
                                <asp:TextBox ID="txtFilterRefNo" runat="server" CssClass="form-control form-control-sm" placeholder="TXN-..." />
                            </div>
                            <div class="col-md-4 d-flex gap-2">
                                <asp:Button ID="btnApplyFilter" runat="server" Text="🔍 Filter" CssClass="btn btn-sm btn-primary w-50" OnClick="btnApplyFilter_Click" />
                                <asp:Button ID="btnResetFilter" runat="server" Text="↺ Reset" CssClass="btn btn-sm btn-outline-secondary w-50" OnClick="btnResetFilter_Click" />
                            </div>
                        </div>

                        <!-- GridView Notification Label -->
                        <asp:Label ID="lblGridMessage" runat="server" EnableViewState="false" />

                        <!-- GridView (gvTransactions) -->
                        <div class="table-responsive">
                            <asp:GridView ID="gvTransactions" runat="server" AutoGenerateColumns="False" 
                                DataKeyNames="TxnId,ApprovalStatus"
                                AllowPaging="True" PageSize="8" AllowSorting="True"
                                CssClass="table table-hover table-striped table-bordered align-middle mb-0"
                                HeaderStyle-CssClass="table-dark text-nowrap"
                                OnPageIndexChanging="gvTransactions_PageIndexChanging"
                                OnSorting="gvTransactions_Sorting"
                                OnRowEditing="gvTransactions_RowEditing"
                                OnRowUpdating="gvTransactions_RowUpdating"
                                OnRowCancelingEdit="gvTransactions_RowCancelingEdit"
                                OnRowDeleting="gvTransactions_RowDeleting">
                                
                                <Columns>
                                    <%-- Reference Number --%>
                                    <asp:BoundField DataField="ReferenceNo" HeaderText="Reference No" SortExpression="ReferenceNo" ReadOnly="True" />

                                    <%-- Source Account & Customer --%>
                                    <asp:TemplateField HeaderText="Source Account">
                                        <ItemTemplate>
                                            <strong><%# Eval("SourceAccountNumber") %></strong>
                                            <small class="text-muted d-block"><%# Eval("CustomerName") %></small>
                                        </ItemTemplate>
                                    </asp:TemplateField>

                                    <%-- Target Account (If Transfer) --%>
                                    <asp:TemplateField HeaderText="Target Account">
                                        <ItemTemplate>
                                            <%# Eval("TargetAccountNumber") != DBNull.Value && !string.IsNullOrEmpty(Eval("TargetAccountNumber").ToString()) 
                                                ? "<span class='badge bg-info text-dark'>" + Eval("TargetAccountNumber") + "</span>" 
                                                : "<span class='text-muted'>-</span>" %>
                                        </ItemTemplate>
                                    </asp:TemplateField>

                                    <%-- Txn Type --%>
                                    <asp:TemplateField HeaderText="Type">
                                        <ItemTemplate>
                                            <span class='badge <%# GetTxnTypeBadge(Eval("TxnType").ToString()) %>'>
                                                <%# Eval("TxnType") %>
                                            </span>
                                        </ItemTemplate>
                                    </asp:TemplateField>

                                    <%-- Amount --%>
                                    <asp:BoundField DataField="Amount" HeaderText="Amount" DataFormatString="{0:N2}" 
                                        SortExpression="Amount" ItemStyle-HorizontalAlign="Right" ReadOnly="True">
                                        <ItemStyle HorizontalAlign="Right" CssClass="fw-bold text-end" />
                                    </asp:BoundField>

                                    <%-- Closing Balance --%>
                                    <asp:BoundField DataField="ClosingBalance" HeaderText="Closing Bal" DataFormatString="{0:N2}" 
                                        ReadOnly="True">
                                        <ItemStyle HorizontalAlign="Right" CssClass="text-end" />
                                    </asp:BoundField>

                                    <%-- Txn Date --%>
                                    <asp:BoundField DataField="TxnDate" HeaderText="Date & Time" DataFormatString="{0:yyyy-MM-dd HH:mm}" 
                                        SortExpression="TxnDate" ReadOnly="True" />

                                    <%-- Approval Status with Badge / Edit Template --%>
                                    <asp:TemplateField HeaderText="Approval Status" SortExpression="ApprovalStatus">
                                        <ItemTemplate>
                                            <span class='badge <%# GetStatusBadge(Eval("ApprovalStatus").ToString()) %> px-2 py-1'>
                                                <%# Eval("ApprovalStatus") %>
                                            </span>
                                        </ItemTemplate>
                                        <EditItemTemplate>
                                            <asp:DropDownList ID="ddlEditStatus" runat="server" CssClass="form-select form-select-sm fw-bold">
                                                <asp:ListItem Text="Posted" Value="Posted" />
                                                <asp:ListItem Text="Flagged" Value="Flagged" />
                                                <asp:ListItem Text="Reversed" Value="Reversed" />
                                            </asp:DropDownList>
                                        </EditItemTemplate>
                                    </asp:TemplateField>

                                    <%-- Remarks --%>
                                    <asp:TemplateField HeaderText="Remarks">
                                        <ItemTemplate>
                                            <small class="text-truncate d-inline-block" style="max-width: 220px;" title='<%# Eval("Remarks") %>'>
                                                <%# Eval("Remarks") %>
                                            </small>
                                        </ItemTemplate>
                                        <EditItemTemplate>
                                            <asp:TextBox ID="txtEditRemarks" runat="server" Text='<%# Bind("Remarks") %>' CssClass="form-control form-control-sm" MaxLength="250" />
                                        </EditItemTemplate>
                                    </asp:TemplateField>

                                    <%-- Supervisor Action Commands --%>
                                    <asp:TemplateField HeaderText="Supervisor Review">
                                        <ItemTemplate>
                                            <div class="d-flex gap-1">
                                                <asp:LinkButton ID="btnEdit" runat="server" CommandName="Edit" CssClass="btn btn-sm btn-outline-primary py-0 px-2" ToolTip="Review Remarks / Status">
                                                    ✏️ Review
                                                </asp:LinkButton>
                                                <asp:LinkButton ID="btnVoid" runat="server" CommandName="Delete" CssClass="btn btn-sm btn-outline-danger py-0 px-2" 
                                                    OnClientClick="return confirm('Security Check: Only unposted/flagged transactions can be voided. Posted records are immutable. Proceed?');" ToolTip="Void Transaction">
                                                    🗑️ Void
                                                </asp:LinkButton>
                                            </div>
                                        </ItemTemplate>
                                        <EditItemTemplate>
                                            <div class="d-flex gap-1">
                                                <asp:LinkButton ID="btnUpdate" runat="server" CommandName="Update" CssClass="btn btn-sm btn-success py-0 px-2">
                                                    💾 Save
                                                </asp:LinkButton>
                                                <asp:LinkButton ID="btnCancel" runat="server" CommandName="Cancel" CssClass="btn btn-sm btn-secondary py-0 px-2">
                                                    ✕ Cancel
                                                </asp:LinkButton>
                                            </div>
                                        </EditItemTemplate>
                                    </asp:TemplateField>
                                </Columns>

                                <PagerStyle CssClass="p-2 bg-light" HorizontalAlign="Center" />
                                <EmptyDataTemplate>
                                    <div class="text-center py-4 text-muted">
                                        <i class="bi bi-inbox fs-2"></i>
                                        <p class="mb-0 mt-1">No transaction ledger records found matching the active filter.</p>
                                    </div>
                                </EmptyDataTemplate>
                            </asp:GridView>
                        </div>
                    </div>
                </div>
            </ContentTemplate>
        </asp:UpdatePanel>

    </div>
</asp:Content>
