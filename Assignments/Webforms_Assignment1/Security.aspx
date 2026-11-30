<%@ Page Title="Security & MFA" Language="C#" MasterPageFile="~/Site.Master" AutoEventWireup="true" CodeBehind="Security.aspx.cs" Inherits="Webforms_Assignment1.Security" %>

<asp:Content ID="BodyContent" ContentPlaceHolderID="MainContent" runat="server">
    <div class="container-fluid px-0">
        <div class="d-flex flex-wrap justify-content-between align-items-center mb-4">
            <div>
                <h4 class="fw-bold text-dark mb-1">Account Security &amp; Multi-Factor Authentication</h4>
                <p class="text-muted small mb-0">Manage your TOTP authenticator enrollment, recovery codes, and recent security activity.</p>
            </div>
        </div>

        <asp:Panel ID="pnlStatusMsg" runat="server" Visible="false" CssClass="alert alert-info small mb-4" role="alert">
            <i class="bi bi-info-circle-fill me-2"></i>
            <asp:Label ID="lblStatusMsg" runat="server" />
        </asp:Panel>

        <!-- MFA Status Card -->
        <div class="vp-card p-4 mb-4">
            <div class="row g-3 align-items-center">
                <div class="col-md-7">
                    <div class="d-flex align-items-center gap-3">
                        <div class="vp-module-icon vp-icon-navy mb-0">
                            <i class="bi bi-shield-lock"></i>
                        </div>
                        <div>
                            <div class="d-flex align-items-center gap-2 mb-1">
                                <h5 class="fw-bold mb-0">Two-Factor Authentication (TOTP)</h5>
                                <asp:Label ID="lblMfaBadge" runat="server" CssClass="badge bg-secondary" Text="Not Enrolled" />
                            </div>
                            <div class="text-muted small">
                                <asp:Label ID="lblMfaDetails" runat="server" Text="Enable TOTP authentication to secure your sign-ins." />
                            </div>
                        </div>
                    </div>
                </div>
                <div class="col-md-5 text-md-end">
                    <div class="d-flex flex-wrap gap-2 justify-content-md-end">
                        <asp:HyperLink ID="lnkEnrollMfa" runat="server" NavigateUrl="~/MfaSetup.aspx" CssClass="btn btn-primary fw-semibold" Visible="false">
                            <i class="bi bi-qr-code-scan me-1"></i>Enable MFA
                        </asp:HyperLink>
                        <asp:Button ID="btnRegenerateCodes" runat="server" Text="Regenerate Recovery Codes"
                            CssClass="btn btn-outline-primary fw-semibold" Visible="false"
                            OnClientClick="return confirm('Regenerating recovery codes will invalidate all unused previous codes. Continue?');"
                            OnClick="btnRegenerateCodes_Click" />
                        <asp:Button ID="btnDisableMfa" runat="server" Text="Disable MFA"
                            CssClass="btn btn-outline-danger fw-semibold" Visible="false"
                            OnClientClick="return confirm('Disable two-factor authentication on your account? You can re-enable it anytime.');"
                            OnClick="btnDisableMfa_Click" />
                    </div>
                </div>
            </div>

            <!-- Newly Regenerated Recovery Codes (Shown Once) -->
            <asp:Panel ID="pnlNewRecoveryCodes" runat="server" Visible="false" CssClass="mt-4 pt-3 border-top">
                <div class="alert alert-warning small mb-3">
                    <i class="bi bi-exclamation-triangle-fill me-2"></i>
                    <strong>New Recovery Codes Generated:</strong> Save these codes now. They will not be displayed again, and previous unused codes are now invalid.
                </div>
                <div class="vp-recovery-grid">
                    <asp:Repeater ID="rptNewRecoveryCodes" runat="server">
                        <ItemTemplate>
                            <div class="vp-recovery-code"><%# HttpUtility.HtmlEncode(Container.DataItem as string) %></div>
                        </ItemTemplate>
                    </asp:Repeater>
                </div>
            </asp:Panel>
        </div>

        <!-- Recent Security Events -->
        <div class="vp-table-card">
            <div class="p-3 border-bottom bg-white d-flex justify-content-between align-items-center">
                <h6 class="fw-bold mb-0"><i class="bi bi-activity me-2 text-primary"></i>Recent Security Events</h6>
                <span class="small text-muted">Latest 20 events for your account</span>
            </div>
            <div class="table-responsive">
                <asp:GridView ID="gvSecurityEvents" runat="server" AutoGenerateColumns="false"
                    CssClass="table vp-table mb-0" GridLines="None"
                    EmptyDataText="No security events recorded yet.">
                    <Columns>
                        <asp:TemplateField HeaderText="Time (UTC)">
                            <ItemTemplate>
                                <span class="font-mono small"><%# Eval("OccurredAtUtc", "{0:yyyy-MM-dd HH:mm:ss}") %></span>
                            </ItemTemplate>
                        </asp:TemplateField>
                        <asp:TemplateField HeaderText="Action">
                            <ItemTemplate>
                                <span class="font-mono fw-semibold small"><%# HttpUtility.HtmlEncode(Eval("ActionCode") as string) %></span>
                            </ItemTemplate>
                        </asp:TemplateField>
                        <asp:TemplateField HeaderText="Outcome">
                            <ItemTemplate>
                                <span class='<%# string.Equals(Eval("Outcome") as string, "Success", StringComparison.OrdinalIgnoreCase) ? "vp-badge vp-badge-posted" : "vp-badge vp-badge-reversed" %>'>
                                    <%# HttpUtility.HtmlEncode(Eval("Outcome") as string) %>
                                </span>
                            </ItemTemplate>
                        </asp:TemplateField>
                        <asp:TemplateField HeaderText="Reason">
                            <ItemTemplate>
                                <span class="small text-muted"><%# HttpUtility.HtmlEncode(Eval("ReasonCode") as string ?? "-") %></span>
                            </ItemTemplate>
                        </asp:TemplateField>
                        <asp:TemplateField HeaderText="Source IP">
                            <ItemTemplate>
                                <span class="font-mono small"><%# HttpUtility.HtmlEncode(Eval("SourceIp") as string ?? "-") %></span>
                            </ItemTemplate>
                        </asp:TemplateField>
                    </Columns>
                </asp:GridView>
            </div>
        </div>
    </div>
</asp:Content>
