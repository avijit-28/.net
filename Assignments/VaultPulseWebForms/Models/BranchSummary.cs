using System;

namespace VaultPulseWebForms.Models
{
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
