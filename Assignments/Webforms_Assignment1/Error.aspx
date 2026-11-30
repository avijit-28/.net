<%@ Page Title="System Notice" Language="C#" MasterPageFile="~/Site.Master" AutoEventWireup="true" CodeBehind="Error.aspx.cs" Inherits="Webforms_Assignment1.Error" %>

<asp:Content ID="BodyContent" ContentPlaceHolderID="MainContent" runat="server">
    <div class="container py-5">
        <div class="row justify-content-center">
            <div class="col-md-8 col-lg-6">
                <div class="card border-0 shadow-sm rounded-4 overflow-hidden">
                    <div class="card-header bg-dark text-white py-3 px-4 d-flex align-items-center gap-2">
                        <i class="bi bi-shield-exclamation text-warning fs-4"></i>
                        <h5 class="mb-0 fw-bold">VaultPulse Security &amp; Operations Notice</h5>
                    </div>
                    <div class="card-body p-4 text-center">
                        <div class="mb-3">
                            <span class="d-inline-flex align-items-center justify-content-center rounded-circle bg-light text-primary" style="width:68px;height:68px;">
                                <i class="bi bi-exclamation-triangle-fill text-warning fs-2"></i>
                            </span>
                        </div>

                        <h4 class="fw-bold text-dark mb-2">
                            <asp:Label ID="lblErrorTitle" runat="server" Text="We encountered an unexpected issue" />
                        </h4>
                        <p class="text-muted mb-4">
                            <asp:Label ID="lblErrorMessage" runat="server" Text="Your request could not be completed at this time. No financial data was modified. Please try again or contact your branch supervisor." />
                        </p>

                        <asp:Panel ID="pnlCorrelation" runat="server" Visible="false" CssClass="alert alert-light border text-start small mb-4">
                            <div class="fw-semibold text-dark mb-1">
                                <i class="bi bi-fingerprint me-1 text-primary"></i>Support Reference (Correlation ID)
                            </div>
                            <code class="font-mono text-primary"><asp:Label ID="lblCorrelationId" runat="server" /></code>
                        </asp:Panel>

                        <div class="d-flex flex-wrap justify-content-center gap-2">
                            <asp:HyperLink ID="lnkDashboard" runat="server" NavigateUrl="~/Dashboard.aspx" CssClass="btn btn-primary px-4" Visible="false">
                                <i class="bi bi-speedometer2 me-1"></i>Return to Dashboard
                            </asp:HyperLink>
                            <asp:HyperLink ID="lnkHome" runat="server" NavigateUrl="~/Default.aspx" CssClass="btn btn-outline-secondary px-4">
                                <i class="bi bi-house me-1"></i>VaultPulse Home
                            </asp:HyperLink>
                        </div>
                    </div>
                </div>
            </div>
        </div>
    </div>
</asp:Content>
