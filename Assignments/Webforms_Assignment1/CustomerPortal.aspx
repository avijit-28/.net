<%@ Page Title="Customer Self-Service Portal" Language="C#" MasterPageFile="~/Site.Master" AutoEventWireup="true" CodeBehind="CustomerPortal.aspx.cs" Inherits="Webforms_Assignment1.CustomerPortal" %>

<asp:Content ID="BodyContent" ContentPlaceHolderID="MainContent" runat="server">
    <div class="py-2">
        <div class="d-flex flex-wrap justify-content-between align-items-center mb-3 pb-2 border-bottom">
            <div>
                <h4 class="fw-bold mb-1 text-dark">
                    <i class="bi bi-wallet2 me-2 text-primary"></i>Customer Self-Service Portal
                </h4>
                <p class="text-muted small mb-0">View your personal accounts, check balances, and initiate intra-bank fund transfers.</p>
            </div>
            <div>
                <span class="badge bg-white text-dark border px-3 py-2 shadow-sm font-mono">
                    Customer: <asp:Label ID="lblCustomerName" runat="server" />
                </span>
            </div>
        </div>

        <!-- Own Accounts Summary -->
        <div class="card border-0 shadow-sm rounded-3 mb-4">
            <div class="card-header bg-white py-3 border-bottom d-flex justify-content-between align-items-center">
                <h6 class="mb-0 fw-bold text-dark"><i class="bi bi-bank2 me-2 text-primary"></i>My Accounts</h6>
                <span class="badge bg-success-subtle text-success border border-success-subtle font-mono">
                    Total Balance: &#8377;<asp:Label ID="lblTotalBalance" runat="server" Text="0.00" />
                </span>
            </div>
            <div class="card-body p-0">
                <div class="table-responsive">
                    <asp:GridView ID="gvMyAccounts" runat="server" AutoGenerateColumns="false"
                        CssClass="table table-hover align-middle mb-0" GridLines="None"
                        EmptyDataText="No accounts linked to your profile.">
                        <Columns>
                            <asp:BoundField DataField="AccountNumber" HeaderText="Account Number" ItemStyle-CssClass="font-mono fw-semibold" />
                            <asp:BoundField DataField="AccountType" HeaderText="Type" />
                            <asp:BoundField DataField="BranchCode" HeaderText="Branch" ItemStyle-CssClass="font-mono small" />
                            <asp:BoundField DataField="Balance" HeaderText="Balance (&#8377;)" DataFormatString="{0:N2}" ItemStyle-CssClass="font-mono text-end fw-bold text-success" HeaderStyle-CssClass="text-end" />
                            <asp:BoundField DataField="AvailableBalance" HeaderText="Available (&#8377;)" DataFormatString="{0:N2}" ItemStyle-CssClass="font-mono text-end" HeaderStyle-CssClass="text-end" />
                            <asp:BoundField DataField="DailyWithdrawalLimit" HeaderText="Daily Limit (&#8377;)" DataFormatString="{0:N2}" ItemStyle-CssClass="font-mono text-end small" HeaderStyle-CssClass="text-end" />
                            <asp:TemplateField HeaderText="Status">
                                <ItemTemplate>
                                    <span class='<%# Eval("AccountStatus").ToString() == "Active" ? "badge bg-success-subtle text-success border border-success-subtle" : "badge bg-danger-subtle text-danger border border-danger-subtle" %>'>
                                        <%# Eval("AccountStatus") %>
                                    </span>
                                </ItemTemplate>
                            </asp:TemplateField>
                        </Columns>
                    </asp:GridView>
                </div>
            </div>
        </div>

        <div class="row g-4">
            <!-- Self-Service Transfer Form (Transfer ONLY) -->
            <div class="col-lg-5">
                <div class="card border-0 shadow-sm rounded-3">
                    <div class="card-header bg-white py-3 border-bottom d-flex justify-content-between align-items-center">
                        <h6 class="mb-0 fw-bold text-dark"><i class="bi bi-send me-2 text-primary"></i>Intra-Bank Fund Transfer</h6>
                        <span class="badge bg-light text-muted border font-mono small">Self-Service</span>
                    </div>
                    <div class="card-body">
                        <asp:Panel ID="pnlTransferAlert" runat="server" Visible="false" CssClass="alert mb-3">
                            <asp:Label ID="lblTransferAlert" runat="server" />
                        </asp:Panel>

                        <asp:HiddenField ID="hfIdempotencyKey" runat="server" />

                        <div class="mb-3">
                            <label class="form-label fw-semibold small">From My Account</label>
                            <asp:DropDownList ID="ddlSourceAccount" runat="server" CssClass="form-select" />
                            <asp:RequiredFieldValidator ID="rfvSource" runat="server" ControlToValidate="ddlSourceAccount"
                                InitialValue="" ErrorMessage="Please select your source account."
                                CssClass="text-danger small vp-val-msg" Display="Dynamic" ValidationGroup="CustTransfer" />
                        </div>

                        <div class="mb-3">
                            <label class="form-label fw-semibold small">To Beneficiary Account</label>
                            <asp:DropDownList ID="ddlTargetAccount" runat="server" CssClass="form-select" />
                            <asp:RequiredFieldValidator ID="rfvTarget" runat="server" ControlToValidate="ddlTargetAccount"
                                InitialValue="" ErrorMessage="Please select a beneficiary account."
                                CssClass="text-danger small vp-val-msg" Display="Dynamic" ValidationGroup="CustTransfer" />
                            <asp:CompareValidator ID="cvSelfTransfer" runat="server"
                                ControlToValidate="ddlTargetAccount" ControlToCompare="ddlSourceAccount"
                                Operator="NotEqual" Type="String"
                                ErrorMessage="Source and beneficiary accounts cannot be the same."
                                CssClass="text-danger small vp-val-msg" Display="Dynamic" ValidationGroup="CustTransfer" />
                        </div>

                        <div class="mb-3">
                            <label class="form-label fw-semibold small">Amount (&#8377; INR)</label>
                            <asp:TextBox ID="txtAmount" runat="server" CssClass="form-control font-mono" placeholder="0.00" />
                            <asp:RequiredFieldValidator ID="rfvAmount" runat="server" ControlToValidate="txtAmount"
                                ErrorMessage="Amount is required." CssClass="text-danger small vp-val-msg"
                                Display="Dynamic" ValidationGroup="CustTransfer" />
                            <asp:RegularExpressionValidator ID="revAmount" runat="server" ControlToValidate="txtAmount"
                                ValidationExpression="^\d+(\.\d{1,4})?$"
                                ErrorMessage="Enter a valid positive amount (up to 4 decimals)."
                                CssClass="text-danger small vp-val-msg" Display="Dynamic" ValidationGroup="CustTransfer" />
                        </div>

                        <div class="mb-3">
                            <label class="form-label fw-semibold small">Remarks</label>
                            <asp:TextBox ID="txtRemarks" runat="server" CssClass="form-control" MaxLength="200" placeholder="Transfer note (optional)" />
                        </div>

                        <div class="d-grid">
                            <asp:Button ID="btnTransfer" runat="server" Text="Send Fund Transfer"
                                CssClass="btn btn-primary fw-semibold py-2" ValidationGroup="CustTransfer"
                                OnClick="btnTransfer_Click" />
                        </div>
                    </div>
                </div>
            </div>

            <!-- Own Transactions History -->
            <div class="col-lg-7">
                <div class="card border-0 shadow-sm rounded-3 mb-4">
                    <div class="card-header bg-white py-3 border-bottom d-flex justify-content-between align-items-center">
                        <h6 class="mb-0 fw-bold text-dark"><i class="bi bi-clock-history me-2 text-primary"></i>My Transaction History</h6>
                        <asp:Button ID="btnRefreshTxns" runat="server" Text="Refresh" CssClass="btn btn-sm btn-outline-secondary" OnClick="btnRefreshTxns_Click" CausesValidation="false" />
                    </div>
                    <div class="card-body p-0">
                        <div class="table-responsive">
                            <asp:GridView ID="gvMyTransactions" runat="server" AutoGenerateColumns="false"
                                AllowPaging="true" PageSize="10"
                                CssClass="table table-hover table-sm align-middle mb-0" GridLines="None"
                                OnPageIndexChanging="gvMyTransactions_PageIndexChanging"
                                EmptyDataText="No transactions found for your accounts.">
                                <Columns>
                                    <asp:BoundField DataField="ReferenceNo" HeaderText="Reference" ItemStyle-CssClass="font-mono small fw-semibold" />
                                    <asp:BoundField DataField="TxnType" HeaderText="Type" ItemStyle-CssClass="small" />
                                    <asp:BoundField DataField="SourceAccountNumber" HeaderText="From" ItemStyle-CssClass="font-mono small" />
                                    <asp:BoundField DataField="TargetAccountNumber" HeaderText="To" ItemStyle-CssClass="font-mono small" NullDisplayText="-" />
                                    <asp:BoundField DataField="Amount" HeaderText="Amount (&#8377;)" DataFormatString="{0:N2}" ItemStyle-CssClass="font-mono text-end fw-semibold" HeaderStyle-CssClass="text-end" />
                                    <asp:BoundField DataField="TransactionStatus" HeaderText="Status" ItemStyle-CssClass="small" />
                                    <asp:BoundField DataField="CreatedAtUtc" HeaderText="UTC Date" DataFormatString="{0:MM-dd HH:mm}" ItemStyle-CssClass="font-mono small" />
                                </Columns>
                            </asp:GridView>
                        </div>
                    </div>
                </div>
            </div>
        </div>

        <!-- Open New Bank Account (KYC Application -> Bank Manager Approval) -->
        <div class="card border-0 shadow-sm rounded-3 mt-4">
            <div class="card-header bg-white py-3 border-bottom d-flex flex-wrap justify-content-between align-items-center gap-2">
                <div>
                    <h6 class="mb-0 fw-bold text-dark"><i class="bi bi-person-vcard me-2 text-primary"></i>Open New Bank Account (KYC Application)</h6>
                    <small class="text-muted">Submit your KYC details. Your bank account will be activated once approved by the Branch Manager.</small>
                </div>
                <span class="badge bg-warning-subtle text-warning-emphasis border border-warning-subtle">Requires Bank Manager Approval</span>
            </div>
            <div class="card-body">
                <asp:Panel ID="pnlAccReqAlert" runat="server" Visible="false" CssClass="alert mb-3">
                    <asp:Label ID="lblAccReqAlert" runat="server" />
                </asp:Panel>

                <div class="row g-3">
                    <div class="col-md-4 col-sm-6">
                        <label class="form-label fw-semibold small">Full Name <span class="text-danger">*</span></label>
                        <asp:TextBox ID="txtReqFullName" runat="server" CssClass="form-control" MaxLength="100" placeholder="As per Aadhaar/PAN" />
                        <asp:RequiredFieldValidator ID="rfvReqName" runat="server" ControlToValidate="txtReqFullName"
                            ErrorMessage="Full name is required." CssClass="text-danger small vp-val-msg" Display="Dynamic" ValidationGroup="CustOpenAcc" />
                    </div>

                    <div class="col-md-4 col-sm-6">
                        <label class="form-label fw-semibold small">Date of Birth <span class="text-danger">*</span></label>
                        <asp:TextBox ID="txtReqDob" runat="server" CssClass="form-control" TextMode="Date" />
                        <asp:RequiredFieldValidator ID="rfvReqDob" runat="server" ControlToValidate="txtReqDob"
                            ErrorMessage="Date of birth is required." CssClass="text-danger small vp-val-msg" Display="Dynamic" ValidationGroup="CustOpenAcc" />
                    </div>

                    <div class="col-md-4 col-sm-6">
                        <label class="form-label fw-semibold small">Gender <span class="text-danger">*</span></label>
                        <asp:DropDownList ID="ddlReqGender" runat="server" CssClass="form-select">
                            <asp:ListItem Text="Male" Value="Male" />
                            <asp:ListItem Text="Female" Value="Female" />
                            <asp:ListItem Text="Other" Value="Other" />
                        </asp:DropDownList>
                    </div>

                    <div class="col-md-4 col-sm-6">
                        <label class="form-label fw-semibold small">Aadhaar Number (12 Digits) <span class="text-danger">*</span></label>
                        <asp:TextBox ID="txtReqAadhaar" runat="server" CssClass="form-control font-mono" MaxLength="12" placeholder="123456789012" />
                        <asp:RequiredFieldValidator ID="rfvReqAadhaar" runat="server" ControlToValidate="txtReqAadhaar"
                            ErrorMessage="Aadhaar number is required." CssClass="text-danger small vp-val-msg" Display="Dynamic" ValidationGroup="CustOpenAcc" />
                        <asp:RegularExpressionValidator ID="revReqAadhaar" runat="server" ControlToValidate="txtReqAadhaar"
                            ValidationExpression="^[0-9]{12}$" ErrorMessage="Enter a valid 12-digit Aadhaar number."
                            CssClass="text-danger small vp-val-msg" Display="Dynamic" ValidationGroup="CustOpenAcc" />
                    </div>

                    <div class="col-md-4 col-sm-6">
                        <label class="form-label fw-semibold small">PAN Number <span class="text-danger">*</span></label>
                        <asp:TextBox ID="txtReqPAN" runat="server" CssClass="form-control font-mono text-uppercase" MaxLength="10" placeholder="ABCDE1234F" />
                        <asp:RequiredFieldValidator ID="rfvReqPAN" runat="server" ControlToValidate="txtReqPAN"
                            ErrorMessage="PAN number is required." CssClass="text-danger small vp-val-msg" Display="Dynamic" ValidationGroup="CustOpenAcc" />
                        <asp:RegularExpressionValidator ID="revReqPAN" runat="server" ControlToValidate="txtReqPAN"
                            ValidationExpression="^[A-Za-z]{5}[0-9]{4}[A-Za-z]{1}$" ErrorMessage="Format: 5 letters, 4 digits, 1 letter."
                            CssClass="text-danger small vp-val-msg" Display="Dynamic" ValidationGroup="CustOpenAcc" />
                    </div>

                    <div class="col-md-4 col-sm-6">
                        <label class="form-label fw-semibold small">Phone / Mobile Number <span class="text-danger">*</span></label>
                        <asp:TextBox ID="txtReqMobile" runat="server" CssClass="form-control font-mono" MaxLength="10" placeholder="9876543210" />
                        <asp:RequiredFieldValidator ID="rfvReqMobile" runat="server" ControlToValidate="txtReqMobile"
                            ErrorMessage="Mobile number is required." CssClass="text-danger small vp-val-msg" Display="Dynamic" ValidationGroup="CustOpenAcc" />
                        <asp:RegularExpressionValidator ID="revReqMobile" runat="server" ControlToValidate="txtReqMobile"
                            ValidationExpression="^[6-9][0-9]{9}$" ErrorMessage="Enter a valid 10-digit mobile number."
                            CssClass="text-danger small vp-val-msg" Display="Dynamic" ValidationGroup="CustOpenAcc" />
                    </div>

                    <div class="col-md-4 col-sm-6">
                        <label class="form-label fw-semibold small">Email Address <span class="text-muted fw-normal">(Optional)</span></label>
                        <asp:TextBox ID="txtReqEmail" runat="server" CssClass="form-control" TextMode="Email" MaxLength="150" placeholder="name@example.com" />
                        <asp:RegularExpressionValidator ID="revReqEmail" runat="server" ControlToValidate="txtReqEmail"
                            ValidationExpression="^[^@\s]+@[^@\s]+\.[^@\s]+$" ErrorMessage="Enter a valid email address."
                            CssClass="text-danger small vp-val-msg" Display="Dynamic" ValidationGroup="CustOpenAcc" />
                    </div>

                    <div class="col-md-4 col-sm-6">
                        <label class="form-label fw-semibold small">Account Type <span class="text-danger">*</span></label>
                        <asp:DropDownList ID="ddlReqAccountType" runat="server" CssClass="form-select">
                            <asp:ListItem Text="Savings Account (Min Deposit Rs. 1,000)" Value="Savings" />
                            <asp:ListItem Text="Current Account (Min Deposit Rs. 5,000)" Value="Current" />
                        </asp:DropDownList>
                    </div>

                    <div class="col-md-4 col-sm-6">
                        <label class="form-label fw-semibold small">Home Branch <span class="text-danger">*</span></label>
                        <asp:DropDownList ID="ddlReqBranch" runat="server" CssClass="form-select">
                            <asp:ListItem Text="DEL-01 - Connaught Place, New Delhi" Value="DEL-01" />
                            <asp:ListItem Text="MUM-01 - Nariman Point, Mumbai" Value="MUM-01" />
                        </asp:DropDownList>
                    </div>

                    <div class="col-md-4 col-sm-6">
                        <label class="form-label fw-semibold small">Initial Deposit (&#8377; INR) <span class="text-danger">*</span></label>
                        <asp:TextBox ID="txtReqInitialDeposit" runat="server" CssClass="form-control font-mono" Text="1000.00" />
                        <asp:RequiredFieldValidator ID="rfvReqDep" runat="server" ControlToValidate="txtReqInitialDeposit"
                            ErrorMessage="Initial deposit is required." CssClass="text-danger small vp-val-msg" Display="Dynamic" ValidationGroup="CustOpenAcc" />
                        <asp:RegularExpressionValidator ID="revReqDep" runat="server" ControlToValidate="txtReqInitialDeposit"
                            ValidationExpression="^\d+(\.\d{1,2})?$" ErrorMessage="Enter valid deposit amount."
                            CssClass="text-danger small vp-val-msg" Display="Dynamic" ValidationGroup="CustOpenAcc" />
                    </div>

                    <div class="col-md-8">
                        <label class="form-label fw-semibold small">Bio / Occupation Details <span class="text-danger">*</span></label>
                        <asp:TextBox ID="txtReqBio" runat="server" CssClass="form-control" MaxLength="255" placeholder="e.g. Software Engineer at ABC Tech, Salaried" />
                        <asp:RequiredFieldValidator ID="rfvReqBio" runat="server" ControlToValidate="txtReqBio"
                            ErrorMessage="Bio / occupation details are required." CssClass="text-danger small vp-val-msg" Display="Dynamic" ValidationGroup="CustOpenAcc" />
                    </div>

                    <div class="col-12">
                        <label class="form-label fw-semibold small">Residential Address <span class="text-danger">*</span></label>
                        <asp:TextBox ID="txtReqAddress" runat="server" CssClass="form-control" MaxLength="300" placeholder="House No, Street, City, State, PIN Code" />
                        <asp:RequiredFieldValidator ID="rfvReqAddress" runat="server" ControlToValidate="txtReqAddress"
                            ErrorMessage="Residential address is required." CssClass="text-danger small vp-val-msg" Display="Dynamic" ValidationGroup="CustOpenAcc" />
                    </div>

                    <div class="col-12 d-flex justify-content-end">
                        <asp:Button ID="btnSubmitAccountReq" runat="server" Text="Submit Account Application for Manager Approval"
                            CssClass="btn btn-primary fw-semibold px-4 py-2" ValidationGroup="CustOpenAcc"
                            OnClick="btnSubmitAccountReq_Click" />
                    </div>
                </div>

                <!-- My Account Opening Applications -->
                <div class="mt-4 pt-3 border-top">
                    <h6 class="fw-bold text-dark mb-2"><i class="bi bi-card-checklist me-2 text-primary"></i>My Account Opening Applications</h6>
                    <div class="table-responsive">
                        <asp:GridView ID="gvMyAccountRequests" runat="server" AutoGenerateColumns="false"
                            CssClass="table table-hover table-sm align-middle mb-0" GridLines="None"
                            EmptyDataText="You have not submitted any bank account opening applications yet.">
                            <Columns>
                                <asp:BoundField DataField="RequestId" HeaderText="App #" ItemStyle-CssClass="font-mono small" />
                                <asp:BoundField DataField="AccountType" HeaderText="Type" />
                                <asp:BoundField DataField="BranchCode" HeaderText="Branch" ItemStyle-CssClass="font-mono small" />
                                <asp:BoundField DataField="InitialDeposit" HeaderText="Initial Deposit (&#8377;)" DataFormatString="{0:N2}" ItemStyle-CssClass="font-mono text-end" HeaderStyle-CssClass="text-end" />
                                <asp:TemplateField HeaderText="Status">
                                    <ItemTemplate>
                                        <span class='<%# Eval("RequestStatus").ToString() == "Approved" ? "badge bg-success-subtle text-success border border-success-subtle" : (Eval("RequestStatus").ToString() == "Pending" ? "badge bg-warning-subtle text-warning-emphasis border border-warning-subtle" : "badge bg-danger-subtle text-danger border border-danger-subtle") %>'>
                                            <%# Eval("RequestStatus").ToString() == "Pending" ? "Pending Manager Approval" : Eval("RequestStatus") %>
                                        </span>
                                    </ItemTemplate>
                                </asp:TemplateField>
                                <asp:BoundField DataField="CreatedAccountNumber" HeaderText="Account No" ItemStyle-CssClass="font-mono fw-semibold text-success" NullDisplayText="-" />
                                <asp:BoundField DataField="ReviewReason" HeaderText="Manager Remarks" ItemStyle-CssClass="small text-muted" NullDisplayText="-" />
                            </Columns>
                        </asp:GridView>
                    </div>
                </div>
            </div>
        </div>
    </div>

    <script type="text/javascript">
        function generateCustUuid() {
            if (window.crypto && typeof window.crypto.randomUUID === 'function') {
                return window.crypto.randomUUID();
            }
            return 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'.replace(/[xy]/g, function (c) {
                var r = Math.random() * 16 | 0, v = c === 'x' ? r : (r & 0x3 | 0x8);
                return v.toString(16);
            });
        }
        document.addEventListener('DOMContentLoaded', function () {
            var hf = document.getElementById('<%= hfIdempotencyKey.ClientID %>');
            if (hf && !hf.value) {
                hf.value = generateCustUuid();
            }
        });
    </script>
</asp:Content>
