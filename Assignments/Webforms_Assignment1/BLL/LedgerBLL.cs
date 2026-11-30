using System;
using System.Collections.Generic;
using System.Data;
using System.Security.Cryptography;
using System.Text;
using Webforms_Assignment1.DAL;
using Webforms_Assignment1.Models;

namespace Webforms_Assignment1.BLL
{
    public class LedgerBLL
    {
        private const decimal MaxSingleTransactionAmount = 100000000m; // 10 Crore INR safety cap

        private readonly LedgerDAL _ledgerDAL;
        private readonly AuditBLL _auditBLL;

        public LedgerBLL()
        {
            _ledgerDAL = new LedgerDAL();
            _auditBLL = new AuditBLL();
        }

        public LedgerTransactionResult PostTransaction(LedgerTransactionRequest request)
        {
            if (!AuthSession.IsAuthenticated || !AuthSession.CurrentUserId.HasValue)
            {
                return DeniedResult("AUTH.REQUIRED", "TransactionHeader", null, "Authentication is required to post transactions.");
            }

            if (request == null)
            {
                return new LedgerTransactionResult { StatusCode = 1, StatusMessage = "Validation: Transaction request is required." };
            }

            if (string.IsNullOrWhiteSpace(request.TxnType) ||
                (request.TxnType != "Deposit" && request.TxnType != "Withdrawal" && request.TxnType != "Transfer"))
            {
                return new LedgerTransactionResult { StatusCode = 1, StatusMessage = "Validation: Transaction type must be Deposit, Withdrawal, or Transfer." };
            }

            string requiredPerm = GetInitiatePermission(request.TxnType);
            if (!AuthSession.HasPermission(requiredPerm))
            {
                return DeniedResult("RBAC.DENIED", "TransactionHeader", request.SourceAccountId.ToString(),
                    $"Access denied: {requiredPerm} permission is required for {request.TxnType}.");
            }

            if (IsCustomerRole())
            {
                if (request.TxnType != "Transfer")
                {
                    return DeniedResult("RBAC.CUSTOMER_TRANSFER_ONLY", "TransactionHeader", request.SourceAccountId.ToString(),
                        "Customers can only initiate self-service intra-bank transfers.");
                }

                List<BranchAccountInfo> ownAccounts = _ledgerDAL.GetCustomerOwnAccounts(AuthSession.CurrentUserId.Value);
                bool ownsSource = ownAccounts.Exists(a => a.AccountId == request.SourceAccountId);
                if (!ownsSource)
                {
                    return DeniedResult("RBAC.ACCOUNT_OWNERSHIP_DENIED", "TransactionHeader", request.SourceAccountId.ToString(),
                        "Access denied: You can only transfer from your own account.");
                }
            }

            if (request.SourceAccountId <= 0)
            {
                return new LedgerTransactionResult { StatusCode = 1, StatusMessage = "Validation: Please select a valid source account." };
            }

            if (request.Amount <= 0m)
            {
                return new LedgerTransactionResult { StatusCode = 1, StatusMessage = "Validation: Transaction amount must be strictly greater than zero." };
            }

            if (request.Amount > MaxSingleTransactionAmount)
            {
                return new LedgerTransactionResult { StatusCode = 1, StatusMessage = $"Validation: Amount exceeds single-transaction cap of ₹{MaxSingleTransactionAmount:N2}." };
            }

            if (decimal.Round(request.Amount, 4) != request.Amount)
            {
                return new LedgerTransactionResult { StatusCode = 1, StatusMessage = "Validation: Amount cannot have more than 4 decimal places." };
            }

            if (request.TxnType == "Transfer")
            {
                if (!request.TargetAccountId.HasValue || request.TargetAccountId.Value <= 0)
                {
                    return new LedgerTransactionResult { StatusCode = 1, StatusMessage = "Validation: Target beneficiary account must be selected for transfers." };
                }

                if (request.SourceAccountId == request.TargetAccountId.Value)
                {
                    return new LedgerTransactionResult { StatusCode = 1, StatusMessage = "Validation: Source and target accounts cannot be identical." };
                }
            }
            else
            {
                request.TargetAccountId = null;
            }

            if (!string.IsNullOrWhiteSpace(request.IdempotencyKey))
            {
                string trimmedKey = request.IdempotencyKey.Trim();
                if (trimmedKey.Length > 100)
                {
                    return new LedgerTransactionResult { StatusCode = 1, StatusMessage = "Validation: Idempotency key cannot exceed 100 characters." };
                }

                request.IdempotencyKey = trimmedKey;
                if (string.IsNullOrWhiteSpace(request.RequestFingerprint))
                {
                    request.RequestFingerprint = ComputeRequestFingerprint(AuthSession.CurrentUserId.Value, request);
                }
            }

            return _ledgerDAL.PostLedgerTransaction(request, AuthSession.CurrentUserId.Value, AuthSession.GetClientIp());
        }

        public LedgerTransactionResult ApproveTransaction(long transactionId, string reason)
        {
            return ApproveOrRejectTransaction(transactionId, "Approve", reason);
        }

        public LedgerTransactionResult RejectTransaction(long transactionId, string reason)
        {
            return ApproveOrRejectTransaction(transactionId, "Reject", reason);
        }

        public LedgerTransactionResult ApproveOrRejectTransaction(long transactionId, string decision, string reason)
        {
            if (!AuthSession.IsAuthenticated || !AuthSession.CurrentUserId.HasValue)
            {
                return DeniedResult("AUTH.REQUIRED", "TransactionHeader", transactionId.ToString(), "Authentication is required.");
            }

            if (transactionId <= 0)
            {
                return new LedgerTransactionResult { StatusCode = 1, StatusMessage = "Validation: Invalid transaction ID." };
            }

            if (decision != "Approve" && decision != "Reject")
            {
                return new LedgerTransactionResult { StatusCode = 1, StatusMessage = "Validation: Decision must be Approve or Reject." };
            }

            string requiredPerm = decision == "Approve" ? "TXN.APPROVE" : "TXN.REJECT";
            if (!AuthSession.HasPermission(requiredPerm))
            {
                return DeniedResult("RBAC.DENIED", "TransactionHeader", transactionId.ToString(),
                    $"Access denied: {requiredPerm} permission is required.");
            }

            if (decision == "Reject" && string.IsNullOrWhiteSpace(reason))
            {
                return new LedgerTransactionResult { StatusCode = 1, StatusMessage = "Validation: A reason is mandatory when rejecting a transaction." };
            }

            return _ledgerDAL.ApproveOrRejectTransaction(transactionId, AuthSession.CurrentUserId.Value, decision, reason, AuthSession.GetClientIp());
        }

        public LedgerTransactionResult ReverseTransaction(long transactionId, string reason)
        {
            if (!AuthSession.IsAuthenticated || !AuthSession.CurrentUserId.HasValue)
            {
                return DeniedResult("AUTH.REQUIRED", "TransactionHeader", transactionId.ToString(), "Authentication is required.");
            }

            if (!AuthSession.HasPermission("TXN.REVERSE"))
            {
                return DeniedResult("RBAC.DENIED", "TransactionHeader", transactionId.ToString(),
                    "Access denied: TXN.REVERSE permission is required.");
            }

            if (transactionId <= 0)
            {
                return new LedgerTransactionResult { StatusCode = 1, StatusMessage = "Validation: Invalid transaction ID." };
            }

            if (string.IsNullOrWhiteSpace(reason))
            {
                return new LedgerTransactionResult { StatusCode = 1, StatusMessage = "Validation: A reversal reason is mandatory." };
            }

            return _ledgerDAL.ReverseTransaction(transactionId, AuthSession.CurrentUserId.Value, reason, AuthSession.GetClientIp());
        }

        public DataTable GetLedgerTransactions(LedgerTransactionFilter filter)
        {
            if (!AuthSession.IsAuthenticated)
            {
                throw new UnauthorizedAccessException("Authentication is required.");
            }

            if (IsCustomerRole())
            {
                throw new UnauthorizedAccessException("Access denied: Customers must use GetCustomerOwnTransactions.");
            }

            bool canReadAll = AuthSession.HasPermission("TXN.READ_ALL");
            bool canReadBranch = AuthSession.HasPermission("TXN.READ_BRANCH");

            if (!canReadAll && !canReadBranch)
            {
                throw new UnauthorizedAccessException("Access denied: Transaction read permission is required.");
            }

            var effectiveFilter = filter ?? new LedgerTransactionFilter();
            if (!canReadAll && AuthSession.CurrentBranchId.HasValue)
            {
                effectiveFilter.BranchId = AuthSession.CurrentBranchId.Value;
            }

            return _ledgerDAL.GetLedgerTransactions(effectiveFilter);
        }

        public List<ApprovalItem> GetPendingApprovals(int? branchId = null)
        {
            if (!AuthSession.IsAuthenticated)
            {
                throw new UnauthorizedAccessException("Authentication is required.");
            }

            if (IsCustomerRole())
            {
                throw new UnauthorizedAccessException("Access denied: Staff role required.");
            }

            if (!AuthSession.HasPermission("TXN.APPROVE") &&
                !AuthSession.HasPermission("TXN.REJECT") &&
                !AuthSession.HasPermission("TXN.READ_BRANCH") &&
                !AuthSession.HasPermission("TXN.READ_ALL"))
            {
                throw new UnauthorizedAccessException("Access denied: Approval queue permission is required.");
            }

            int? effectiveBranchId = branchId;
            if (!AuthSession.HasPermission("TXN.READ_ALL") && AuthSession.CurrentBranchId.HasValue)
            {
                effectiveBranchId = AuthSession.CurrentBranchId.Value;
            }

            return _ledgerDAL.GetPendingApprovals(effectiveBranchId);
        }

        public ReconciliationRow GetReconciliationReport(int? branchId = null)
        {
            if (!AuthSession.IsAuthenticated || IsCustomerRole())
            {
                throw new UnauthorizedAccessException("Access denied: Staff role required.");
            }

            if (!AuthSession.HasPermission("REPORT.BRANCH.READ") &&
                !AuthSession.HasPermission("TXN.READ_BRANCH") &&
                !AuthSession.HasPermission("TXN.READ_ALL"))
            {
                throw new UnauthorizedAccessException("Access denied: REPORT.BRANCH.READ or TXN.READ_BRANCH permission is required.");
            }

            int? effectiveBranchId = branchId;
            if (!AuthSession.HasPermission("TXN.READ_ALL") && AuthSession.CurrentBranchId.HasValue)
            {
                effectiveBranchId = AuthSession.CurrentBranchId.Value;
            }

            return _ledgerDAL.GetReconciliationReport(effectiveBranchId);
        }

        public LedgerTransactionResult FreezeOrUnfreezeAccount(int accountId, string newStatus, string reason)
        {
            if (!AuthSession.IsAuthenticated || !AuthSession.CurrentUserId.HasValue)
            {
                return DeniedResult("AUTH.REQUIRED", "Account", accountId.ToString(), "Authentication is required.");
            }

            if (accountId <= 0)
            {
                return new LedgerTransactionResult { StatusCode = 1, StatusMessage = "Validation: Invalid account ID." };
            }

            if (newStatus != "Active" && newStatus != "Frozen")
            {
                return new LedgerTransactionResult { StatusCode = 1, StatusMessage = "Validation: Status must be Active or Frozen." };
            }

            string requiredPerm = newStatus == "Frozen" ? "ACCOUNT.FREEZE" : "ACCOUNT.UNFREEZE";
            if (!AuthSession.HasPermission(requiredPerm))
            {
                return DeniedResult("RBAC.DENIED", "Account", accountId.ToString(),
                    $"Access denied: {requiredPerm} permission is required.");
            }

            if (string.IsNullOrWhiteSpace(reason))
            {
                return new LedgerTransactionResult { StatusCode = 1, StatusMessage = "Validation: A reason is mandatory for account status changes." };
            }

            return _ledgerDAL.FreezeOrUnfreezeAccount(accountId, newStatus, AuthSession.CurrentUserId.Value, reason);
        }

        public List<BranchAccountInfo> GetAccountsByBranch(int? branchId = null)
        {
            int? effectiveBranchId = ResolveAccountBranchScope(branchId);
            return _ledgerDAL.GetAccountsByBranch(effectiveBranchId);
        }

        public DataTable GetAccountsByBranchTable(int? branchId = null)
        {
            int? effectiveBranchId = ResolveAccountBranchScope(branchId);
            return _ledgerDAL.GetAccountsByBranchTable(effectiveBranchId);
        }

        public List<BranchAccountInfo> GetCustomerOwnAccounts()
        {
            if (!AuthSession.IsAuthenticated || !AuthSession.CurrentUserId.HasValue)
            {
                throw new UnauthorizedAccessException("Authentication is required.");
            }

            return _ledgerDAL.GetCustomerOwnAccounts(AuthSession.CurrentUserId.Value);
        }

        public DataTable GetCustomerOwnTransactions(string txnType = null, string status = null)
        {
            if (!AuthSession.IsAuthenticated || !AuthSession.CurrentUserId.HasValue)
            {
                throw new UnauthorizedAccessException("Authentication is required.");
            }

            return _ledgerDAL.GetCustomerOwnTransactions(AuthSession.CurrentUserId.Value, txnType, status);
        }

        public List<BranchAccountInfo> GetCustomerAccounts()
        {
            return GetCustomerOwnAccounts();
        }

        public DataTable GetCustomerTransactions()
        {
            return GetCustomerOwnTransactions();
        }

        public LedgerTransactionResult CreateCustomerAccount(
            string fullName,
            string panNumber,
            string mobileNo,
            string accountType,
            decimal initialDeposit)
        {
            return CreateCustomerAccount(fullName, panNumber, mobileNo, accountType, initialDeposit, AuthSession.CurrentBranchCode);
        }

        public LedgerTransactionResult CreateCustomerAccount(
            string fullName,
            string panNumber,
            string mobileNo,
            string accountType,
            decimal initialDeposit,
            string branchCode)
        {
            if (!AuthSession.IsAuthenticated || !AuthSession.CurrentUserId.HasValue)
            {
                return DeniedResult("AUTH.REQUIRED", "Account", null, "Authentication is required.");
            }

            if (!AuthSession.HasPermission("ACCOUNT.CREATE"))
            {
                return DeniedResult("RBAC.DENIED", "Account", null, "Access denied: ACCOUNT.CREATE permission is required.");
            }

            if (string.IsNullOrWhiteSpace(fullName) || string.IsNullOrWhiteSpace(panNumber) || string.IsNullOrWhiteSpace(mobileNo))
            {
                return new LedgerTransactionResult { StatusCode = 1, StatusMessage = "Validation: Customer full name, PAN number, and mobile number are required." };
            }

            if (panNumber.Trim().Length != 10)
            {
                return new LedgerTransactionResult { StatusCode = 1, StatusMessage = "Validation: PAN number must be 10 characters." };
            }

            if (accountType != "Savings" && accountType != "Current")
            {
                return new LedgerTransactionResult { StatusCode = 1, StatusMessage = "Validation: Account type must be Savings or Current." };
            }

            if (initialDeposit < 0m || decimal.Round(initialDeposit, 4) != initialDeposit)
            {
                return new LedgerTransactionResult { StatusCode = 1, StatusMessage = "Validation: Initial deposit must be a non-negative amount with at most 4 decimal places." };
            }

            string effectiveBranchCode = string.IsNullOrWhiteSpace(branchCode)
                ? (string.IsNullOrWhiteSpace(AuthSession.CurrentBranchCode) ? "DEL-01" : AuthSession.CurrentBranchCode.Trim())
                : branchCode.Trim();

            return _ledgerDAL.CreateCustomerAccount(
                fullName,
                panNumber,
                mobileNo,
                accountType,
                initialDeposit,
                effectiveBranchCode,
                AuthSession.CurrentUserId.Value);
        }

        private static int? ResolveAccountBranchScope(int? requestedBranchId)
        {
            if (!AuthSession.IsAuthenticated)
            {
                throw new UnauthorizedAccessException("Authentication is required.");
            }

            if (IsCustomerRole())
            {
                throw new UnauthorizedAccessException("Access denied: Customers must use GetCustomerOwnAccounts.");
            }

            bool canReadAll = AuthSession.HasPermission("TXN.READ_ALL");
            bool canReadBranch = AuthSession.HasPermission("ACCOUNT.READ_BRANCH");

            if (!canReadAll && !canReadBranch)
            {
                throw new UnauthorizedAccessException("Access denied: Account read permission is required.");
            }

            if (!canReadAll && AuthSession.CurrentBranchId.HasValue)
            {
                return AuthSession.CurrentBranchId.Value;
            }

            return requestedBranchId;
        }

        private static bool IsCustomerRole()
        {
            return string.Equals(AuthSession.CurrentRole, "Customer", StringComparison.OrdinalIgnoreCase);
        }

        private static string GetInitiatePermission(string txnType)
        {
            switch (txnType)
            {
                case "Deposit":
                    return "TXN.DEPOSIT.INITIATE";
                case "Withdrawal":
                    return "TXN.WITHDRAW.INITIATE";
                case "Transfer":
                    return "TXN.TRANSFER.INITIATE";
                default:
                    return "TXN.DEPOSIT.INITIATE";
            }
        }

        private static string ComputeRequestFingerprint(int userId, LedgerTransactionRequest request)
        {
            string payload = $"{userId}|{request.SourceAccountId}|{request.TargetAccountId?.ToString() ?? ""}|{request.TxnType}|{request.Amount:F4}|{(request.Currency ?? "INR").ToUpperInvariant()}";
            using (SHA256 sha = SHA256.Create())
            {
                byte[] hash = sha.ComputeHash(Encoding.UTF8.GetBytes(payload));
                return BitConverter.ToString(hash).Replace("-", string.Empty).ToLowerInvariant();
            }
        }

        private LedgerTransactionResult DeniedResult(string reasonCode, string entityType, string entityId, string message)
        {
            try
            {
                _auditBLL.LogEvent("RBAC.ACCESS_DENIED", entityType, entityId, "Denied", reasonCode, null);
            }
            catch
            {
                // Never mask authorization denial if audit write fails
            }

            return new LedgerTransactionResult
            {
                StatusCode = 1,
                StatusMessage = message
            };
        }

        public LedgerTransactionResult SubmitAccountOpeningRequest(AccountOpeningRequestInput req)
        {
            if (!AuthSession.IsAuthenticated || !AuthSession.CurrentUserId.HasValue)
                return new LedgerTransactionResult { StatusCode = 1, StatusMessage = "Authentication required." };

            if (req == null)
                return new LedgerTransactionResult { StatusCode = 1, StatusMessage = "Application details are required." };

            if (string.IsNullOrWhiteSpace(req.FullName) || string.IsNullOrWhiteSpace(req.Bio) ||
                string.IsNullOrWhiteSpace(req.AadhaarNumber) || string.IsNullOrWhiteSpace(req.PANNumber) ||
                string.IsNullOrWhiteSpace(req.MobileNo) || string.IsNullOrWhiteSpace(req.ResidentialAddress))
            {
                return new LedgerTransactionResult { StatusCode = 1, StatusMessage = "All mandatory KYC fields (Name, DOB, Gender, Bio, Aadhaar, PAN, Mobile, Address) are required." };
            }

            if (req.DateOfBirth > DateTime.Today.AddYears(-18))
                return new LedgerTransactionResult { StatusCode = 1, StatusMessage = "Applicant must be at least 18 years old." };

            if (!System.Text.RegularExpressions.Regex.IsMatch(req.AadhaarNumber.Trim(), @"^[0-9]{12}$"))
                return new LedgerTransactionResult { StatusCode = 1, StatusMessage = "Aadhaar number must be exactly 12 digits." };

            if (!System.Text.RegularExpressions.Regex.IsMatch(req.PANNumber.Trim().ToUpperInvariant(), @"^[A-Z]{5}[0-9]{4}[A-Z]{1}$"))
                return new LedgerTransactionResult { StatusCode = 1, StatusMessage = "Invalid PAN format (e.g. ABCDE1234F)." };

            if (!System.Text.RegularExpressions.Regex.IsMatch(req.MobileNo.Trim(), @"^[6-9][0-9]{9}$"))
                return new LedgerTransactionResult { StatusCode = 1, StatusMessage = "Mobile number must be a valid 10-digit Indian mobile number." };

            if (req.AccountType == "Savings" && req.InitialDeposit < 1000m)
                return new LedgerTransactionResult { StatusCode = 1, StatusMessage = "Minimum initial deposit for Savings account is Rs. 1,000.00." };

            if (req.AccountType == "Current" && req.InitialDeposit < 5000m)
                return new LedgerTransactionResult { StatusCode = 1, StatusMessage = "Minimum initial deposit for Current account is Rs. 5,000.00." };

            req.UserId = AuthSession.CurrentUserId.Value;
            return _ledgerDAL.SubmitAccountOpeningRequest(req);
        }

        public DataTable GetMyAccountOpeningRequests()
        {
            if (!AuthSession.IsAuthenticated || !AuthSession.CurrentUserId.HasValue)
                return new DataTable();

            return _ledgerDAL.GetMyAccountOpeningRequests(AuthSession.CurrentUserId.Value);
        }

        public DataTable GetPendingAccountOpeningRequests()
        {
            if (!AuthSession.IsAuthenticated || !AuthSession.CurrentUserId.HasValue)
                return new DataTable();

            return _ledgerDAL.GetPendingAccountOpeningRequests(AuthSession.CurrentUserId.Value);
        }

        public LedgerTransactionResult ApproveOrRejectAccountOpeningRequest(int requestId, string decision, string reason)
        {
            if (!AuthSession.IsAuthenticated || !AuthSession.CurrentUserId.HasValue)
                return new LedgerTransactionResult { StatusCode = 1, StatusMessage = "Authentication required." };

            string role = AuthSession.CurrentRole;
            if (role != "BranchManager" && role != "SecurityAdmin" && role != "SystemAdmin")
                return DeniedResult("ACCOUNT.OPEN_APPROVE", "AccountOpeningRequest", requestId.ToString(),
                    "Authorization Denied: Only Bank Manager can approve or reject customer bank account opening requests.");

            if (decision == "Reject" && string.IsNullOrWhiteSpace(reason))
                return new LedgerTransactionResult { StatusCode = 1, StatusMessage = "Please provide a reason when rejecting an application." };

            return _ledgerDAL.ApproveOrRejectAccountOpeningRequest(requestId, AuthSession.CurrentUserId.Value, decision, reason);
        }
    }
}
