<%@ Page Title="Audit Logs" Language="C#" MasterPageFile="~/Site.Master" AutoEventWireup="true" CodeBehind="AuditLogs.aspx.cs" Inherits="Webforms_Assignment1.AuditLogs" %>

<asp:Content ID="BodyContent" ContentPlaceHolderID="MainContent" runat="server">
    <div class="py-2">
        <div class="d-flex flex-wrap justify-content-between align-items-center mb-3 pb-2 border-bottom">
            <div>
                <h4 class="fw-bold mb-1 text-dark">
                    <i class="bi bi-clipboard-data me-2 text-info"></i>Immutable Security &amp; Ledger Audit Trail
                </h4>
                <p class="text-muted small mb-0">Read-only viewer for authentication, RBAC, MFA, account lifecycle, and transaction audit events.</p>
            </div>
            <div>
                <span class="badge bg-info-subtle text-dark border border-info-subtle px-3 py-2 font-mono">
                    <asp:Label ID="lblResultCount" runat="server" Text="0" /> Events
                </span>
            </div>
        </div>

        <asp:Panel ID="pnlAlert" runat="server" Visible="false" CssClass="alert alert-danger mb-3">
            <asp:Label ID="lblAlert" runat="server" />
        </asp:Panel>

        <!-- Filters Card -->
        <div class="card border-0 shadow-sm rounded-3 mb-4">
            <div class="card-body">
                <div class="row g-2 align-items-end">
                    <div class="col-sm-6 col-md-2">
                        <label class="form-label small fw-semibold">From Date (UTC)</label>
                        <asp:TextBox ID="txtFromDate" runat="server" CssClass="form-control form-control-sm" TextMode="Date" />
                    </div>
                    <div class="col-sm-6 col-md-2">
                        <label class="form-label small fw-semibold">To Date (UTC)</label>
                        <asp:TextBox ID="txtToDate" runat="server" CssClass="form-control form-control-sm" TextMode="Date" />
                    </div>
                    <div class="col-sm-6 col-md-2">
                        <label class="form-label small fw-semibold">Actor (User / ID)</label>
                        <asp:TextBox ID="txtActor" runat="server" CssClass="form-control form-control-sm" placeholder="Username or ID" />
                    </div>
                    <div class="col-sm-6 col-md-2">
                        <label class="form-label small fw-semibold">Action Code</label>
                        <asp:TextBox ID="txtActionCode" runat="server" CssClass="form-control form-control-sm" placeholder="e.g. TXN., AUTH." />
                    </div>
                    <div class="col-sm-6 col-md-2">
                        <label class="form-label small fw-semibold">Outcome</label>
                        <asp:DropDownList ID="ddlOutcome" runat="server" CssClass="form-select form-select-sm">
                            <asp:ListItem Text="All Outcomes" Value="All" />
                            <asp:ListItem Text="Success" Value="Success" />
                            <asp:ListItem Text="Failure" Value="Failure" />
                            <asp:ListItem Text="Denied" Value="Denied" />
                        </asp:DropDownList>
                    </div>
                    <div class="col-sm-6 col-md-2 d-flex gap-2">
                        <asp:Button ID="btnFilter" runat="server" Text="Filter" CssClass="btn btn-sm btn-primary flex-grow-1" OnClick="btnFilter_Click" CausesValidation="false" />
                        <asp:Button ID="btnReset" runat="server" Text="Reset" CssClass="btn btn-sm btn-outline-secondary" OnClick="btnReset_Click" CausesValidation="false" />
                    </div>
                </div>
            </div>
        </div>

        <!-- Audit Grid -->
        <div class="card border-0 shadow-sm rounded-3">
            <div class="card-body p-0">
                <div class="table-responsive">
                    <asp:GridView ID="gvAuditLogs" runat="server" AutoGenerateColumns="false"
                        AllowPaging="true" PageSize="20"
                        CssClass="table table-hover table-sm align-middle mb-0" GridLines="None"
                        OnPageIndexChanging="gvAuditLogs_PageIndexChanging"
                        EmptyDataText="No audit events match the selected filters.">
                        <Columns>
                            <asp:BoundField DataField="AuditEventId" HeaderText="ID" ItemStyle-CssClass="font-mono small text-muted" />
                            <asp:BoundField DataField="OccurredAtUtc" HeaderText="UTC Time" DataFormatString="{0:yyyy-MM-dd HH:mm:ss}" ItemStyle-CssClass="font-mono small" />
                            <asp:TemplateField HeaderText="Actor">
                                <ItemTemplate>
                                    <span class="fw-semibold small"><%# Eval("ActorUsername") ?? ("User#" + Eval("ActorUserId")) %></span>
                                    <div class="small text-muted"><%# Eval("ActorRoleSnapshot") %></div>
                                </ItemTemplate>
                            </asp:TemplateField>
                            <asp:BoundField DataField="ActionCode" HeaderText="Action" ItemStyle-CssClass="font-mono small fw-semibold" />
                            <asp:TemplateField HeaderText="Entity">
                                <ItemTemplate>
                                    <span class="small"><%# Eval("EntityType") %></span>
                                    <span class="font-mono small text-muted">#<%# Eval("EntityId") %></span>
                                </ItemTemplate>
                            </asp:TemplateField>
                            <asp:TemplateField HeaderText="Outcome">
                                <ItemTemplate>
                                    <span class='<%# GetOutcomeBadgeClass(Eval("Outcome")) %>'>
                                        <%# Eval("Outcome") %>
                                    </span>
                                </ItemTemplate>
                            </asp:TemplateField>
                            <asp:BoundField DataField="ReasonCode" HeaderText="Reason" ItemStyle-CssClass="small" NullDisplayText="-" />
                            <asp:BoundField DataField="SourceIp" HeaderText="Source IP" ItemStyle-CssClass="font-mono small" NullDisplayText="-" />
                            <asp:BoundField DataField="CorrelationId" HeaderText="Correlation ID" ItemStyle-CssClass="font-mono small text-muted" NullDisplayText="-" />
                        </Columns>
                    </asp:GridView>
                </div>
            </div>
        </div>
    </div>
</asp:Content>
