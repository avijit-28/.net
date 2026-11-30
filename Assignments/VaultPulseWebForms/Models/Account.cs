using System;

namespace VaultPulseWebForms.Models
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

        public string DisplayText => $"{AccountNumber} - {CustomerName} ({AccountType} | Bal: ₹{Balance:N2})";
    }
}
