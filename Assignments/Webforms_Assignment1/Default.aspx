<%@ Page Title="Core Branch Teller Console" Language="C#" MasterPageFile="~/Site.Master" AutoEventWireup="true" CodeBehind="Default.aspx.cs" Inherits="Webforms_Assignment1._Default" %>

<asp:Content ID="BodyContent" ContentPlaceHolderID="MainContent" runat="server">
    <div class="py-2">

        <!-- Top Title Bar -->
        <div class="d-flex flex-wrap justify-content-between align-items-center mb-3 pb-2 border-bottom">
            <div>
                <h4 class="fw-bold mb-1 text-dark d-flex align-items-center gap-2">
                    <span>Retail Branch Teller & Fund Transfer Ledger</span>
                </h4>
                <p class="text-muted small mb-0">Process deposits, withdrawals, intra-bank transfers, and audit transactions with zero page flicker.</p>
            </div>
            <div class="d-flex gap-2 mt-2 mt-md-0">
                <span class="badge bg-white text-dark border px-3 py-2 shadow-sm font-mono">
                    <i class="bi bi-calendar3 me-1 text-primary"></i><%: DateTime.Now.ToString("dd MMM yyyy") %>
                </span>
                <span class="badge bg-white text-dark border px-3 py-2 shadow-sm font-mono">
                    <i class="bi bi-clock me-1 text-primary"></i><span id="liveClock"><%: DateTime.Now.ToString("HH:mm") %></span>
                </span>
            </div>
        </div>

        <!-- ZONE 1: upSummary (Branch KPI Metrics Banner) -->
        <asp:UpdatePanel ID="upSummary" runat="server" UpdateMode="Conditional">
            <ContentTemplate>
                <div class="row g-3 mb-4">
                    <!-- Total Deposits -->
                    <div class="col-sm-6 col-xl-3">
                        <div class="vp-kpi-card vp-kpi-deposit d-flex justify-content-between align-items-center">
                            <div>
                                <div class="vp-kpi-title text-success">Total Posted Deposits</div>
                                <div class="vp-kpi-value text-success font-mono">
                                    ₹<asp:Label ID="lblTotalDeposits" runat="server" Text="0.00" />
                                </div>
                                <small class="text-muted" style="font-size:0.75rem;"><i class="bi bi-arrow-down-left text-success"></i> Real-time Inflow</small>
                            </div>
                            <div class="vp-kpi-icon-wrapper">
                                <i class="bi bi-box-arrow-in-down-left"></i>
                            </div>
                        </div>
                    </div>

                    <!-- Total Withdrawals -->
                    <div class="col-sm-6 col-xl-3">
                        <div class="vp-kpi-card vp-kpi-withdrawal d-flex justify-content-between align-items-center">
                            <div>
                                <div class="vp-kpi-title text-primary">Total Debits & Transfers</div>
                                <div class="vp-kpi-value text-primary font-mono">
                                    ₹<asp:Label ID="lblTotalWithdrawals" runat="server" Text="0.00" />
                                </div>
                                <small class="text-muted" style="font-size:0.75rem;"><i class="bi bi-arrow-up-right text-primary"></i> Real-time Outflow</small>
                            </div>
                            <div class="vp-kpi-icon-wrapper">
                                <i class="bi bi-box-arrow-up-right"></i>
                            </div>
                        </div>
                    </div>

                    <!-- Flagged High-Value -->
                    <div class="col-sm-6 col-xl-3">
                        <div class="vp-kpi-card vp-kpi-flagged d-flex justify-content-between align-items-center">
                            <div>
                                <div class="vp-kpi-title text-warning">Flagged Review Queue</div>
                                <div class="vp-kpi-value text-warning font-mono d-flex align-items-baseline gap-2">
                                    <asp:Label ID="lblFlaggedCount" runat="server" Text="0" />
                                    <span class="badge bg-warning text-dark small" style="font-size:0.7rem;">&gt; ₹50,000</span>
                                </div>
                                <small class="text-muted" style="font-size:0.75rem;"><i class="bi bi-shield-exclamation text-warning"></i> Supervisor Audit Required</small>
                            </div>
                            <div class="vp-kpi-icon-wrapper">
                                <i class="bi bi-shield-exclamation"></i>
                            </div>
                        </div>
                    </div>

                    <!-- Active Accounts -->
                    <div class="col-sm-6 col-xl-3">
                        <div class="vp-kpi-card vp-kpi-accounts d-flex justify-content-between align-items-center">
                            <div>
                                <div class="vp-kpi-title" style="color:#7c3aed;">Active Accounts</div>
                                <div class="vp-kpi-value font-mono" style="color:#7c3aed;">
                                    <asp:Label ID="lblActiveAccounts" runat="server" Text="0" />
                                </div>
                                <small class="text-muted" style="font-size:0.75rem;"><i class="bi bi-check-circle-fill text-success"></i> Branch Verified</small>
                            </div>
                            <div class="vp-kpi-icon-wrapper">
                                <i class="bi bi-bank"></i>
                            </div>
                        </div>
                    </div>
                </div>
            </ContentTemplate>
        </asp:UpdatePanel>

        <!-- ZONE 2: upEntry (Teller Transaction Entry & Dynamic Account Info) -->
        <asp:UpdatePanel ID="upEntry" runat="server" UpdateMode="Conditional">
            <ContentTemplate>
                <div class="card shadow-sm border-0 mb-4" style="border-radius:12px; overflow:hidden;">
                    <div class="card-header bg-white py-3 px-4 border-bottom d-flex justify-content-between align-items-center">
                        <div class="d-flex align-items-center gap-2">
                            <span class="badge bg-primary px-2 py-1"><i class="bi bi-send-fill"></i></span>
                            <h6 class="fw-bold mb-0 text-dark">Process Teller Transaction</h6>
                        </div>
                        <span class="text-muted small">ACID Atomic Transaction with Concurrency Lock</span>
                    </div>

                    <div class="card-body p-4 bg-white">

                        <!-- Dynamic Account Info Banner -->
                        <asp:Panel ID="pnlAccountBanner" runat="server" Visible="false" CssClass="vp-account-snapshot mb-4">
                            <div class="row g-2 align-items-center">
                                <div class="col-md-3 vp-snapshot-item">
                                    <small class="text-muted d-block text-uppercase fw-bold" style="font-size:0.7rem;">Account Holder</small>
                                    <div class="fw-bold text-dark fs-6"><asp:Label ID="lblBannerCustomer" runat="server" /></div>
                                    <span class="badge bg-secondary font-mono mt-1" style="font-size:0.7rem;">PAN: <asp:Label ID="lblBannerPAN" runat="server" /></span>
                                </div>
                                <div class="col-md-2 vp-snapshot-item">
                                    <small class="text-muted d-block text-uppercase fw-bold" style="font-size:0.7rem;">Type</small>
                                    <span class="badge bg-primary px-2 py-1 mt-1"><asp:Label ID="lblBannerType" runat="server" /></span>
                                </div>
                                <div class="col-md-3 vp-snapshot-item">
                                    <small class="text-muted d-block text-uppercase fw-bold" style="font-size:0.7rem;">Available Balance</small>
                                    <div class="fs-4 fw-bold text-success font-mono mt-1">₹<asp:Label ID="lblBannerBalance" runat="server" /></div>
                                </div>
                                <div class="col-md-4 vp-snapshot-item border-0">
                                    <small class="text-muted d-block text-uppercase fw-bold" style="font-size:0.7rem;">Daily Limit Remaining Today</small>
                                    <div class="fs-5 fw-bold text-danger font-mono mt-1">₹<asp:Label ID="lblBannerDailyLimit" runat="server" /></div>
                                    <small class="text-muted" style="font-size:0.75rem;">(Max Limit: ₹<asp:Label ID="lblBannerMaxLimit" runat="server" />)</small>
                                </div>
                            </div>
                        </asp:Panel>

                        <!-- Transaction Form Row -->
                        <div class="row g-3">
                            <!-- Source Account -->
                            <div class="col-lg-4 col-md-6">
                                <label class="form-label fw-bold text-secondary small text-uppercase">Source Account <span class="text-danger">*</span></label>
                                <asp:DropDownList ID="ddlSourceAccount" runat="server" CssClass="form-select shadow-sm" AutoPostBack="true" 
                                    OnSelectedIndexChanged="ddlSourceAccount_SelectedIndexChanged">
                                </asp:DropDownList>
                                <asp:RequiredFieldValidator ID="rfvSourceAccount" runat="server" ControlToValidate="ddlSourceAccount" 
                                    InitialValue="" ErrorMessage="Please select a source account." CssClass="text-danger small mt-1 d-block" 
                                    Display="Dynamic" ValidationGroup="vgEntry" />
                            </div>

                            <!-- Transaction Type (Fintech Segmented Toggle) -->
                            <div class="col-lg-4 col-md-6">
                                <label class="form-label fw-bold text-secondary small text-uppercase">Transaction Type <span class="text-danger">*</span></label>
                                <div class="vp-segmented-radios">
                                    <asp:RadioButtonList ID="rblTxnType" runat="server" RepeatDirection="Horizontal"
                                        AutoPostBack="true" OnSelectedIndexChanged="rblTxnType_SelectedIndexChanged">
                                        <asp:ListItem Text="Deposit" Value="Deposit" Selected="True" />
                                        <asp:ListItem Text="Withdrawal" Value="Withdrawal" />
                                        <asp:ListItem Text="Transfer" Value="Transfer" />
                                    </asp:RadioButtonList>
                                </div>
                            </div>

                            <!-- Target Beneficiary Account (Conditional for Transfer) -->
                            <div class="col-lg-4 col-md-12" id="divTargetAccount" runat="server" visible="false">
                                <label class="form-label fw-bold text-primary small text-uppercase">Target Beneficiary Account <span class="text-danger">*</span></label>
                                <asp:DropDownList ID="ddlTargetAccount" runat="server" CssClass="form-select border-primary shadow-sm">
                                </asp:DropDownList>
                                <asp:RequiredFieldValidator ID="rfvTargetAccount" runat="server" ControlToValidate="ddlTargetAccount" 
                                    InitialValue="" ErrorMessage="Target beneficiary account is required for transfer." 
                                    CssClass="text-danger small mt-1 d-block" Display="Dynamic" ValidationGroup="vgEntry" Enabled="false" />
                                <asp:CompareValidator ID="cvTargetAccount" runat="server" ControlToValidate="ddlTargetAccount" 
                                    ControlToCompare="ddlSourceAccount" Operator="NotEqual" Type="String" 
                                    ErrorMessage="Self-Transfer Blocked: Target account cannot be identical to source account." 
                                    CssClass="text-danger small mt-1 d-block" Display="Dynamic" ValidationGroup="vgEntry" Enabled="false" />
                            </div>

                            <!-- Amount -->
                            <div class="col-lg-3 col-md-6">
                                <label class="form-label fw-bold text-secondary small text-uppercase">Amount (₹) <span class="text-danger">*</span></label>
                                <div class="input-group shadow-sm">
                                    <span class="input-group-text bg-light fw-bold text-muted">₹</span>
                                    <asp:TextBox ID="txtAmount" runat="server" CssClass="form-control fw-bold font-mono" placeholder="0.00" TextMode="Number" step="0.01" />
                                </div>
                                <asp:RequiredFieldValidator ID="rfvAmount" runat="server" ControlToValidate="txtAmount" 
                                    ErrorMessage="Amount is mandatory." CssClass="text-danger small mt-1 d-block" Display="Dynamic" ValidationGroup="vgEntry" />
                                <asp:RangeValidator ID="rvAmount" runat="server" ControlToValidate="txtAmount" Type="Double" 
                                    MinimumValue="1.00" MaximumValue="10000000.00" 
                                    ErrorMessage="Amount must be between ₹1.00 and ₹1,00,00,000.00." 
                                    CssClass="text-danger small mt-1 d-block" Display="Dynamic" ValidationGroup="vgEntry" />
                            </div>

                            <!-- Remarks -->
                            <div class="col-lg-6 col-md-6">
                                <label class="form-label fw-bold text-secondary small text-uppercase">Narration / Remarks</label>
                                <asp:TextBox ID="txtRemarks" runat="server" CssClass="form-control shadow-sm" placeholder="E.g., Cash deposit / Bill payment" MaxLength="250" />
                            </div>

                            <!-- Submit Button -->
                            <div class="col-lg-3 col-md-12 d-flex align-items-end">
                                <asp:Button ID="btnSubmitTxn" runat="server" Text="⚡ Post Transaction" CssClass="btn vp-btn-submit w-100 py-2" 
                                    ValidationGroup="vgEntry" OnClick="btnSubmitTxn_Click" />
                            </div>
                        </div>

                        <!-- Status Alert Message Banner -->
                        <asp:Panel ID="pnlStatus" runat="server" Visible="false" CssClass="mt-3">
                            <div class="alert alert-dismissible fade show mb-0 shadow-sm" id="divAlertClass" runat="server" role="alert">
                                <asp:Literal ID="litStatusMessage" runat="server" />
                                <button type="button" class="btn-close" data-bs-dismiss="alert" aria-label="Close"></button>
                            </div>
                        </asp:Panel>

                    </div>
                </div>

                <!-- UpdateProgress Backdrop Spinner -->
                <asp:UpdateProgress ID="upProgressEntry" runat="server" AssociatedUpdatePanelID="upEntry">
                    <ProgressTemplate>
                        <div class="vp-progress-overlay">
                            <div class="vp-progress-card">
                                <div class="spinner-border text-primary" role="status" style="width: 2.2rem; height: 2.2rem;">
                                    <span class="visually-hidden">Loading...</span>
                                </div>
                                <div>
                                    <div class="fw-bold text-dark">Processing Transaction</div>
                                    <small class="text-muted">Acquiring row lock & executing ACID ledger commit...</small>
                                </div>
                            </div>
                        </div>
                    </ProgressTemplate>
                </asp:UpdateProgress>
            </ContentTemplate>
        </asp:UpdatePanel>

        <!-- ZONE 3: upGrid (Live Ledger Entries, Filters, Sorting, Paging & Review) -->
        <asp:UpdatePanel ID="upGrid" runat="server" UpdateMode="Conditional">
            <ContentTemplate>
                <div class="vp-table-card">
                    <div class="card-header bg-white py-3 px-4 border-bottom d-flex flex-wrap justify-content-between align-items-center gap-2">
                        <div class="d-flex align-items-center gap-2">
                            <span class="badge bg-secondary px-2 py-1"><i class="bi bi-journal-check"></i></span>
                            <h6 class="fw-bold mb-0 text-dark">Live Audit Ledger & Supervisor Verification</h6>
                        </div>
                        <span class="badge bg-light text-dark border px-3 py-1 font-mono">Auto-Sync Enabled</span>
                    </div>

                    <div class="p-3 bg-white">
                        <!-- Ledger Filters Row -->
                        <div class="row g-2 mb-3 align-items-end p-3 rounded" style="background-color:#f8fafc; border:1px solid #e2e8f0;">
                            <div class="col-md-3">
                                <label class="form-label small fw-bold text-secondary mb-1">Search Account</label>
                                <div class="input-group input-group-sm">
                                    <span class="input-group-text bg-white"><i class="bi bi-search text-muted"></i></span>
                                    <asp:TextBox ID="txtFilterAccount" runat="server" CssClass="form-control" placeholder="Acc No..." />
                                </div>
                            </div>
                            <div class="col-md-2">
                                <label class="form-label small fw-bold text-secondary mb-1">Type</label>
                                <asp:DropDownList ID="ddlFilterTxnType" runat="server" CssClass="form-select form-select-sm">
                                    <asp:ListItem Text="All Types" Value="All" />
                                    <asp:ListItem Text="Deposit" Value="Deposit" />
                                    <asp:ListItem Text="Withdrawal" Value="Withdrawal" />
                                    <asp:ListItem Text="Transfer" Value="Transfer" />
                                </asp:DropDownList>
                            </div>
                            <div class="col-md-2">
                                <label class="form-label small fw-bold text-secondary mb-1">Status</label>
                                <asp:DropDownList ID="ddlFilterStatus" runat="server" CssClass="form-select form-select-sm">
                                    <asp:ListItem Text="All Statuses" Value="All" />
                                    <asp:ListItem Text="Posted (Approved)" Value="Posted" />
                                    <asp:ListItem Text="Flagged (Review Queue)" Value="Flagged" />
                                    <asp:ListItem Text="Reversed" Value="Reversed" />
                                </asp:DropDownList>
                            </div>
                            <div class="col-md-2">
                                <label class="form-label small fw-bold text-secondary mb-1">Reference No</label>
                                <asp:TextBox ID="txtFilterRefNo" runat="server" CssClass="form-control form-control-sm" placeholder="TXN-..." />
                            </div>
                            <div class="col-md-3 d-flex gap-2">
                                <asp:Button ID="btnApplyFilter" runat="server" Text="Filter Ledger" CssClass="btn btn-sm btn-primary w-50 fw-bold" OnClick="btnApplyFilter_Click" />
                                <asp:Button ID="btnResetFilter" runat="server" Text="Reset" CssClass="btn btn-sm btn-outline-secondary w-50" OnClick="btnResetFilter_Click" />
                            </div>
                        </div>

                        <!-- GridView Notification Label -->
                        <asp:Label ID="lblGridMessage" runat="server" EnableViewState="false" />

                        <!-- GridView (gvTransactions) -->
                        <div class="table-responsive">
                            <asp:GridView ID="gvTransactions" runat="server" AutoGenerateColumns="False" 
                                DataKeyNames="TxnId,ApprovalStatus"
                                AllowPaging="True" PageSize="8" AllowSorting="True"
                                CssClass="vp-table table align-middle"
                                OnPageIndexChanging="gvTransactions_PageIndexChanging"
                                OnSorting="gvTransactions_Sorting"
                                OnRowEditing="gvTransactions_RowEditing"
                                OnRowUpdating="gvTransactions_RowUpdating"
                                OnRowCancelingEdit="gvTransactions_RowCancelingEdit"
                                OnRowDeleting="gvTransactions_RowDeleting">
                                
                                <Columns>
                                    <%-- Reference Number --%>
                                    <asp:BoundField DataField="ReferenceNo" HeaderText="Ref Number" SortExpression="ReferenceNo" ReadOnly="True">
                                        <ItemStyle CssClass="font-mono small text-secondary fw-bold" />
                                    </asp:BoundField>

                                    <%-- Source Account & Customer --%>
                                    <asp:TemplateField HeaderText="Source Account">
                                        <ItemTemplate>
                                            <div class="fw-bold text-dark"><%# Eval("SourceAccountNumber") %></div>
                                            <small class="text-muted"><%# Eval("CustomerName") %></small>
                                        </ItemTemplate>
                                    </asp:TemplateField>

                                    <%-- Target Account (If Transfer) --%>
                                    <asp:TemplateField HeaderText="Target Beneficiary">
                                        <ItemTemplate>
                                            <%# Eval("TargetAccountNumber") != DBNull.Value && !string.IsNullOrEmpty(Eval("TargetAccountNumber").ToString()) 
                                                ? "<span class='badge bg-light text-primary border font-mono'><i class='bi bi-arrow-right-short'></i> " + Eval("TargetAccountNumber") + "</span>" 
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
                                    <asp:BoundField DataField="Amount" HeaderText="Amount (₹)" DataFormatString="{0:N2}" 
                                        SortExpression="Amount" ReadOnly="True">
                                        <ItemStyle HorizontalAlign="Right" CssClass="font-mono fw-bold text-end text-dark" />
                                        <HeaderStyle HorizontalAlign="Right" CssClass="text-end" />
                                    </asp:BoundField>

                                    <%-- Closing Balance --%>
                                    <asp:BoundField DataField="ClosingBalance" HeaderText="Closing Bal (₹)" DataFormatString="{0:N2}" 
                                        ReadOnly="True">
                                        <ItemStyle HorizontalAlign="Right" CssClass="font-mono text-end text-muted" />
                                        <HeaderStyle HorizontalAlign="Right" CssClass="text-end" />
                                    </asp:BoundField>

                                    <%-- Txn Date --%>
                                    <asp:BoundField DataField="TxnDate" HeaderText="Timestamp" DataFormatString="{0:yyyy-MM-dd HH:mm}" 
                                        SortExpression="TxnDate" ReadOnly="True">
                                        <ItemStyle CssClass="small text-muted font-mono" />
                                    </asp:BoundField>

                                    <%-- Approval Status with Badge / Edit Template --%>
                                    <asp:TemplateField HeaderText="Approval Status" SortExpression="ApprovalStatus">
                                        <ItemTemplate>
                                            <span class='vp-badge <%# GetStatusBadge(Eval("ApprovalStatus").ToString()) %>'>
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
                                    <asp:TemplateField HeaderText="Narration / Remarks">
                                        <ItemTemplate>
                                            <span class="text-truncate d-inline-block small text-secondary" style="max-width: 200px;" title='<%# Eval("Remarks") %>'>
                                                <%# Eval("Remarks") %>
                                            </span>
                                        </ItemTemplate>
                                        <EditItemTemplate>
                                            <asp:TextBox ID="txtEditRemarks" runat="server" Text='<%# Bind("Remarks") %>' CssClass="form-control form-control-sm" MaxLength="250" />
                                        </EditItemTemplate>
                                    </asp:TemplateField>

                                    <%-- Supervisor Action Commands --%>
                                    <asp:TemplateField HeaderText="Supervisor Review">
                                        <ItemTemplate>
                                            <div class="d-flex gap-1">
                                                <asp:LinkButton ID="btnEdit" runat="server" CommandName="Edit" CssClass="btn btn-sm btn-outline-primary py-0 px-2 small" ToolTip="Review Remarks / Status">
                                                    <i class="bi bi-pencil-square"></i> Review
                                                </asp:LinkButton>
                                                <asp:LinkButton ID="btnVoid" runat="server" CommandName="Delete" CssClass="btn btn-sm btn-outline-danger py-0 px-2 small" 
                                                    OnClientClick="return confirm('Security Check: Only unposted/flagged transactions can be voided. Posted records are immutable. Proceed?');" ToolTip="Void Transaction">
                                                    <i class="bi bi-trash"></i> Void
                                                </asp:LinkButton>
                                            </div>
                                        </ItemTemplate>
                                        <EditItemTemplate>
                                            <div class="d-flex gap-1">
                                                <asp:LinkButton ID="btnUpdate" runat="server" CommandName="Update" CssClass="btn btn-sm btn-success py-0 px-2 small">
                                                    <i class="bi bi-check-lg"></i> Save
                                                </asp:LinkButton>
                                                <asp:LinkButton ID="btnCancel" runat="server" CommandName="Cancel" CssClass="btn btn-sm btn-secondary py-0 px-2 small">
                                                    <i class="bi bi-x-lg"></i> Cancel
                                                </asp:LinkButton>
                                            </div>
                                        </EditItemTemplate>
                                    </asp:TemplateField>
                                </Columns>

                                <PagerStyle CssClass="vp-table-pager" HorizontalAlign="Center" />
                                <EmptyDataTemplate>
                                    <div class="text-center py-5 text-muted">
                                        <i class="bi bi-inbox fs-1 d-block mb-2 text-secondary"></i>
                                        <div class="fw-bold text-dark">No Ledger Records Found</div>
                                        <small>No transactions match the selected account, type or date filters.</small>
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
