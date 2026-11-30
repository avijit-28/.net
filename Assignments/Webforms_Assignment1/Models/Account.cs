using System;

namespace Webforms_Assignment1.Models
{
    public class Account
    {
        public int AccountId { get; set; }
        public string AccountNumber { get; set; }
        public int CustomerId { get; set; }
        public string CustomerName { get; set; }
        public string PANNumber { get; set; }
        public string AccountType { get; set; }
        public decimal Balance { get; set; }
        public decimal DailyWithdrawalLimit { get; set; }
        public decimal RemainingDailyLimit { get; set; }
        public string AccountStatus { get; set; }

        public string DisplayText => $"{AccountNumber} - {CustomerName} ({AccountType} | Bal: ${Balance:N2})";
    }

    public class BranchSummary
    {
        public decimal TotalDeposits { get; set; }
        public decimal TotalWithdrawals { get; set; }
        public int FlaggedCount { get; set; }
        public int ActiveAccountsCount { get; set; }
    }

    public class TransactionFilter
    {
        public string AccountNumber { get; set; }
        public string TxnType { get; set; }
        public string ApprovalStatus { get; set; }
        public DateTime? StartDate { get; set; }
        public DateTime? EndDate { get; set; }
        public string ReferenceNo { get; set; }
        public string SortExpression { get; set; } = "TxnDate DESC";
    }

    public class TransactionResult
    {
        public bool IsSuccess => StatusCode == 0;
        public int StatusCode { get; set; }
        public string StatusMessage { get; set; }
        public string ReferenceNo { get; set; }
    }
}
