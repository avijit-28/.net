using System;
using System.Collections.Generic;
using System.Web.UI;
using System.Web.UI.WebControls;
using Webforms_Assignment1.BLL;
using Webforms_Assignment1.Models;

namespace Webforms_Assignment1
{
    public partial class UsersRoles : Page
    {
        private readonly AuthBLL _authBLL = new AuthBLL();

        protected void Page_Load(object sender, EventArgs e)
        {
            AuthSession.RequireAuth();

            if (!AuthSession.HasPermission("USER.CREATE")
                && !AuthSession.HasPermission("ROLE.ASSIGN")
                && !AuthSession.HasPermission("USER.DISABLE"))
            {
                Response.Redirect("~/Error.aspx?code=403", true);
                return;
            }

            if (!IsPostBack)
            {
                BindUsers();
                BindPendingRegistrations();
            }
        }

        private void BindUsers()
        {
            try
            {
                List<UserRecord> users = _authBLL.GetAllUsersWithRoles();
                lblUserCount.Text = users.Count.ToString();
                gvUsers.DataSource = users;
                gvUsers.DataBind();
            }
            catch (Exception)
            {
                ShowAlert("Unable to load user directory.", false);
            }
        }

        private void BindPendingRegistrations()
        {
            try
            {
                List<PendingUserRegistration> regs = _authBLL.GetPendingUserRegistrations();
                lblPendingRegCount.Text = regs.Count.ToString();
                gvPendingRegistrations.DataSource = regs;
                gvPendingRegistrations.DataBind();
            }
            catch (Exception)
            {
                lblPendingRegCount.Text = "0";
                gvPendingRegistrations.DataSource = new List<PendingUserRegistration>();
                gvPendingRegistrations.DataBind();
            }
        }

        protected bool CanAssignRole()
        {
            return AuthSession.HasPermission("ROLE.ASSIGN");
        }

        protected bool CanToggleStatus(object userIdObj)
        {
            if (!AuthSession.HasPermission("USER.DISABLE") || userIdObj == null)
            {
                return false;
            }

            if (int.TryParse(userIdObj.ToString(), out int targetId) && AuthSession.CurrentUserId.HasValue)
            {
                return targetId != AuthSession.CurrentUserId.Value;
            }
            return true;
        }

        protected void gvUsers_RowDataBound(object sender, GridViewRowEventArgs e)
        {
            if (e.Row.RowType == DataControlRowType.DataRow)
            {
                UserRecord user = e.Row.DataItem as UserRecord;
                DropDownList ddlRole = e.Row.FindControl("ddlRole") as DropDownList;
                if (user != null && ddlRole != null && !string.IsNullOrEmpty(user.RoleName))
                {
                    if (ddlRole.Items.FindByValue(user.RoleName) != null)
                    {
                        ddlRole.SelectedValue = user.RoleName;
                    }
                }
            }
        }

        protected void gvUsers_RowCommand(object sender, GridViewCommandEventArgs e)
        {
            AuthSession.RequireAuth();

            if (e.CommandName == "AssignRole")
            {
                if (!AuthSession.HasPermission("ROLE.ASSIGN"))
                {
                    ShowAlert("Access denied: ROLE.ASSIGN permission is required.", false);
                    return;
                }

                if (int.TryParse(e.CommandArgument?.ToString(), out int rowIndex) && rowIndex >= 0 && rowIndex < gvUsers.Rows.Count)
                {
                    int targetUserId = Convert.ToInt32(gvUsers.DataKeys[rowIndex].Values["UserId"]);
                    DropDownList ddlRole = gvUsers.Rows[rowIndex].FindControl("ddlRole") as DropDownList;
                    if (ddlRole == null)
                    {
                        ShowAlert("Role selector not found.", false);
                        return;
                    }

                    AuthResult res = _authBLL.AssignUserRole(targetUserId, ddlRole.SelectedValue);
                    ShowAlert(res.Message, res.Success);
                    BindUsers();
                }
            }
            else if (e.CommandName == "ToggleStatus")
            {
                if (!AuthSession.HasPermission("USER.DISABLE"))
                {
                    ShowAlert("Access denied: USER.DISABLE permission is required.", false);
                    return;
                }

                string[] parts = (e.CommandArgument?.ToString() ?? string.Empty).Split('|');
                if (parts.Length == 2 && int.TryParse(parts[0], out int targetUserId) && bool.TryParse(parts[1], out bool currentlyActive))
                {
                    if (AuthSession.CurrentUserId.HasValue && targetUserId == AuthSession.CurrentUserId.Value)
                    {
                        ShowAlert("You cannot disable your own active admin account.", false);
                        return;
                    }

                    AuthResult res = _authBLL.ToggleUserStatus(targetUserId, !currentlyActive);
                    ShowAlert(res.Message, res.Success);
                    BindUsers();
                }
            }
        }

        protected void btnRefresh_Click(object sender, EventArgs e)
        {
            BindUsers();
            BindPendingRegistrations();
        }

        protected void gvPendingRegistrations_RowCommand(object sender, GridViewCommandEventArgs e)
        {
            AuthSession.RequireAuth();
            if (e.CommandName != "ApproveReg" && e.CommandName != "RejectReg")
            {
                return;
            }

            string action = e.CommandName == "ApproveReg" ? "Approve" : "Reject";
            string[] parts = (e.CommandArgument?.ToString() ?? string.Empty).Split('|');
            if (parts.Length >= 1 && int.TryParse(parts[0], out int targetUserId))
            {
                hfRegUserId.Value = targetUserId.ToString();
                hfRegAction.Value = action;
                lblRegModalTitle.Text = action == "Approve" ? "Approve Staff Role Registration" : "Reject Staff Role Registration";
                lblRegTargetUser.Text = parts.Length > 1 ? parts[1] : ("User #" + targetUserId);
                txtRegReason.Text = string.Empty;
                btnConfirmReg.CssClass = action == "Approve" ? "btn btn-success btn-sm" : "btn btn-danger btn-sm";
                btnConfirmReg.Text = action == "Approve" ? "Approve Registration" : "Reject Registration";
                pnlRegModal.Visible = true;
            }
        }

        protected void btnConfirmReg_Click(object sender, EventArgs e)
        {
            AuthSession.RequireAuth();
            if (!int.TryParse(hfRegUserId.Value, out int targetUserId) || targetUserId <= 0)
            {
                ShowAlert("Invalid user ID.", false);
                pnlRegModal.Visible = false;
                return;
            }

            string reason = txtRegReason.Text.Trim();
            if (string.IsNullOrWhiteSpace(reason))
            {
                ShowAlert("A reason is mandatory for registration approval/rejection.", false);
                return;
            }

            AuthResult res = _authBLL.ApproveOrRejectUserRegistration(targetUserId, hfRegAction.Value, reason);
            pnlRegModal.Visible = false;
            ShowAlert(res.Message, res.Success);
            BindPendingRegistrations();
            BindUsers();
        }

        protected void btnCancelReg_Click(object sender, EventArgs e)
        {
            pnlRegModal.Visible = false;
        }

        private void ShowAlert(string message, bool success)
        {
            pnlAlert.Visible = true;
            pnlAlert.CssClass = success ? "alert alert-success mb-3 small" : "alert alert-danger mb-3 small";
            lblAlert.Text = Server.HtmlEncode(message);
        }
    }
}
