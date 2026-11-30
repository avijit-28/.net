<%@ Page Title="MFA Enrollment" Language="C#" MasterPageFile="~/Site.Master" AutoEventWireup="true" CodeBehind="MfaSetup.aspx.cs" Inherits="Webforms_Assignment1.MfaSetup" %>

<asp:Content ID="BodyContent" ContentPlaceHolderID="MainContent" runat="server">
    <div class="container-fluid px-0" style="max-width: 860px;">
        <div class="d-flex justify-content-between align-items-center mb-4">
            <div>
                <h4 class="fw-bold text-dark mb-1">Two-Factor Authentication (TOTP) Setup</h4>
                <p class="text-muted small mb-0">Protect your VaultPulse account with an authenticator app and one-time recovery codes.</p>
            </div>
            <a runat="server" href="~/Security.aspx" class="btn btn-outline-secondary btn-sm">
                <i class="bi bi-arrow-left me-1"></i>Back to Security
            </a>
        </div>

        <asp:Panel ID="pnlError" runat="server" Visible="false" CssClass="alert alert-danger small mb-3" role="alert">
            <i class="bi bi-exclamation-octagon-fill me-2"></i>
            <asp:Label ID="lblError" runat="server" />
        </asp:Panel>

        <!-- Already Enabled Panel -->
        <asp:Panel ID="pnlAlreadyEnabled" runat="server" Visible="false" CssClass="vp-card p-4">
            <div class="d-flex align-items-center gap-3">
                <div class="vp-module-icon vp-icon-emerald mb-0">
                    <i class="bi bi-shield-fill-check"></i>
                </div>
                <div>
                    <h5 class="fw-bold mb-1">MFA is Already Enabled</h5>
                    <p class="text-muted small mb-0">Your account is protected with TOTP multi-factor authentication. You can manage recovery codes from the Security page.</p>
                </div>
            </div>
            <div class="mt-3">
                <a runat="server" href="~/Security.aspx" class="btn btn-primary btn-sm">Go to Security Settings</a>
            </div>
        </asp:Panel>

        <!-- Step 1 & Step 2 Enrollment Panel -->
        <asp:Panel ID="pnlEnrollment" runat="server" Visible="false">
            <!-- Step 1: Scan QR or Copy Manual Key -->
            <div class="vp-mfa-step mb-4">
                <div class="d-flex align-items-center gap-2 mb-3">
                    <span class="vp-step-num">1</span>
                    <h5 class="fw-bold mb-0">Scan QR Code with Your Authenticator App</h5>
                </div>

                <div class="row g-4 align-items-center">
                    <div class="col-md-5 text-center">
                        <div class="vp-qr-box">
                            <asp:Image ID="imgQrCode" runat="server" AlternateText="TOTP QR Code" Width="200" Height="200" />
                        </div>
                        <div class="small text-muted mt-2">Google Authenticator, Microsoft Authenticator, or Authy</div>
                    </div>
                    <div class="col-md-7">
                        <p class="small text-muted mb-2">
                            Can't scan the QR code? Enter this setup key manually into your authenticator app (Time-based, 6 digits, 30s period):
                        </p>
                        <div class="vp-manual-key mb-2">
                            <asp:Label ID="lblManualKey" runat="server" />
                        </div>
                        <div class="small text-muted">
                            <i class="bi bi-clock me-1"></i>Enrollment challenge expires at:
                            <span class="font-mono"><asp:Label ID="lblExpiresAt" runat="server" /></span>
                        </div>
                    </div>
                </div>
            </div>

            <!-- Step 2: Verify 6-Digit Code -->
            <div class="vp-mfa-step">
                <div class="d-flex align-items-center gap-2 mb-3">
                    <span class="vp-step-num">2</span>
                    <h5 class="fw-bold mb-0">Verify 6-Digit Code to Activate</h5>
                </div>

                <div class="row g-3 align-items-end">
                    <div class="col-sm-6">
                        <label for="<%= txtVerifyCode.ClientID %>" class="form-label fw-semibold small">Authenticator Code</label>
                        <asp:TextBox ID="txtVerifyCode" runat="server" CssClass="form-control font-mono text-center fs-5" MaxLength="6" autocomplete="one-time-code" placeholder="000000" />
                        <asp:RequiredFieldValidator ID="rfvVerifyCode" runat="server" ControlToValidate="txtVerifyCode"
                            ErrorMessage="Enter the 6-digit code from your app." CssClass="text-danger small d-block mt-1" Display="Dynamic" />
                        <asp:RegularExpressionValidator ID="revVerifyCode" runat="server" ControlToValidate="txtVerifyCode"
                            ValidationExpression="^\d{6}$"
                            ErrorMessage="Code must be exactly 6 digits." CssClass="text-danger small d-block mt-1" Display="Dynamic" />
                    </div>
                    <div class="col-sm-6">
                        <asp:Button ID="btnVerifyEnable" runat="server" Text="Verify &amp; Enable MFA" CssClass="btn vp-btn-submit w-100 py-2" OnClick="btnVerifyEnable_Click" />
                    </div>
                </div>
            </div>
        </asp:Panel>

        <!-- Step 3: One-Time Recovery Codes Display -->
        <asp:Panel ID="pnlRecoveryCodes" runat="server" Visible="false" CssClass="vp-mfa-step">
            <div class="d-flex align-items-center gap-2 mb-3">
                <span class="vp-step-num bg-success"><i class="bi bi-check-lg"></i></span>
                <h5 class="fw-bold mb-0 text-success">Step 3: Save Your One-Time Recovery Codes</h5>
            </div>

            <div class="alert alert-warning small mb-3">
                <i class="bi bi-exclamation-triangle-fill me-2"></i>
                <strong>Important:</strong> These recovery codes are shown <strong>only once</strong>. Store them in a secure password manager or offline safe. Each code can be used once if you lose access to your authenticator app.
            </div>

            <div class="vp-recovery-grid mb-4">
                <asp:Repeater ID="rptRecoveryCodes" runat="server">
                    <ItemTemplate>
                        <div class="vp-recovery-code"><%# HttpUtility.HtmlEncode(Container.DataItem as string) %></div>
                    </ItemTemplate>
                </asp:Repeater>
            </div>

            <div class="d-flex gap-2">
                <a runat="server" href="~/Security.aspx" class="btn btn-primary fw-semibold">
                    <i class="bi bi-shield-check me-1"></i>I Have Saved My Codes
                </a>
                <a runat="server" href="~/Dashboard.aspx" class="btn btn-outline-secondary">
                    Go to Dashboard
                </a>
            </div>
        </asp:Panel>
    </div>
</asp:Content>
