<%@ Page Title="Sign In" Language="C#" MasterPageFile="~/Site.Master" AutoEventWireup="true" CodeBehind="Login.aspx.cs" Inherits="Webforms_Assignment1.Login" %>

<asp:Content ID="BodyContent" ContentPlaceHolderID="MainContent" runat="server">
    <div class="vp-auth-wrapper">
        <div class="vp-auth-card">
            <div class="vp-auth-header">
                <div class="d-flex align-items-center gap-2 mb-1">
                    <i class="bi bi-shield-lock-fill fs-4 text-info"></i>
                    <h4 class="fw-bold mb-0">Sign In to VaultPulse</h4>
                </div>
                <p class="small mb-0 opacity-75">Enter your credentials to access core banking operations.</p>
            </div>

            <div class="p-4">
                <asp:Panel ID="pnlSuccess" runat="server" Visible="false" CssClass="alert alert-success small mb-3" role="alert">
                    <i class="bi bi-check-circle-fill me-2"></i>
                    <asp:Label ID="lblSuccess" runat="server" />
                </asp:Panel>

                <asp:Panel ID="pnlError" runat="server" Visible="false" CssClass="alert alert-danger small mb-3" role="alert">
                    <i class="bi bi-exclamation-octagon-fill me-2"></i>
                    <asp:Label ID="lblError" runat="server" />
                </asp:Panel>

                <div class="mb-3">
                    <label for="<%= txtUsername.ClientID %>" class="form-label fw-semibold small">Username or Email</label>
                    <asp:TextBox ID="txtUsername" runat="server" CssClass="form-control" MaxLength="100" autocomplete="username" placeholder="e.g. teller1 or user@vaultpulse.in" />
                    <asp:RequiredFieldValidator ID="rfvUsername" runat="server" ControlToValidate="txtUsername"
                        ErrorMessage="Username or email is required." CssClass="text-danger small d-block mt-1" Display="Dynamic" />
                </div>

                <div class="mb-3">
                    <label for="<%= txtPassword.ClientID %>" class="form-label fw-semibold small">Password</label>
                    <div class="input-group">
                        <asp:TextBox ID="txtPassword" runat="server" CssClass="form-control" TextMode="Password" MaxLength="128" autocomplete="current-password" placeholder="Enter your password" />
                        <button type="button" class="btn btn-outline-secondary" onclick="vpToggleLoginPwd(this)" title="Show/Hide Password" aria-label="Show or hide password">
                            <i class="bi bi-eye"></i>
                        </button>
                    </div>
                    <asp:RequiredFieldValidator ID="rfvPassword" runat="server" ControlToValidate="txtPassword"
                        ErrorMessage="Password is required." CssClass="text-danger small d-block mt-1" Display="Dynamic" />
                    <script type="text/javascript">
                        function vpToggleLoginPwd(btn) {
                            var el = document.getElementById('<%= txtPassword.ClientID %>');
                            if (!el) return;
                            var icon = btn.querySelector('i');
                            if (el.type === 'password') {
                                el.type = 'text';
                                if (icon) { icon.className = 'bi bi-eye-slash'; }
                            } else {
                                el.type = 'password';
                                if (icon) { icon.className = 'bi bi-eye'; }
                            }
                        }
                    </script>
                </div>

                <div class="d-grid mt-4">
                    <asp:Button ID="btnLogin" runat="server" Text="Sign In" CssClass="btn vp-btn-submit py-2" OnClick="btnLogin_Click" />
                </div>

                <hr class="my-4" />

                <div class="d-flex justify-content-between align-items-center small">
                    <span class="text-muted">New customer or staff member?</span>
                    <asp:HyperLink ID="lnkRegister" runat="server" NavigateUrl="~/Register.aspx" CssClass="fw-bold text-decoration-none">
                        Create an Account <i class="bi bi-arrow-right"></i>
                    </asp:HyperLink>
                </div>
            </div>
        </div>
    </div>
</asp:Content>
