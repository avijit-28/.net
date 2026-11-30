<%@ Page Title="Register Account" Language="C#" MasterPageFile="~/Site.Master" AutoEventWireup="true" CodeBehind="Register.aspx.cs" Inherits="Webforms_Assignment1.Register" %>

<asp:Content ID="BodyContent" ContentPlaceHolderID="MainContent" runat="server">
    <div class="vp-auth-wrapper">
        <div class="vp-auth-card vp-auth-wide">
            <div class="vp-auth-header">
                <div class="d-flex align-items-center gap-2 mb-1">
                    <i class="bi bi-person-plus-fill fs-4 text-info"></i>
                    <h4 class="fw-bold mb-0">Create VaultPulse Account</h4>
                </div>
                <p class="small mb-0 opacity-75">Register for online banking &amp; customer portal access.</p>
            </div>

            <div class="p-4">
                <asp:Panel ID="pnlError" runat="server" Visible="false" CssClass="alert alert-danger small mb-3" role="alert">
                    <i class="bi bi-exclamation-octagon-fill me-2"></i>
                    <asp:Label ID="lblError" runat="server" />
                </asp:Panel>

                <asp:Panel ID="pnlPendingApproval" runat="server" Visible="false" CssClass="alert alert-info small mb-3" role="alert">
                    <div class="d-flex align-items-start gap-2">
                        <i class="bi bi-hourglass-split fs-5 mt-1"></i>
                        <div>
                            <div class="fw-bold mb-1">Registration Submitted - Pending Approval</div>
                            <div><asp:Label ID="lblPendingApproval" runat="server" /></div>
                            <div class="mt-2">
                                <a runat="server" href="~/Login.aspx" class="btn btn-sm btn-primary fw-semibold">Go to Sign In</a>
                            </div>
                        </div>
                    </div>
                </asp:Panel>

                <asp:Panel ID="pnlRegisterForm" runat="server" Visible="true">
                <div class="row g-3">
                    <div class="col-12">
                        <label for="<%= ddlRole.ClientID %>" class="form-label fw-semibold small">Account / Staff Role</label>
                        <asp:DropDownList ID="ddlRole" runat="server" CssClass="form-select">
                            <asp:ListItem Text="Customer (Instant Self-Service Activation)" Value="Customer" Selected="True" />
                            <asp:ListItem Text="Teller (Requires Supervisor / Branch Manager Approval)" Value="Teller" />
                            <asp:ListItem Text="Supervisor (Requires Branch Manager Approval)" Value="Supervisor" />
                            <asp:ListItem Text="Branch Manager (Requires Admin Approval)" Value="BranchManager" />
                            <asp:ListItem Text="Auditor (Requires Admin Approval)" Value="Auditor" />
                        </asp:DropDownList>
                        <div class="form-text small text-muted">
                            Approval Hierarchy: Customers activate immediately | Teller -> Supervisor / Branch Manager | Supervisor -> Branch Manager | Branch Manager / Auditor -> Security / System Admin.
                        </div>
                    </div>
                    <div class="col-md-6">
                        <label for="<%= txtFullName.ClientID %>" class="form-label fw-semibold small">Full Name</label>
                        <asp:TextBox ID="txtFullName" runat="server" CssClass="form-control" MaxLength="100" placeholder="e.g. Aarav Sharma" />
                        <asp:RequiredFieldValidator ID="rfvFullName" runat="server" ControlToValidate="txtFullName"
                            ErrorMessage="Full name is required." CssClass="text-danger small d-block mt-1" Display="Dynamic" />
                    </div>

                    <div class="col-md-6">
                        <label for="<%= txtUsername.ClientID %>" class="form-label fw-semibold small">Username</label>
                        <asp:TextBox ID="txtUsername" runat="server" CssClass="form-control" MaxLength="50" autocomplete="username" placeholder="e.g. aarav.sharma" />
                        <asp:RequiredFieldValidator ID="rfvUsername" runat="server" ControlToValidate="txtUsername"
                            ErrorMessage="Username is required." CssClass="text-danger small d-block mt-1" Display="Dynamic" />
                        <asp:RegularExpressionValidator ID="revUsername" runat="server" ControlToValidate="txtUsername"
                            ValidationExpression="^[a-zA-Z0-9._-]{3,50}$"
                            ErrorMessage="3-50 chars (letters, numbers, ., _, -)." CssClass="text-danger small d-block mt-1" Display="Dynamic" />
                    </div>

                    <div class="col-md-6">
                        <label for="<%= txtEmail.ClientID %>" class="form-label fw-semibold small">Email Address</label>
                        <asp:TextBox ID="txtEmail" runat="server" CssClass="form-control" TextMode="Email" MaxLength="120" placeholder="aarav@example.com" />
                        <asp:RequiredFieldValidator ID="rfvEmail" runat="server" ControlToValidate="txtEmail"
                            ErrorMessage="Email address is required." CssClass="text-danger small d-block mt-1" Display="Dynamic" />
                        <asp:RegularExpressionValidator ID="revEmail" runat="server" ControlToValidate="txtEmail"
                            ValidationExpression="^[^@\s]+@[^@\s]+\.[^@\s]+$"
                            ErrorMessage="Enter a valid email address." CssClass="text-danger small d-block mt-1" Display="Dynamic" />
                    </div>

                    <div class="col-md-6">
                        <label for="<%= ddlBranch.ClientID %>" class="form-label fw-semibold small">Home Branch</label>
                        <asp:DropDownList ID="ddlBranch" runat="server" CssClass="form-select">
                            <asp:ListItem Text="DEL-01 - Connaught Place, New Delhi" Value="DEL-01" Selected="True" />
                            <asp:ListItem Text="MUM-01 - Nariman Point, Mumbai" Value="MUM-01" />
                        </asp:DropDownList>
                    </div>

                    <div class="col-md-6">
                        <label for="<%= txtPAN.ClientID %>" class="form-label fw-semibold small">PAN Number</label>
                        <asp:TextBox ID="txtPAN" runat="server" CssClass="form-control font-mono text-uppercase" MaxLength="10" placeholder="ABCDE1234F" />
                        <asp:RequiredFieldValidator ID="rfvPAN" runat="server" ControlToValidate="txtPAN"
                            ErrorMessage="PAN number is required." CssClass="text-danger small d-block mt-1" Display="Dynamic" />
                        <asp:RegularExpressionValidator ID="revPAN" runat="server" ControlToValidate="txtPAN"
                            ValidationExpression="^[A-Za-z]{5}[0-9]{4}[A-Za-z]{1}$"
                            ErrorMessage="Format: 5 letters, 4 digits, 1 letter (e.g. ABCDE1234F)." CssClass="text-danger small d-block mt-1" Display="Dynamic" />
                    </div>

                    <div class="col-md-6">
                        <label for="<%= txtMobile.ClientID %>" class="form-label fw-semibold small">Mobile Number</label>
                        <asp:TextBox ID="txtMobile" runat="server" CssClass="form-control font-mono" MaxLength="10" placeholder="9876543210" />
                        <asp:RequiredFieldValidator ID="rfvMobile" runat="server" ControlToValidate="txtMobile"
                            ErrorMessage="Mobile number is required." CssClass="text-danger small d-block mt-1" Display="Dynamic" />
                        <asp:RegularExpressionValidator ID="revMobile" runat="server" ControlToValidate="txtMobile"
                            ValidationExpression="^[6-9][0-9]{9}$"
                            ErrorMessage="Enter a valid 10-digit mobile number." CssClass="text-danger small d-block mt-1" Display="Dynamic" />
                    </div>

                    <div class="col-md-6">
                        <label for="<%= txtPassword.ClientID %>" class="form-label fw-semibold small">Password</label>
                        <div class="input-group">
                            <asp:TextBox ID="txtPassword" runat="server" CssClass="form-control" TextMode="Password" MaxLength="128" autocomplete="new-password" />
                            <button type="button" class="btn btn-outline-secondary" onclick="vpTogglePwd('<%= txtPassword.ClientID %>', this)" title="Show/Hide Password" aria-label="Show or hide password">
                                <i class="bi bi-eye"></i>
                            </button>
                        </div>
                        <asp:RequiredFieldValidator ID="rfvPassword" runat="server" ControlToValidate="txtPassword"
                            ErrorMessage="Password is required." CssClass="text-danger small d-block mt-1" Display="Dynamic" />
                        <asp:CustomValidator ID="cvPasswordStrength" runat="server" ControlToValidate="txtPassword"
                            OnServerValidate="cvPasswordStrength_ServerValidate"
                            ErrorMessage="Password does not meet complexity requirements." CssClass="text-danger small d-block mt-1" Display="Dynamic" />
                    </div>

                    <div class="col-md-6">
                        <label for="<%= txtConfirmPassword.ClientID %>" class="form-label fw-semibold small">Confirm Password</label>
                        <div class="input-group">
                            <asp:TextBox ID="txtConfirmPassword" runat="server" CssClass="form-control" TextMode="Password" MaxLength="128" autocomplete="new-password" />
                            <button type="button" class="btn btn-outline-secondary" onclick="vpTogglePwd('<%= txtConfirmPassword.ClientID %>', this)" title="Show/Hide Confirm Password" aria-label="Show or hide confirm password">
                                <i class="bi bi-eye"></i>
                            </button>
                        </div>
                        <asp:RequiredFieldValidator ID="rfvConfirmPassword" runat="server" ControlToValidate="txtConfirmPassword"
                            ErrorMessage="Please confirm your password." CssClass="text-danger small d-block mt-1" Display="Dynamic" />
                        <asp:CompareValidator ID="cmpPassword" runat="server" ControlToValidate="txtConfirmPassword" ControlToCompare="txtPassword"
                            Operator="Equal" Type="String"
                            ErrorMessage="Passwords do not match." CssClass="text-danger small d-block mt-1" Display="Dynamic" />
                    </div>
                    <script type="text/javascript">
                        function vpTogglePwd(inputId, btn) {
                            var el = document.getElementById(inputId);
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

                <div class="alert alert-light border small text-muted mt-3 mb-0">
                    <i class="bi bi-info-circle me-1 text-primary"></i>
                    Password must be at least <strong>8 characters</strong> and include uppercase, lowercase, a digit, and a special character.
                </div>

                <div class="d-grid mt-4">
                    <asp:Button ID="btnRegister" runat="server" Text="Create Account" CssClass="btn vp-btn-submit py-2" OnClick="btnRegister_Click" />
                </div>
                </asp:Panel>

                <hr class="my-4" />

                <div class="d-flex justify-content-between align-items-center small">
                    <span class="text-muted">Already have an account?</span>
                    <asp:HyperLink ID="lnkLogin" runat="server" NavigateUrl="~/Login.aspx" CssClass="fw-bold text-decoration-none">
                        Sign In <i class="bi bi-arrow-right"></i>
                    </asp:HyperLink>
                </div>
            </div>
        </div>
    </div>
</asp:Content>
