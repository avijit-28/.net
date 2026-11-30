using System;
using System.Data;
using Webforms_Assignment1.DAL;
using Webforms_Assignment1.Models;

namespace Webforms_Assignment1.BLL
{
    public class TransactionBLL
    {
        private readonly TransactionDAL _transactionDAL;

        public TransactionBLL()
        {
            _transactionDAL = new TransactionDAL();
        }

        public TransactionResult ProcessTransaction(int sourceAccountId, int? targetAccountId, string txnType, decimal amount, string remarks)
        {
            // Business tier validation
            if (sourceAccountId <= 0)
            {
                return new TransactionResult { StatusCode = 1, StatusMessage = "Validation: Please select a valid source account." };
            }

            if (amount <= 0.00m)
            {
                return new TransactionResult { StatusCode = 1, StatusMessage = "Validation: Transaction amount must be strictly greater than zero." };
            }

            if (string.IsNullOrWhiteSpace(txnType) || (txnType != "Deposit" && txnType != "Withdrawal" && txnType != "Transfer"))
            {
                return new TransactionResult { StatusCode = 1, StatusMessage = "Validation: Please specify a valid transaction type (Deposit, Withdrawal, or Transfer)." };
            }

            if (txnType == "Transfer")
            {
                if (!targetAccountId.HasValue || targetAccountId.Value <= 0)
                {
                    return new TransactionResult { StatusCode = 1, StatusMessage = "Validation: Target beneficiary account must be selected for intra-bank transfers." };
                }

                if (sourceAccountId == targetAccountId.Value)
                {
                    return new TransactionResult { StatusCode = 1, StatusMessage = "Validation: Source account and Target account cannot be identical." };
                }
            }

            return _transactionDAL.ProcessTransaction(sourceAccountId, targetAccountId, txnType, amount, remarks);
        }

        public DataTable GetTransactions(TransactionFilter filter)
        {
            return _transactionDAL.GetTransactionsDataTable(filter);
        }

        public TransactionResult UpdateTransactionReview(int txnId, string newStatus, string remarks)
        {
            if (txnId <= 0)
            {
                return new TransactionResult { StatusCode = 1, StatusMessage = "Validation: Invalid Transaction ID." };
            }

            if (string.IsNullOrWhiteSpace(newStatus) || (newStatus != "Posted" && newStatus != "Flagged" && newStatus != "Reversed"))
            {
                return new TransactionResult { StatusCode = 1, StatusMessage = "Validation: Invalid review status specified." };
            }

            return _transactionDAL.UpdateTransactionReview(txnId, newStatus, remarks);
        }

        public TransactionResult DeleteOrVoidTransaction(int txnId)
        {
            if (txnId <= 0)
            {
                return new TransactionResult { StatusCode = 1, StatusMessage = "Validation: Invalid Transaction ID." };
            }

            return _transactionDAL.DeleteOrVoidTransaction(txnId);
        }

        public BranchSummary GetBranchSummary()
        {
            return _transactionDAL.GetBranchSummary();
        }
    }
}
