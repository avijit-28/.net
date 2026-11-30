<%@ Page Title="MFA Verification" Language="C#" MasterPageFile="~/Site.Master" AutoEventWireup="true" CodeBehind="MfaVerify.aspx.cs" Inherits="Webforms_Assignment1.MfaVerify" %>

<asp:Content ID="BodyContent" ContentPlaceHolderID="MainContent" runat="server">
    <div class="vp-auth-wrapper">
        <div class="vp-auth-card">
            <div class="vp-auth-header">
                <div class="d-flex align-items-center gap-2 mb-1">
                    <i class="bi bi-key-fill fs-4 text-info"></i>
                    <h4 class="fw-bold mb-0">Two-Factor Verification</h4>
                </div>
                <p class="small mb-0 opacity-75">
                    Verifying sign-in for <strong><asp:Label ID="lblPendingUser" runat="server" /></strong>
                </p>
            </div>

            <div class="p-4">
                <asp:Panel ID="pnlError" runat="server" Visible="false" CssClass="alert alert-danger small mb-3" role="alert">
                    <i class="bi bi-exclamation-octagon-fill me-2"></i>
                    <asp:Label ID="lblError" runat="server" />
                </asp:Panel>

                <!-- TOTP 6-Digit Panel -->
                <asp:Panel ID="pnlTotp" runat="server" Visible="true">
                    <div class="mb-3">
                        <label for="<%= txtTotpCode.ClientID %>" class="form-label fw-semibold small">Authenticator 6-Digit Code</label>
                        <asp:TextBox ID="txtTotpCode" runat="server" CssClass="form-control font-mono text-center fs-4" MaxLength="6" autocomplete="one-time-code" placeholder="000000" />
                        <asp:RequiredFieldValidator ID="rfvTotpCode" runat="server" ControlToValidate="txtTotpCode" ValidationGroup="TotpGroup"
                            ErrorMessage="Enter your 6-digit authenticator code." CssClass="text-danger small d-block mt-1" Display="Dynamic" />
                        <asp:RegularExpressionValidator ID="revTotpCode" runat="server" ControlToValidate="txtTotpCode" ValidationGroup="TotpGroup"
                            ValidationExpression="^\d{6}$"
                            ErrorMessage="Code must be 6 digits." CssClass="text-danger small d-block mt-1" Display="Dynamic" />
                    </div>

                    <div class="d-grid mb-3">
                        <asp:Button ID="btnVerifyTotp" runat="server" Text="Verify &amp; Sign In" CssClass="btn vp-btn-submit py-2"
                            ValidationGroup="TotpGroup" OnClick="btnVerifyTotp_Click" />
                    </div>

                    <div class="text-center">
                        <asp:LinkButton ID="lnkUseRecovery" runat="server" CssClass="small text-decoration-none fw-semibold"
                            CausesValidation="false" OnClick="lnkUseRecovery_Click">
                            Lost your authenticator? Use a recovery code
                        </asp:LinkButton>
                    </div>
                </asp:Panel>

                <!-- Recovery Code Fallback Panel -->
                <asp:Panel ID="pnlRecovery" runat="server" Visible="false">
                    <div class="mb-3">
                        <label for="<%= txtRecoveryCode.ClientID %>" class="form-label fw-semibold small">One-Time Recovery Code</label>
                        <asp:TextBox ID="txtRecoveryCode" runat="server" CssClass="form-control font-mono text-center text-uppercase fs-5" MaxLength="16" placeholder="XXXX-XXXX" />
                        <asp:RequiredFieldValidator ID="rfvRecoveryCode" runat="server" ControlToValidate="txtRecoveryCode" ValidationGroup="RecoveryGroup"
                            ErrorMessage="Enter a recovery code." CssClass="text-danger small d-block mt-1" Display="Dynamic" />
                    </div>

                    <div class="d-grid mb-3">
                        <asp:Button ID="btnVerifyRecovery" runat="server" Text="Verify Recovery Code" CssClass="btn vp-btn-submit py-2"
                            ValidationGroup="RecoveryGroup" OnClick="btnVerifyRecovery_Click" />
                    </div>

                    <div class="text-center">
                        <asp:LinkButton ID="lnkUseTotp" runat="server" CssClass="small text-decoration-none fw-semibold"
                            CausesValidation="false" OnClick="lnkUseTotp_Click">
                            Back to 6-digit authenticator code
                        </asp:LinkButton>
                    </div>
                </asp:Panel>

                <hr class="my-4" />

                <div class="text-center small">
                    <asp:LinkButton ID="lnkCancelMfa" runat="server" CssClass="text-muted text-decoration-none"
                        CausesValidation="false" OnClick="lnkCancelMfa_Click">
                        <i class="bi bi-arrow-left me-1"></i>Cancel and return to Sign In
                    </asp:LinkButton>
                </div>
            </div>
        </div>
    </div>
</asp:Content>
