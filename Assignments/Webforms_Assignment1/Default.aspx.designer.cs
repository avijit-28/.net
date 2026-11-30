namespace Webforms_Assignment1
{
    public partial class _Default
    {
        protected global::System.Web.UI.UpdatePanel upSummary;
        protected global::System.Web.UI.WebControls.Label lblTotalDeposits;
        protected global::System.Web.UI.WebControls.Label lblTotalWithdrawals;
        protected global::System.Web.UI.WebControls.Label lblFlaggedCount;
        protected global::System.Web.UI.WebControls.Label lblActiveAccounts;

        protected global::System.Web.UI.UpdatePanel upEntry;
        protected global::System.Web.UI.WebControls.Panel pnlAccountBanner;
        protected global::System.Web.UI.WebControls.Label lblBannerCustomer;
        protected global::System.Web.UI.WebControls.Label lblBannerPAN;
        protected global::System.Web.UI.WebControls.Label lblBannerType;
        protected global::System.Web.UI.WebControls.Label lblBannerBalance;
        protected global::System.Web.UI.WebControls.Label lblBannerDailyLimit;
        protected global::System.Web.UI.WebControls.Label lblBannerMaxLimit;

        protected global::System.Web.UI.WebControls.DropDownList ddlSourceAccount;
        protected global::System.Web.UI.WebControls.RequiredFieldValidator rfvSourceAccount;
        protected global::System.Web.UI.WebControls.RadioButtonList rblTxnType;
        protected global::System.Web.UI.HtmlControls.HtmlGenericControl divTargetAccount;
        protected global::System.Web.UI.WebControls.DropDownList ddlTargetAccount;
        protected global::System.Web.UI.WebControls.RequiredFieldValidator rfvTargetAccount;
        protected global::System.Web.UI.WebControls.CompareValidator cvTargetAccount;

        protected global::System.Web.UI.WebControls.TextBox txtAmount;
        protected global::System.Web.UI.WebControls.RequiredFieldValidator rfvAmount;
        protected global::System.Web.UI.WebControls.RangeValidator rvAmount;
        protected global::System.Web.UI.WebControls.TextBox txtRemarks;
        protected global::System.Web.UI.WebControls.Button btnSubmitTxn;

        protected global::System.Web.UI.WebControls.Panel pnlStatus;
        protected global::System.Web.UI.HtmlControls.HtmlGenericControl divAlertClass;
        protected global::System.Web.UI.WebControls.Literal litStatusMessage;
        protected global::System.Web.UI.UpdateProgress upProgressEntry;

        protected global::System.Web.UI.UpdatePanel upGrid;
        protected global::System.Web.UI.WebControls.TextBox txtFilterAccount;
        protected global::System.Web.UI.WebControls.DropDownList ddlFilterTxnType;
        protected global::System.Web.UI.WebControls.DropDownList ddlFilterStatus;
        protected global::System.Web.UI.WebControls.TextBox txtFilterRefNo;
        protected global::System.Web.UI.WebControls.Button btnApplyFilter;
        protected global::System.Web.UI.WebControls.Button btnResetFilter;
        protected global::System.Web.UI.WebControls.Label lblGridMessage;
        protected global::System.Web.UI.WebControls.GridView gvTransactions;
    }
}
