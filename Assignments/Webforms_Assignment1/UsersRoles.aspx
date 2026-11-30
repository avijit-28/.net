<%@ Page Title="Users & Roles Administration" Language="C#" MasterPageFile="~/Site.Master" AutoEventWireup="true" CodeBehind="UsersRoles.aspx.cs" Inherits="Webforms_Assignment1.UsersRoles" %>

<asp:Content ID="BodyContent" ContentPlaceHolderID="MainContent" runat="server">
    <div class="py-2">
        <div class="d-flex flex-wrap justify-content-between align-items-center mb-3 pb-2 border-bottom">
            <div>
                <h4 class="fw-bold mb-1 text-dark">
                    <i class="bi bi-people-fill me-2 text-primary"></i>Users &amp; RBAC Administration
                </h4>
                <p class="text-muted small mb-0">View registered users, assign banking roles, and enable or disable user accounts.</p>
            </div>
            <div>
                <asp:Button ID="btnRefresh" runat="server" Text="Refresh Users" CssClass="btn btn-sm btn-outline-secondary" OnClick="btnRefresh_Click" CausesValidation="false" />
            </div>
        </div>

        <asp:Panel ID="pnlAlert" runat="server" Visible="false" CssClass="alert mb-3">
            <asp:Label ID="lblAlert" runat="server" />
        </asp:Panel>

        <div class="card border-0 shadow-sm rounded-3">
            <div class="card-header bg-white py-3 border-bottom d-flex justify-content-between align-items-center">
                <h6 class="mb-0 fw-bold text-dark"><i class="bi bi-shield-lock me-2 text-primary"></i>User Directory</h6>
                <span class="badge bg-light text-dark border font-mono">
                    <asp:Label ID="lblUserCount" runat="server" Text="0" /> Users
                </span>
            </div>
            <div class="card-body p-0">
                <div class="table-responsive">
                    <asp:GridView ID="gvUsers" runat="server" AutoGenerateColumns="false"
                        DataKeyNames="UserId,RoleName,IsActive"
                        CssClass="table table-hover align-middle mb-0" GridLines="None"
                        OnRowDataBound="gvUsers_RowDataBound"
                        OnRowCommand="gvUsers_RowCommand"
                        EmptyDataText="No users found.">
                        <Columns>
                            <asp:BoundField DataField="UserId" HeaderText="ID" ItemStyle-CssClass="font-mono small text-muted" />
                            <asp:TemplateField HeaderText="User">
                                <ItemTemplate>
                                    <div class="fw-semibold text-dark"><%# Eval("FullName") %></div>
                                    <div class="small text-muted font-mono"><%# Eval("Username") %> &bull; <%# Eval("Email") %></div>
                                </ItemTemplate>
                            </asp:TemplateField>
                            <asp:BoundField DataField="BranchCode" HeaderText="Branch" ItemStyle-CssClass="font-mono small" NullDisplayText="-" />
                            <asp:TemplateField HeaderText="MFA">
                                <ItemTemplate>
                                    <span class='<%# Convert.ToBoolean(Eval("MfaEnabled")) ? "badge bg-success-subtle text-success border border-success-subtle" : "badge bg-secondary-subtle text-secondary border" %>'>
                                        <%# Convert.ToBoolean(Eval("MfaEnabled")) ? "Enabled" : "Off" %>
                                    </span>
                                </ItemTemplate>
                            </asp:TemplateField>
                            <asp:TemplateField HeaderText="Status">
                                <ItemTemplate>
                                    <span class='<%# Convert.ToBoolean(Eval("IsActive")) ? "badge bg-success" : "badge bg-danger" %>'>
                                        <%# Convert.ToBoolean(Eval("IsActive")) ? "Active" : "Disabled" %>
                                    </span>
                                </ItemTemplate>
                            </asp:TemplateField>
                            <asp:TemplateField HeaderText="Assigned Role">
                                <ItemTemplate>
                                    <div class="d-flex gap-1 align-items-center">
                                        <asp:DropDownList ID="ddlRole" runat="server" CssClass="form-select form-select-sm" style="min-width:140px;" Enabled='<%# CanAssignRole() %>'>
                                            <asp:ListItem Text="Customer" Value="Customer" />
                                            <asp:ListItem Text="Teller" Value="Teller" />
                                            <asp:ListItem Text="Supervisor" Value="Supervisor" />
                                            <asp:ListItem Text="BranchManager" Value="BranchManager" />
                                            <asp:ListItem Text="Auditor" Value="Auditor" />
                                            <asp:ListItem Text="SecurityAdmin" Value="SecurityAdmin" />
                                            <asp:ListItem Text="SystemAdmin" Value="SystemAdmin" />
                                        </asp:DropDownList>
                                        <asp:LinkButton ID="lnkSaveRole" runat="server" CommandName="AssignRole"
                                            CommandArgument='<%# Container.DataItemIndex %>'
                                            CssClass="btn btn-sm btn-outline-primary py-1 px-2"
                                            Visible='<%# CanAssignRole() %>'
                                            CausesValidation="false">
                                            Save
                                        </asp:LinkButton>
                                    </div>
                                </ItemTemplate>
                            </asp:TemplateField>
                            <asp:TemplateField HeaderText="Account Control" ItemStyle-CssClass="text-end">
                                <ItemTemplate>
                                    <asp:LinkButton ID="lnkToggleStatus" runat="server" CommandName="ToggleStatus"
                                        CommandArgument='<%# Eval("UserId") + "|" + Eval("IsActive") %>'
                                        CssClass='<%# Convert.ToBoolean(Eval("IsActive")) ? "btn btn-sm btn-outline-danger py-1 px-2" : "btn btn-sm btn-outline-success py-1 px-2" %>'
                                        Visible='<%# CanToggleStatus(Eval("UserId")) %>'
                                        CausesValidation="false">
                                        <%# Convert.ToBoolean(Eval("IsActive")) ? "Disable" : "Enable" %>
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
