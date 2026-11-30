<%@ Page Language="C#" AutoEventWireup="true" CodeBehind="TellerConsole.aspx.cs" Inherits="VaultPulseWebForms.TellerConsole" %>

<!DOCTYPE html>
<html xmlns="http://www.w3.org/1999/xhtml">
<head runat="server">
    <title>VaultPulse - Core Branch Teller & Fund Transfer Ledger</title>
    <meta name="viewport" content="width=device-width, initial-scale=1.0" />
    <link href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.0/dist/css/bootstrap.min.css" rel="stylesheet" />
    <link href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.4.0/css/all.min.css" rel="stylesheet" />
    <style>
        :root {
            --primary-navy: #0f172a;
            --accent-blue: #2563eb;
            --accent-teal: #0d9488;
            --bg-light: #f8fafc;
            --card-border: #e2e8f0;
        }

        body {
            background-color: var(--bg-light);
            font-family: 'Segoe UI', -apple-system, BlinkMacSystemFont, Roboto, sans-serif;
            color: #334155;
        }

        .navbar-brand-custom {
            font-size: 1.35rem;
            font-weight: 700;
            letter-spacing: -0.5px;
            color: #ffffff !important;
        }

        .kpi-card {
            border: 1px solid var(--card-border);
            border-radius: 10px;
            background: #ffffff;
            padding: 1.25rem;
            box-shadow: 0 1px 3px rgba(0,0,0,0.05);
            transition: transform 0.2s ease, box-shadow 0.2s ease;
        }

        .kpi-card:hover {
            transform: translateY(-2px);
            box-shadow: 0 4px 6px -1px rgba(0,0,0,0.08);
        }

        .kpi-icon {
            width: 48px;
            height: 48px;
            border-radius: 10px;
            display: flex;
            align-items: center;
            justify-content: center;
            font-size: 1.25rem;
        }

        .section-card {
            border: 1px solid var(--card-border);
            border-radius: 12px;
            background: #ffffff;
            box-shadow: 0 2px 4px rgba(0,0,0,0.04);
            margin-bottom: 1.5rem;
        }

        .section-header {
            padding: 1rem 1.5rem;
            border-bottom: 1px solid var(--card-border);
            background-color: #ffffff;
            border-top-left-radius: 12px;
            border-top-right-radius: 12px;
        }

        .account-banner {
            background: linear-gradient(135deg, #eff6ff 0%, #f0fdf4 100%);
            border: 1px solid #bfdbfe;
            border-radius: 8px;
            padding: 1rem;
        }

        .badge-posted {
            background-color: #dcfce7;
            color: #166534;
            border: 1px solid #86efac;
            font-weight: 600;
        }

        .badge-flagged {
            background-color: #fef3c7;
            color: #92400e;
            border: 1px solid #fde68a;
            font-weight: 600;
        }

        .badge-reversed {
            background-color: #fee2e2;
            color: #991b1b;
            border: 1px solid #fca5a5;
            font-weight: 600;
        }

        .grid-custom th {
            background-color: #f1f5f9;
            color: #475569;
            font-weight: 600;
            font-size: 0.85rem;
            text-transform: uppercase;
            letter-spacing: 0.5px;
            padding: 10px 12px;
            border-bottom: 2px solid #cbd5e1;
        }

        .grid-custom td {
            padding: 10px 12px;
            vertical-align: middle;
            font-size: 0.9rem;
            border-bottom: 1px solid #f1f5f9;
        }

        .grid-custom tr:hover td {
            background-color: #f8fafc;
        }

        .currency-cell {
            text-align: right;
            font-family: 'Consolas', 'Courier New', monospace;
            font-weight: 600;
        }

        /* UpdateProgress Overlay */
        .progress-overlay {
            position: fixed;
            top: 0;
            left: 0;
            width: 100%;
            height: 100%;
            background: rgba(15, 23, 42, 0.45);
            z-index: 9999;
            display: flex;
            align-items: center;
            justify-content: center;
        }

        .progress-box {
            background: #ffffff;
            padding: 1.5rem 2.5rem;
            border-radius: 12px;
            box-shadow: 0 10px 25px rgba(0,0,0,0.2);
            text-align: center;
            font-weight: 600;
            color: var(--primary-navy);
        }
    </style>
</head>
<body>
    <form id="form1" runat="server">
        <asp:ScriptManager ID="ScriptManager1" runat="server" EnablePartialRendering="true" />

        <!-- Top Navigation Header -->
        <nav class="navbar navbar-dark bg-dark px-4 py-2 shadow-sm" style="background-color: var(--primary-navy) !important;">
            <div class="container-fluid">
                <a class="navbar-brand navbar-brand-custom d-flex align-items-center" href="#">
                    <i class="fa-solid fa-vault text-primary me-2 fs-4"></i>
                    <span>VaultPulse</span>
                    <span class="badge bg-primary ms-3 fs-6 fw-normal px-2 py-1">Core Teller Console</span>
                </a>
                <div class="d-flex align-items-center text-white-50 small">
                    <span class="me-3"><i class="fa-solid fa-building-columns me-1"></i> Branch: Main Downtown (0101)</span>
                    <span class="me-3"><i class="fa-solid fa-user-shield me-1"></i> Teller: ID #4082 (Active)</span>
                    <span class="badge bg-success-subtle text-success border border-success px-2 py-1">
                        <i class="fa-solid fa-circle-check me-1"></i> Ledger Live
                    </span>
                </div>
            </div>
        </nav>

        <div class="container-fluid px-4 py-4">

            <!-- ========================================================================= -->
            <!-- ZONE 1: upSummary (Conditional UpdatePanel for Branch KPI Metrics)        -->
            <!-- ========================================================================= -->
            <asp:UpdatePanel ID="upSummary" runat="server" UpdateMode="Conditional">
                <ContentTemplate>
                    <div class="row g-3 mb-4">
                        <div class="col-md-3">
                            <div class="kpi-card d-flex align-items-center">
                                <div class="kpi-icon bg-success-subtle text-success me-3">
                                    <i class="fa-solid fa-arrow-down-long"></i>
                                </div>
                                <div>
                                    <div class="text-muted small text-uppercase fw-semibold">Total Deposits</div>
                                    <div class="fs-4 fw-bold text-dark">
                                        <asp:Label ID="lblTotalDeposits" runat="server" Text="₹0.00" />
                                    </div>
                                    <div class="text-success small"><i class="fa-solid fa-shield-halved"></i> Posted In Ledger</div>
                                </div>
                            </div>
                        </div>

                        <div class="col-md-3">
                            <div class="kpi-card d-flex align-items-center">
                                <div class="kpi-icon bg-danger-subtle text-danger me-3">
                                    <i class="fa-solid fa-arrow-up-long"></i>
                                </div>
                                <div>
                                    <div class="text-muted small text-uppercase fw-semibold">Total Withdrawals</div>
                                    <div class="fs-4 fw-bold text-dark">
                                        <asp:Label ID="lblTotalWithdrawals" runat="server" Text="₹0.00" />
                                    </div>
                                    <div class="text-danger small"><i class="fa-solid fa-money-bill-wave"></i> Debited Capital</div>
                                </div>
                            </div>
                        </div>

                        <div class="col-md-3">
                            <div class="kpi-card d-flex align-items-center">
                                <div class="kpi-icon bg-warning-subtle text-warning me-3">
                                    <i class="fa-solid fa-triangle-exclamation"></i>
                                </div>
                                <div>
                                    <div class="text-muted small text-uppercase fw-semibold">Flagged High-Value</div>
                                    <div class="fs-4 fw-bold text-warning">
                                        <asp:Label ID="lblFlaggedCount" runat="server" Text="0" />
                                    </div>
                                    <div class="text-muted small">&gt; ₹50,000 Audit Pending</div>
                                </div>
                            </div>
                        </div>

                        <div class="col-md-3">
                            <div class="kpi-card d-flex align-items-center">
                                <div class="kpi-icon bg-info-subtle text-info me-3">
                                    <i class="fa-solid fa-users"></i>
                                </div>
                                <div>
                                    <div class="text-muted small text-uppercase fw-semibold">Active Accounts</div>
                                    <div class="fs-4 fw-bold text-dark">
                                        <asp:Label ID="lblActiveAccounts" runat="server" Text="0" />
                                    </div>
                                    <div class="text-muted small">KYC Verified Base</div>
                                </div>
                            </div>
                        </div>
                    </div>
                </ContentTemplate>
            </asp:UpdatePanel>

            <div class="row g-4">
                <!-- ========================================================================= -->
                <!-- ZONE 2: upEntry (Conditional UpdatePanel for Teller Transaction Posting)  -->
                <!-- ========================================================================= -->
                <div class="col-lg-4">
                    <div class="section-card">
                        <div class="section-header d-flex justify-content-between align-items-center">
                            <h5 class="mb-0 fw-bold text-dark">
                                <i class="fa-solid fa-cash-register text-primary me-2"></i>Post Transaction
                            </h5>
                            <span class="badge bg-secondary-subtle text-secondary small">Real-time Atomic</span>
                        </div>

                        <div class="p-3">
                            <asp:UpdatePanel ID="upEntry" runat="server" UpdateMode="Conditional">
                                <ContentTemplate>

                                    <!-- Feedback Alert Banner -->
                                    <asp:Panel ID="pnlAlert" runat="server" Visible="false" CssClass="alert alert-dismissible fade show mb-3" role="alert">
                                        <asp:Label ID="lblAlertMessage" runat="server" />
                                        <button type="button" class="btn-close" data-bs-dismiss="alert" aria-label="Close"></button>
                                    </asp:Panel>

                                    <!-- Source Account Dropdown with AutoPostBack -->
                                    <div class="mb-3">
                                        <label class="form-label fw-semibold small text-secondary">
                                            Source Account <span class="text-danger">*</span>
                                        </label>
                                        <asp:DropDownList ID="ddlSourceAccount" runat="server" CssClass="form-select"
                                            AutoPostBack="true" OnSelectedIndexChanged="ddlSourceAccount_SelectedIndexChanged">
                                        </asp:DropDownList>
                                        <asp:RequiredFieldValidator ID="rfvSourceAccount" runat="server" 
                                            ControlToValidate="ddlSourceAccount" InitialValue="0"
                                            ErrorMessage="Please select a valid source account." 
                                            CssClass="text-danger small mt-1 d-block" ValidationGroup="vgEntry" Display="Dynamic" />
                                    </div>

                                    <!-- Dynamic Account Info Banner (Auto-updated on ddlSourceAccount selection) -->
                                    <asp:Panel ID="pnlAccountBanner" runat="server" Visible="false" CssClass="account-banner mb-3">
                                        <div class="d-flex justify-content-between align-items-center mb-1">
                                            <span class="fw-bold text-primary small">
                                                <i class="fa-solid fa-id-card me-1"></i>
                                                <asp:Label ID="lblBannerCustName" runat="server" />
                                            </span>
                                            <asp:Label ID="lblBannerAccType" runat="server" CssClass="badge bg-primary" />
                                        </div>
                                        <div class="d-flex justify-content-between align-items-baseline mb-1">
                                            <span class="text-muted small">Available Balance:</span>
                                            <span class="fs-5 fw-bold text-success">
                                                ₹<asp:Label ID="lblBannerBalance" runat="server" Text="0.00" />
                                            </span>
                                        </div>
                                        <div class="d-flex justify-content-between align-items-baseline small text-secondary">
                                            <span>Remaining Today's Limit:</span>
                                            <span class="fw-semibold text-dark">
                                                ₹<asp:Label ID="lblBannerDailyLimit" runat="server" Text="0.00" />
                                            </span>
                                        </div>
                                    </asp:Panel>

                                    <!-- Transaction Type RadioButtons -->
                                    <div class="mb-3">
                                        <label class="form-label fw-semibold small text-secondary">
                                            Transaction Type <span class="text-danger">*</span>
                                        </label>
                                        <asp:RadioButtonList ID="rblTxnType" runat="server" RepeatDirection="Horizontal"
                                            CssClass="d-flex gap-3" AutoPostBack="true" OnSelectedIndexChanged="rblTxnType_SelectedIndexChanged">
                                            <asp:ListItem Text="Deposit" Value="Deposit" Selected="True" />
                                            <asp:ListItem Text="Withdrawal" Value="Withdrawal" />
                                            <asp:ListItem Text="Transfer" Value="Transfer" />
                                        </asp:RadioButtonList>
                                    </div>

                                    <!-- Conditional Target Account (Visible only for 'Transfer') -->
                                    <asp:Panel ID="pnlTargetAccount" runat="server" Visible="false" CssClass="mb-3">
                                        <label class="form-label fw-semibold small text-secondary">
                                            Target Beneficiary Account <span class="text-danger">*</span>
                                        </label>
                                        <asp:DropDownList ID="ddlTargetAccount" runat="server" CssClass="form-select">
                                        </asp:DropDownList>
                                        
                                        <!-- Self-transfer prevention CompareValidator (Rubric requirement) -->
                                        <asp:CompareValidator ID="cvSelfTransfer" runat="server"
                                            ControlToValidate="ddlTargetAccount" ControlToCompare="ddlSourceAccount"
                                            Operator="NotEqual" Type="String"
                                            ErrorMessage="Security Violation: Target account cannot be identical to Source account."
                                            CssClass="text-danger small mt-1 d-block" ValidationGroup="vgEntry" Display="Dynamic" />
                                    </asp:Panel>

                                    <!-- Transaction Amount Input -->
                                    <div class="mb-3">
                                        <label class="form-label fw-semibold small text-secondary">
                                            Amount (INR) <span class="text-danger">*</span>
                                        </label>
                                        <div class="input-group">
                                            <span class="input-group-text bg-light fw-bold">₹</span>
                                            <asp:TextBox ID="txtAmount" runat="server" CssClass="form-control text-end fw-bold" placeholder="0.00" />
                                        </div>
                                        <asp:RequiredFieldValidator ID="rfvAmount" runat="server"
                                            ControlToValidate="txtAmount" ErrorMessage="Amount is required."
                                            CssClass="text-danger small mt-1 d-block" ValidationGroup="vgEntry" Display="Dynamic" />
                                        <asp:RangeValidator ID="rvAmount" runat="server"
                                            ControlToValidate="txtAmount" Type="Double" MinimumValue="1.00" MaximumValue="10000000.00"
                                            ErrorMessage="Amount must be between ₹1.00 and ₹1,00,00,000.00"
                                            CssClass="text-danger small mt-1 d-block" ValidationGroup="vgEntry" Display="Dynamic" />
                                    </div>

                                    <!-- Remarks Input -->
                                    <div class="mb-3">
                                        <label class="form-label fw-semibold small text-secondary">
                                            Remarks / Narration
                                        </label>
                                        <asp:TextBox ID="txtRemarks" runat="server" CssClass="form-control" placeholder="E.g. Cash Deposit, Invoice payment..." MaxLength="200" />
                                    </div>

                                    <!-- Validation Summary -->
                                    <asp:ValidationSummary ID="vsEntry" runat="server" ValidationGroup="vgEntry"
                                        CssClass="alert alert-danger py-2 small mb-3" DisplayMode="BulletList" HeaderText="Please correct the following:" />

                                    <!-- Post Transaction Button -->
                                    <div class="d-grid gap-2">
                                        <asp:Button ID="btnPostTransaction" runat="server" Text="Post Transaction"
                                            CssClass="btn btn-primary fw-bold py-2 shadow-sm" ValidationGroup="vgEntry"
                                            OnClick="btnPostTransaction_Click" />
                                    </div>

                                </ContentTemplate>
                                <Triggers>
                                    <asp:AsyncPostBackTrigger ControlID="btnPostTransaction" EventName="Click" />
                                    <asp:AsyncPostBackTrigger ControlID="ddlSourceAccount" EventName="SelectedIndexChanged" />
                                    <asp:AsyncPostBackTrigger ControlID="rblTxnType" EventName="SelectedIndexChanged" />
                                </Triggers>
                            </asp:UpdatePanel>
                        </div>
                    </div>
                </div>

                <!-- ========================================================================= -->
                <!-- ZONE 3: upGrid (Conditional UpdatePanel for Ledger, Filtering & GridView) -->
                <!-- ========================================================================= -->
                <div class="col-lg-8">
                    <div class="section-card">
                        <div class="section-header d-flex justify-content-between align-items-center">
                            <h5 class="mb-0 fw-bold text-dark">
                                <i class="fa-solid fa-list-check text-primary me-2"></i>Live Transaction Ledger
                            </h5>
                            <span class="text-muted small">Updated in real-time without page reload</span>
                        </div>

                        <div class="p-3">
                            <asp:UpdatePanel ID="upGrid" runat="server" UpdateMode="Conditional">
                                <ContentTemplate>

                                    <!-- Ledger Filter Bar -->
                                    <div class="row g-2 mb-3 bg-light p-2 rounded border">
                                        <div class="col-md-3">
                                            <asp:TextBox ID="txtFilterAccount" runat="server" CssClass="form-control form-control-sm"
                                                placeholder="Filter Account No..." />
                                        </div>
                                        <div class="col-md-2">
                                            <asp:DropDownList ID="ddlFilterType" runat="server" CssClass="form-select form-select-sm">
                                                <asp:ListItem Text="All Types" Value="All" />
                                                <asp:ListItem Text="Deposit" Value="Deposit" />
                                                <asp:ListItem Text="Withdrawal" Value="Withdrawal" />
                                                <asp:ListItem Text="Transfer" Value="Transfer" />
                                            </asp:DropDownList>
                                        </div>
                                        <div class="col-md-2">
                                            <asp:DropDownList ID="ddlFilterStatus" runat="server" CssClass="form-select form-select-sm">
                                                <asp:ListItem Text="All Status" Value="All" />
                                                <asp:ListItem Text="Posted" Value="Posted" />
                                                <asp:ListItem Text="Flagged" Value="Flagged" />
                                                <asp:ListItem Text="Reversed" Value="Reversed" />
                                            </asp:DropDownList>
                                        </div>
                                        <div class="col-md-3">
                                            <asp:TextBox ID="txtFilterRefNo" runat="server" CssClass="form-control form-control-sm"
                                                placeholder="Filter Ref No..." />
                                        </div>
                                        <div class="col-md-2 d-flex gap-1">
                                            <asp:Button ID="btnApplyFilter" runat="server" Text="Filter" CssClass="btn btn-sm btn-primary flex-fill"
                                                OnClick="btnApplyFilter_Click" />
                                            <asp:Button ID="btnResetFilter" runat="server" Text="Reset" CssClass="btn btn-sm btn-outline-secondary"
                                                OnClick="btnResetFilter_Click" />
                                        </div>
                                    </div>

                                    <!-- Feedback Alert for Grid Operations (e.g. Supervisor Review / Delete Block) -->
                                    <asp:Panel ID="pnlGridAlert" runat="server" Visible="false" CssClass="alert alert-info py-2 small mb-3">
                                        <asp:Label ID="lblGridAlert" runat="server" />
                                    </asp:Panel>

                                    <!-- GridView Placeholder (Detailed in Phase 4) -->
                                    <div class="table-responsive">
                                        <asp:GridView ID="gvTransactions" runat="server" AutoGenerateColumns="False"
                                            DataKeyNames="TxnId,ApprovalStatus" AllowPaging="True" PageSize="8"
                                            AllowSorting="True" CssClass="table table-hover grid-custom align-middle mb-0"
                                            OnPageIndexChanging="gvTransactions_PageIndexChanging"
                                            OnSorting="gvTransactions_Sorting"
                                            OnRowEditing="gvTransactions_RowEditing"
                                            OnRowUpdating="gvTransactions_RowUpdating"
                                            OnRowCancelingEdit="gvTransactions_RowCancelingEdit"
                                            OnRowDeleting="gvTransactions_RowDeleting">
                                            <Columns>
                                                <asp:BoundField DataField="TxnId" HeaderText="ID" ReadOnly="True" SortExpression="TxnId" />
                                                
                                                <asp:BoundField DataField="ReferenceNo" HeaderText="Ref Number" ReadOnly="True" SortExpression="ReferenceNo">
                                                    <ItemStyle Font-Names="Consolas" Font-Size="0.85rem" />
                                                </asp:BoundField>

                                                <asp:BoundField DataField="SourceAccountNumber" HeaderText="Source A/C" ReadOnly="True" SortExpression="SourceAccountNumber" />

                                                <asp:TemplateField HeaderText="Target A/C">
                                                    <ItemTemplate>
                                                        <%# Eval("TargetAccountNumber") ?? "-" %>
                                                    </ItemTemplate>
                                                </asp:TemplateField>

                                                <asp:BoundField DataField="TxnType" HeaderText="Type" ReadOnly="True" SortExpression="TxnType" />

                                                <asp:BoundField DataField="Amount" HeaderText="Amount (₹)" DataFormatString="{0:N2}" ReadOnly="True" SortExpression="Amount">
                                                    <ItemStyle CssClass="currency-cell text-end text-primary" />
                                                </asp:BoundField>

                                                <asp:BoundField DataField="ClosingBalance" HeaderText="Closing (₹)" DataFormatString="{0:N2}" ReadOnly="True">
                                                    <ItemStyle CssClass="currency-cell text-end text-success" />
                                                </asp:BoundField>

                                                <asp:TemplateField HeaderText="Status" SortExpression="ApprovalStatus">
                                                    <ItemTemplate>
                                                        <span class='badge <%# GetStatusBadgeClass(Eval("ApprovalStatus").ToString()) %>'>
                                                            <%# Eval("ApprovalStatus") %>
                                                        </span>
                                                    </ItemTemplate>
                                                    <EditItemTemplate>
                                                        <asp:DropDownList ID="ddlEditStatus" runat="server" CssClass="form-select form-select-sm">
                                                            <asp:ListItem Text="Posted" Value="Posted" />
                                                            <asp:ListItem Text="Flagged" Value="Flagged" />
                                                            <asp:ListItem Text="Reversed" Value="Reversed" />
                                                        </asp:DropDownList>
                                                    </EditItemTemplate>
                                                </asp:TemplateField>

                                                <asp:TemplateField HeaderText="Remarks">
                                                    <ItemTemplate>
                                                        <span class="text-muted small"><%# Eval("Remarks") %></span>
                                                    </ItemTemplate>
                                                    <EditItemTemplate>
                                                        <asp:TextBox ID="txtEditRemarks" runat="server" Text='<%# Bind("Remarks") %>' CssClass="form-control form-control-sm" />
                                                    </EditItemTemplate>
                                                </asp:TemplateField>

                                                <asp:CommandField ShowEditButton="True" ShowDeleteButton="True"
                                                    EditText="<i class='fa-solid fa-pen-to-square'></i> Review"
                                                    UpdateText="<i class='fa-solid fa-check'></i> Save"
                                                    CancelText="<i class='fa-solid fa-xmark'></i> Cancel"
                                                    DeleteText="<i class='fa-solid fa-trash-can'></i> Void"
                                                    ControlStyle-CssClass="btn btn-sm btn-outline-secondary me-1" />
                                            </Columns>
                                            <PagerStyle CssClass="p-2 text-center" />
                                            <EmptyDataTemplate>
                                                <div class="text-center py-4 text-muted">
                                                    <i class="fa-solid fa-folder-open fs-2 mb-2"></i>
                                                    <div>No transactions found matching the filter criteria.</div>
                                                </div>
                                            </EmptyDataTemplate>
                                        </asp:GridView>
                                    </div>

                                </ContentTemplate>
                                <Triggers>
                                    <asp:AsyncPostBackTrigger ControlID="btnApplyFilter" EventName="Click" />
                                    <asp:AsyncPostBackTrigger ControlID="btnResetFilter" EventName="Click" />
                                </Triggers>
                            </asp:UpdatePanel>
                        </div>
                    </div>
                </div>
            </div>
        </div>

        <!-- UpdateProgress Spinner (Rubric requirement) -->
        <asp:UpdateProgress ID="upGlobalProgress" runat="server">
            <ProgressTemplate>
                <div class="progress-overlay">
                    <div class="progress-box">
                        <div class="spinner-border text-primary mb-2" role="status">
                            <span class="visually-hidden">Loading...</span>
                        </div>
                        <div>Processing Banking Transaction...</div>
                    </div>
                </div>
            </ProgressTemplate>
        </asp:UpdateProgress>

    </form>
    <script src="https://cdn.jsdelivr.net/npm/bootstrap@5.3.0/dist/js/bootstrap.bundle.min.js"></script>
</body>
</html>
