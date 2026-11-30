<%@ Page Title="Supervisor Approval Queue" Language="C#" MasterPageFile="~/Site.Master" AutoEventWireup="true" CodeBehind="Approvals.aspx.cs" Inherits="Webforms_Assignment1.Approvals" %>

<asp:Content ID="BodyContent" ContentPlaceHolderID="MainContent" runat="server">
    <div class="py-2">
        <div class="d-flex flex-wrap justify-content-between align-items-center mb-3 pb-2 border-bottom">
            <div>
                <h4 class="fw-bold mb-1 text-dark">
                    <i class="bi bi-check2-square me-2 text-warning"></i>Maker-Checker Approval Queue
                </h4>
                <p class="text-muted small mb-0">Review high-value or risk-flagged transactions. Self-approval by the initiating maker is strictly blocked.</p>
            </div>
            <div>
                <asp:Button ID="btnRefresh" runat="server" Text="Refresh Queue" CssClass="btn btn-sm btn-outline-secondary" OnClick="btnRefresh_Click" CausesValidation="false" />
            </div>
        </div>

        <asp:Panel ID="pnlAlert" runat="server" Visible="false" CssClass="alert mb-3">
            <asp:Label ID="lblAlert" runat="server" />
        </asp:Panel>

        <!-- Decision Modal Panel -->
        <asp:Panel ID="pnlDecisionModal" runat="server" Visible="false" CssClass="modal d-block" style="background: rgba(0,0,0,0.45);">
            <div class="modal-dialog modal-dialog-centered">
                <div class="modal-content border-0 shadow">
                    <div class="modal-header bg-dark text-white">
                        <h6 class="modal-title fw-bold">
                            <i class="bi bi-shield-check text-warning me-2"></i>
                            <asp:Label ID="lblDecisionTitle" runat="server" Text="Confirm Decision" />
                        </h6>
                        <asp:Button ID="btnCloseDecision" runat="server" CssClass="btn-close btn-close-white" OnClick="btnCancelDecision_Click" CausesValidation="false" />
                    </div>
                    <div class="modal-body">
                        <asp:HiddenField ID="hfDecisionType" runat="server" Value="Txn" />
                        <asp:HiddenField ID="hfDecisionTxnId" runat="server" />
                        <asp:HiddenField ID="hfDecisionAction" runat="server" />
                        <p class="mb-2">
                            Transaction Reference: <strong class="font-mono"><asp:Label ID="lblDecisionRef" runat="server" /></strong>
                        </p>
                        <div class="mb-2">
                            <label class="form-label small fw-semibold">Mandatory Supervisor Reason</label>
                            <asp:TextBox ID="txtDecisionReason" runat="server" CssClass="form-control" MaxLength="250" placeholder="Enter approval/rejection justification..." />
                        </div>
                    </div>
                    <div class="modal-footer">
                        <asp:Button ID="btnCancelDecision" runat="server" Text="Cancel" CssClass="btn btn-outline-secondary btn-sm" OnClick="btnCancelDecision_Click" CausesValidation="false" />
                        <asp:Button ID="btnConfirmDecision" runat="server" Text="Submit Decision" CssClass="btn btn-primary btn-sm" OnClick="btnConfirmDecision_Click" CausesValidation="false" />
                    </div>
                </div>
            </div>
        </asp:Panel>

        <div class="card border-0 shadow-sm rounded-3">
            <div class="card-header bg-white py-3 border-bottom d-flex justify-content-between align-items-center">
                <h6 class="mb-0 fw-bold text-dark"><i class="bi bi-hourglass-split me-2 text-warning"></i>Pending Transactions</h6>
                <span class="badge bg-warning text-dark font-mono">
                    <asp:Label ID="lblPendingCount" runat="server" Text="0" /> Pending
                </span>
            </div>
            <div class="card-body p-0">
                <div class="table-responsive">
                    <asp:GridView ID="gvApprovals" runat="server" AutoGenerateColumns="false"
                        CssClass="table table-hover align-middle mb-0" GridLines="None"
                        OnRowCommand="gvApprovals_RowCommand"
                        EmptyDataText="No pending approvals in your queue.">
                        <Columns>
                            <asp:BoundField DataField="ReferenceNo" HeaderText="Reference" ItemStyle-CssClass="font-mono fw-semibold" />
                            <asp:BoundField DataField="TxnType" HeaderText="Type" />
                            <asp:BoundField DataField="SourceAccountNumber" HeaderText="Source" ItemStyle-CssClass="font-mono small" />
                            <asp:BoundField DataField="TargetAccountNumber" HeaderText="Target" ItemStyle-CssClass="font-mono small" NullDisplayText="-" />
                            <asp:BoundField DataField="Amount" HeaderText="Amount (&#8377;)" DataFormatString="{0:N2}" ItemStyle-CssClass="font-mono text-end fw-bold" HeaderStyle-CssClass="text-end" />
                            <asp:BoundField DataField="InitiatedByUsername" HeaderText="Maker" ItemStyle-CssClass="small fw-semibold" />
                            <asp:TemplateField HeaderText="Risk Flags">
                                <ItemTemplate>
                                    <span class="badge bg-warning-subtle text-dark border border-warning-subtle">
                                        <%# Eval("RiskStatus") %>
                                    </span>
                                    <div class="small text-muted"><%# Eval("RiskReason") %></div>
                                </ItemTemplate>
                            </asp:TemplateField>
                            <asp:BoundField DataField="CreatedAtUtc" HeaderText="Created (UTC)" DataFormatString="{0:MM-dd HH:mm}" ItemStyle-CssClass="font-mono small" />
                            <asp:TemplateField HeaderText="Supervisor Action" ItemStyle-CssClass="text-end">
                                <ItemTemplate>
                                    <asp:PlaceHolder ID="phActions" runat="server" Visible='<%# !IsSelfInitiated(Eval("InitiatedByUserId")) %>'>
                                        <asp:LinkButton ID="lnkApprove" runat="server" CommandName="PromptApprove"
                                            CommandArgument='<%# Eval("TransactionId") + "|" + Eval("ReferenceNo") %>'
                                            CssClass="btn btn-sm btn-success py-0 px-2 me-1"
                                            Visible='<%# CanApprove() %>'
                                            CausesValidation="false">
                                            Approve
                                        </asp:LinkButton>
                                        <asp:LinkButton ID="lnkReject" runat="server" CommandName="PromptReject"
                                            CommandArgument='<%# Eval("TransactionId") + "|" + Eval("ReferenceNo") %>'
                                            CssClass="btn btn-sm btn-outline-danger py-0 px-2"
                                            Visible='<%# CanReject() %>'
                                            CausesValidation="false">
                                            Reject
                                        </asp:LinkButton>
                                    </asp:PlaceHolder>
                                    <asp:Label ID="lblSelfBlocked" runat="server"
                                        Visible='<%# IsSelfInitiated(Eval("InitiatedByUserId")) %>'
                                        CssClass="badge bg-secondary-subtle text-secondary border"
                                        Text="Self-Approval Blocked" />
                                </ItemTemplate>
                            </asp:TemplateField>
                        </Columns>
                    </asp:GridView>
                </div>
            </div>
        </div>

        <!-- Pending Staff Role Registrations -->
        <asp:Panel ID="pnlPendingRegs" runat="server" CssClass="card border-0 shadow-sm rounded-3 mt-4">
            <div class="card-header bg-white py-3 border-bottom d-flex justify-content-between align-items-center">
                <h6 class="mb-0 fw-bold text-dark"><i class="bi bi-person-check me-2 text-primary"></i>Pending Staff Role Registrations</h6>
                <span class="badge bg-primary-subtle text-primary border border-primary-subtle font-mono">
                    <asp:Label ID="lblPendingRegCount" runat="server" Text="0" /> Pending
                </span>
            </div>
            <div class="card-body p-0">
                <div class="table-responsive">
                    <asp:GridView ID="gvPendingRegistrations" runat="server" AutoGenerateColumns="false"
                        CssClass="table table-hover align-middle mb-0" GridLines="None"
                        OnRowCommand="gvPendingRegistrations_RowCommand"
                        EmptyDataText="No pending staff role registrations requiring your approval.">
                        <Columns>
                            <asp:BoundField DataField="Username" HeaderText="Username" ItemStyle-CssClass="font-mono fw-semibold" />
                            <asp:BoundField DataField="FullName" HeaderText="Full Name" />
                            <asp:BoundField DataField="Email" HeaderText="Email" ItemStyle-CssClass="small" />
                            <asp:BoundField DataField="RoleName" HeaderText="Requested Role" ItemStyle-CssClass="fw-semibold text-primary" />
                            <asp:BoundField DataField="BranchCode" HeaderText="Branch" ItemStyle-CssClass="font-mono small" />
                            <asp:BoundField DataField="CreatedAtUtc" HeaderText="Requested (UTC)" DataFormatString="{0:MM-dd HH:mm}" ItemStyle-CssClass="font-mono small" />
                            <asp:TemplateField HeaderText="Decision" ItemStyle-CssClass="text-end">
                                <ItemTemplate>
                                    <asp:LinkButton ID="lnkApproveReg" runat="server" CommandName="ApproveReg"
                                        CommandArgument='<%# Eval("UserId") + "|" + Eval("Username") + " (" + Eval("RoleName") + ")" %>'
                                        CssClass="btn btn-sm btn-success py-0 px-2 me-1" CausesValidation="false">
                                        Approve
                                    </asp:LinkButton>
                                    <asp:LinkButton ID="lnkRejectReg" runat="server" CommandName="RejectReg"
                                        CommandArgument='<%# Eval("UserId") + "|" + Eval("Username") + " (" + Eval("RoleName") + ")" %>'
                                        CssClass="btn btn-sm btn-outline-danger py-0 px-2" CausesValidation="false">
                                        Reject
                                    </asp:LinkButton>
                                </ItemTemplate>
                            </asp:TemplateField>
                        </Columns>
                    </asp:GridView>
                </div>
            </div>
        </asp:Panel>

        <!-- Pending Customer Bank Account Opening Applications (Bank Manager Approval) -->
        <asp:Panel ID="pnlPendingAccountOpenings" runat="server" CssClass="card border-0 shadow-sm rounded-3 mt-4">
            <div class="card-header bg-white py-3 border-bottom d-flex justify-content-between align-items-center">
                <h6 class="mb-0 fw-bold text-dark"><i class="bi bi-person-vcard me-2 text-primary"></i>Customer Bank Account Opening Requests (Bank Manager Queue)</h6>
                <span class="badge bg-warning-subtle text-warning-emphasis border border-warning-subtle font-mono">
                    <asp:Label ID="lblPendingAccOpenCount" runat="server" Text="0" /> Pending
                </span>
            </div>
            <div class="card-body p-0">
                <div class="table-responsive">
                    <asp:GridView ID="gvPendingAccountOpenings" runat="server" AutoGenerateColumns="false"
                        CssClass="table table-hover align-middle mb-0" GridLines="None"
                        OnRowCommand="gvPendingAccountOpenings_RowCommand"
                        EmptyDataText="No pending customer bank account opening requests.">
                        <Columns>
                            <asp:BoundField DataField="RequestId" HeaderText="App #" ItemStyle-CssClass="font-mono small fw-semibold" />
                            <asp:TemplateField HeaderText="Applicant &amp; Bio">
                                <ItemTemplate>
                                    <div class="fw-semibold text-dark"><%# Eval("FullName") %></div>
                                    <div class="small text-muted"><%# Eval("Gender") %> &bull; DOB: <%# Eval("DateOfBirth", "{0:yyyy-MM-dd}") %></div>
                                    <div class="small text-secondary"><%# Eval("Bio") %></div>
                                </ItemTemplate>
                            </asp:TemplateField>
                            <asp:TemplateField HeaderText="KYC Details">
                                <ItemTemplate>
                                    <div class="font-mono small">Aadhaar: <%# Eval("AadhaarNumber") %></div>
                                    <div class="font-mono small">PAN: <%# Eval("PANNumber") %></div>
                                    <div class="small text-muted">Mob: <%# Eval("MobileNo") %> | <%# Eval("Email") %></div>
                                </ItemTemplate>
                            </asp:TemplateField>
                            <asp:BoundField DataField="ResidentialAddress" HeaderText="Address" ItemStyle-CssClass="small" />
                            <asp:TemplateField HeaderText="Account &amp; Deposit">
                                <ItemTemplate>
                                    <div class="fw-semibold text-primary"><%# Eval("AccountType") %> (<%# Eval("BranchCode") %>)</div>
                                    <div class="font-mono small fw-bold text-success">&#8377;<%# Eval("InitialDeposit", "{0:N2}") %></div>
                                </ItemTemplate>
                            </asp:TemplateField>
                            <asp:TemplateField HeaderText="Decision" ItemStyle-CssClass="text-end">
                                <ItemTemplate>
                                    <asp:LinkButton ID="lnkApproveAccOpen" runat="server" CommandName="ApproveAccOpen"
                                        CommandArgument='<%# Eval("RequestId") + "|" + Eval("FullName") + " (" + Eval("AccountType") + ")" %>'
                                        CssClass="btn btn-sm btn-success py-0 px-2 me-1" CausesValidation="false">
                                        Approve
                                    </asp:LinkButton>
                                    <asp:LinkButton ID="lnkRejectAccOpen" runat="server" CommandName="RejectAccOpen"
                                        CommandArgument='<%# Eval("RequestId") + "|" + Eval("FullName") + " (" + Eval("AccountType") + ")" %>'
                                        CssClass="btn btn-sm btn-outline-danger py-0 px-2" CausesValidation="false">
                                        Reject
                                    </asp:LinkButton>
                                </ItemTemplate>
                            </asp:TemplateField>
                        </Columns>
                    </asp:GridView>
                </div>
            </div>
        </asp:Panel>
    </div>
</asp:Content>
