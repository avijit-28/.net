using System;

namespace Webforms_Assignment1.Models
{
    public class LedgerTransactionRequest
    {
        public int SourceAccountId { get; set; }
        public int? TargetAccountId { get; set; }
        public string TxnType { get; set; }
        public decimal Amount { get; set; }
        public string Currency { get; set; } = "INR";
        public string Remarks { get; set; }
        public string IdempotencyKey { get; set; }
        public string RequestFingerprint { get; set; }
    }

    public class LedgerTransactionResult
    {
        public bool IsSuccess => StatusCode == 0;
        public int StatusCode { get; set; }
        public string StatusMessage { get; set; }
        public long? TransactionId { get; set; }
        public string ReferenceNo { get; set; }
        public long? ReversalTransactionId { get; set; }
    }

    public class LedgerTransactionFilter
    {
        public int? BranchId { get; set; }
        public int? AccountId { get; set; }
        public string TxnType { get; set; }
        public string Status { get; set; }
        public DateTime? FromDate { get; set; }
        public DateTime? ToDate { get; set; }
    }

    public class ApprovalItem
    {
        public long TransactionId { get; set; }
        public string ReferenceNo { get; set; }
        public int? BranchId { get; set; }
        public string BranchCode { get; set; }
        public int SourceAccountId { get; set; }
        public string SourceAccountNumber { get; set; }
        public int? TargetAccountId { get; set; }
        public string TargetAccountNumber { get; set; }
        public string TxnType { get; set; }
        public decimal Amount { get; set; }
        public string Currency { get; set; }
        public string TransactionStatus { get; set; }
        public string ApprovalStatus { get; set; }
        public string RiskStatus { get; set; }
        public int? InitiatedByUserId { get; set; }
        public string InitiatedByUsername { get; set; }
        public string Remarks { get; set; }
        public DateTime CreatedAtUtc { get; set; }
        public string RiskReason { get; set; }
    }

    public class ReconciliationRow
    {
        public decimal TotalDebits { get; set; }
        public decimal TotalCredits { get; set; }
        public decimal NetImbalance { get; set; }
        public int PostedTransactionCount { get; set; }
        public int PendingApprovalCount { get; set; }
        public int ActiveAccountCount { get; set; }
        public bool IsBalanced => NetImbalance == 0m;
    }

    public class AuditLogFilter
    {
        public string ActionCode { get; set; }
        public int? ActorUserId { get; set; }
        public int TopN { get; set; } = 200;
    }

    public class AuditEventRecord
    {
        public long AuditEventId { get; set; }
        public DateTime OccurredAtUtc { get; set; }
        public int? ActorUserId { get; set; }
        public string ActorUsername { get; set; }
        public string ActorRoleSnapshot { get; set; }
        public int? BranchId { get; set; }
        public string ActionCode { get; set; }
        public string EntityType { get; set; }
        public string EntityId { get; set; }
        public string CorrelationId { get; set; }
        public string Outcome { get; set; }
        public string ReasonCode { get; set; }
        public string SourceIp { get; set; }
        public string DetailsJson { get; set; }
    }

    public class BranchInfo
    {
        public int BranchId { get; set; }
        public string BranchCode { get; set; }
        public string BranchName { get; set; }
        public string City { get; set; }
        public bool IsActive { get; set; }
    }

    public class BranchAccountInfo
    {
        public int AccountId { get; set; }
        public string AccountNumber { get; set; }
        public int CustomerId { get; set; }
        public string CustomerName { get; set; }
        public string PANNumber { get; set; }
        public string AccountType { get; set; }
        public decimal Balance { get; set; }
        public decimal AvailableBalance { get; set; }
        public decimal DailyWithdrawalLimit { get; set; }
        public string AccountStatus { get; set; }
        public int? BranchId { get; set; }
        public string BranchCode { get; set; }
        public string BranchName { get; set; }

        public string DisplayText => $"{AccountNumber} - {CustomerName} ({AccountType} | Bal: ₹{Balance:N2})";
    }
}
