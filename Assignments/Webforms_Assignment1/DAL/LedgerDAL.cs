using System;
using System.Collections.Generic;
using System.Data;
using System.Data.SqlClient;
using Webforms_Assignment1.Models;

namespace Webforms_Assignment1.DAL
{
    public class LedgerDAL
    {
        public LedgerTransactionResult PostLedgerTransaction(LedgerTransactionRequest request, int initiatedByUserId, string sourceIp)
        {
            var result = new LedgerTransactionResult();

            using (SqlConnection conn = DbHelper.GetConnection())
            using (SqlCommand cmd = new SqlCommand("dbo.usp_PostLedgerTransaction", conn))
            {
                cmd.CommandType = CommandType.StoredProcedure;

                cmd.Parameters.Add("@SourceAccountId", SqlDbType.Int).Value = request.SourceAccountId;

                cmd.Parameters.Add("@TargetAccountId", SqlDbType.Int).Value =
                    request.TargetAccountId.HasValue ? (object)request.TargetAccountId.Value : DBNull.Value;

                cmd.Parameters.Add("@TxnType", SqlDbType.VarChar, 20).Value = request.TxnType.Trim();

                SqlParameter pAmount = new SqlParameter("@Amount", SqlDbType.Decimal)
                {
                    Precision = 19,
                    Scale = 4,
                    Value = request.Amount
                };
                cmd.Parameters.Add(pAmount);

                cmd.Parameters.Add("@Currency", SqlDbType.VarChar, 10).Value =
                    string.IsNullOrWhiteSpace(request.Currency) ? "INR" : request.Currency.Trim().ToUpperInvariant();

                cmd.Parameters.Add("@Remarks", SqlDbType.NVarChar, 255).Value =
                    string.IsNullOrWhiteSpace(request.Remarks) ? (object)DBNull.Value : request.Remarks.Trim();

                cmd.Parameters.Add("@InitiatedByUserId", SqlDbType.Int).Value = initiatedByUserId;

                cmd.Parameters.Add("@IdempotencyKey", SqlDbType.VarChar, 100).Value =
                    string.IsNullOrWhiteSpace(request.IdempotencyKey) ? (object)DBNull.Value : request.IdempotencyKey.Trim();

                cmd.Parameters.Add("@RequestFingerprint", SqlDbType.VarChar, 128).Value =
                    string.IsNullOrWhiteSpace(request.RequestFingerprint) ? (object)DBNull.Value : request.RequestFingerprint.Trim();

                cmd.Parameters.Add("@SourceIp", SqlDbType.VarChar, 45).Value =
                    string.IsNullOrWhiteSpace(sourceIp) ? (object)DBNull.Value : sourceIp.Trim();

                SqlParameter pTxnId = new SqlParameter("@TransactionId", SqlDbType.BigInt)
                {
                    Direction = ParameterDirection.Output
                };
                cmd.Parameters.Add(pTxnId);

                SqlParameter pRef = new SqlParameter("@ReferenceNo", SqlDbType.VarChar, 50)
                {
                    Direction = ParameterDirection.Output
                };
                cmd.Parameters.Add(pRef);

                SqlParameter pCode = new SqlParameter("@StatusCode", SqlDbType.Int)
                {
                    Direction = ParameterDirection.Output
                };
                cmd.Parameters.Add(pCode);

                SqlParameter pMsg = new SqlParameter("@StatusMessage", SqlDbType.VarChar, 255)
                {
                    Direction = ParameterDirection.Output
                };
                cmd.Parameters.Add(pMsg);

                conn.Open();
                cmd.ExecuteNonQuery();

                result.TransactionId = pTxnId.Value != DBNull.Value ? Convert.ToInt64(pTxnId.Value) : (long?)null;
                result.ReferenceNo = pRef.Value != DBNull.Value ? pRef.Value.ToString() : string.Empty;
                result.StatusCode = pCode.Value != DBNull.Value ? Convert.ToInt32(pCode.Value) : 1;
                result.StatusMessage = pMsg.Value != DBNull.Value ? pMsg.Value.ToString() : "No status returned.";
            }

            return result;
        }

        public LedgerTransactionResult ApproveOrRejectTransaction(long transactionId, int actorUserId, string decision, string reason, string sourceIp)
        {
            var result = new LedgerTransactionResult { TransactionId = transactionId };

            using (SqlConnection conn = DbHelper.GetConnection())
            using (SqlCommand cmd = new SqlCommand("dbo.usp_ApproveOrRejectTransaction", conn))
            {
                cmd.CommandType = CommandType.StoredProcedure;

                cmd.Parameters.Add("@TransactionId", SqlDbType.BigInt).Value = transactionId;
                cmd.Parameters.Add("@ActorUserId", SqlDbType.Int).Value = actorUserId;
                cmd.Parameters.Add("@Decision", SqlDbType.VarChar, 20).Value = decision.Trim();

                cmd.Parameters.Add("@Reason", SqlDbType.NVarChar, 255).Value =
                    string.IsNullOrWhiteSpace(reason) ? (object)DBNull.Value : reason.Trim();

                cmd.Parameters.Add("@SourceIp", SqlDbType.VarChar, 45).Value =
                    string.IsNullOrWhiteSpace(sourceIp) ? (object)DBNull.Value : sourceIp.Trim();

                SqlParameter pCode = new SqlParameter("@StatusCode", SqlDbType.Int)
                {
                    Direction = ParameterDirection.Output
                };
                cmd.Parameters.Add(pCode);

                SqlParameter pMsg = new SqlParameter("@StatusMessage", SqlDbType.VarChar, 255)
                {
                    Direction = ParameterDirection.Output
                };
                cmd.Parameters.Add(pMsg);

                conn.Open();
                cmd.ExecuteNonQuery();

                result.StatusCode = pCode.Value != DBNull.Value ? Convert.ToInt32(pCode.Value) : 1;
                result.StatusMessage = pMsg.Value != DBNull.Value ? pMsg.Value.ToString() : "No status returned.";
            }

            return result;
        }

        public LedgerTransactionResult ReverseTransaction(long transactionId, int actorUserId, string reason, string sourceIp)
        {
            var result = new LedgerTransactionResult { TransactionId = transactionId };

            using (SqlConnection conn = DbHelper.GetConnection())
            using (SqlCommand cmd = new SqlCommand("dbo.usp_ReverseTransaction", conn))
            {
                cmd.CommandType = CommandType.StoredProcedure;

                cmd.Parameters.Add("@TransactionId", SqlDbType.BigInt).Value = transactionId;
                cmd.Parameters.Add("@ActorUserId", SqlDbType.Int).Value = actorUserId;

                cmd.Parameters.Add("@Reason", SqlDbType.NVarChar, 255).Value =
                    string.IsNullOrWhiteSpace(reason) ? (object)DBNull.Value : reason.Trim();

                cmd.Parameters.Add("@SourceIp", SqlDbType.VarChar, 45).Value =
                    string.IsNullOrWhiteSpace(sourceIp) ? (object)DBNull.Value : sourceIp.Trim();

                SqlParameter pRevId = new SqlParameter("@ReversalTransactionId", SqlDbType.BigInt)
                {
                    Direction = ParameterDirection.Output
                };
                cmd.Parameters.Add(pRevId);

                SqlParameter pCode = new SqlParameter("@StatusCode", SqlDbType.Int)
                {
                    Direction = ParameterDirection.Output
                };
                cmd.Parameters.Add(pCode);

                SqlParameter pMsg = new SqlParameter("@StatusMessage", SqlDbType.VarChar, 255)
                {
                    Direction = ParameterDirection.Output
                };
                cmd.Parameters.Add(pMsg);

                conn.Open();
                cmd.ExecuteNonQuery();

                result.ReversalTransactionId = pRevId.Value != DBNull.Value ? Convert.ToInt64(pRevId.Value) : (long?)null;
                result.StatusCode = pCode.Value != DBNull.Value ? Convert.ToInt32(pCode.Value) : 1;
                result.StatusMessage = pMsg.Value != DBNull.Value ? pMsg.Value.ToString() : "No status returned.";
            }

            return result;
        }

        public DataTable GetLedgerTransactions(LedgerTransactionFilter filter)
        {
            DataTable dt = new DataTable();

            using (SqlConnection conn = DbHelper.GetConnection())
            using (SqlCommand cmd = new SqlCommand("dbo.usp_GetLedgerTransactions", conn))
            using (SqlDataAdapter da = new SqlDataAdapter(cmd))
            {
                cmd.CommandType = CommandType.StoredProcedure;

                cmd.Parameters.Add("@BranchId", SqlDbType.Int).Value =
                    (filter != null && filter.BranchId.HasValue) ? (object)filter.BranchId.Value : DBNull.Value;

                cmd.Parameters.Add("@AccountId", SqlDbType.Int).Value =
                    (filter != null && filter.AccountId.HasValue && filter.AccountId.Value > 0) ? (object)filter.AccountId.Value : DBNull.Value;

                cmd.Parameters.Add("@TxnType", SqlDbType.VarChar, 20).Value =
                    string.IsNullOrWhiteSpace(filter?.TxnType) || filter.TxnType == "All" ? (object)DBNull.Value : filter.TxnType.Trim();

                cmd.Parameters.Add("@Status", SqlDbType.VarChar, 30).Value =
                    string.IsNullOrWhiteSpace(filter?.Status) || filter.Status == "All" ? (object)DBNull.Value : filter.Status.Trim();

                SqlParameter pFrom = new SqlParameter("@FromDate", SqlDbType.DateTime2) { Scale = 3 };
                pFrom.Value = (filter != null && filter.FromDate.HasValue) ? (object)filter.FromDate.Value : DBNull.Value;
                cmd.Parameters.Add(pFrom);

                SqlParameter pTo = new SqlParameter("@ToDate", SqlDbType.DateTime2) { Scale = 3 };
                pTo.Value = (filter != null && filter.ToDate.HasValue) ? (object)filter.ToDate.Value : DBNull.Value;
                cmd.Parameters.Add(pTo);

                conn.Open();
                da.Fill(dt);
            }

            return dt;
        }

        public List<ApprovalItem> GetPendingApprovals(int? branchId = null)
        {
            var items = new List<ApprovalItem>();

            using (SqlConnection conn = DbHelper.GetConnection())
            using (SqlCommand cmd = new SqlCommand("dbo.usp_GetPendingApprovals", conn))
            {
                cmd.CommandType = CommandType.StoredProcedure;
                cmd.Parameters.Add("@BranchId", SqlDbType.Int).Value =
                    branchId.HasValue ? (object)branchId.Value : DBNull.Value;

                conn.Open();
                using (SqlDataReader reader = cmd.ExecuteReader())
                {
                    while (reader.Read())
                    {
                        items.Add(new ApprovalItem
                        {
                            TransactionId = Convert.ToInt64(reader["TransactionId"]),
                            ReferenceNo = reader["ReferenceNo"].ToString(),
                            BranchId = reader["BranchId"] != DBNull.Value ? Convert.ToInt32(reader["BranchId"]) : (int?)null,
                            BranchCode = reader["BranchCode"] != DBNull.Value ? reader["BranchCode"].ToString() : null,
                            SourceAccountId = Convert.ToInt32(reader["SourceAccountId"]),
                            SourceAccountNumber = reader["SourceAccountNumber"].ToString(),
                            TargetAccountId = reader["TargetAccountId"] != DBNull.Value ? Convert.ToInt32(reader["TargetAccountId"]) : (int?)null,
                            TargetAccountNumber = reader["TargetAccountNumber"] != DBNull.Value ? reader["TargetAccountNumber"].ToString() : null,
                            TxnType = reader["TxnType"].ToString(),
                            Amount = Convert.ToDecimal(reader["Amount"]),
                            Currency = reader["Currency"].ToString(),
                            TransactionStatus = reader["TransactionStatus"].ToString(),
                            ApprovalStatus = reader["ApprovalStatus"].ToString(),
                            RiskStatus = reader["RiskStatus"].ToString(),
                            InitiatedByUserId = reader["InitiatedByUserId"] != DBNull.Value ? Convert.ToInt32(reader["InitiatedByUserId"]) : (int?)null,
                            InitiatedByUsername = reader["InitiatedByUsername"] != DBNull.Value ? reader["InitiatedByUsername"].ToString() : null,
                            Remarks = reader["Remarks"] != DBNull.Value ? reader["Remarks"].ToString() : null,
                            CreatedAtUtc = Convert.ToDateTime(reader["CreatedAtUtc"]),
                            RiskReason = reader["RiskReason"] != DBNull.Value ? reader["RiskReason"].ToString() : null
                        });
                    }
                }
            }

            return items;
        }

        public ReconciliationRow GetReconciliationReport(int? branchId = null)
        {
            var row = new ReconciliationRow();

            using (SqlConnection conn = DbHelper.GetConnection())
            using (SqlCommand cmd = new SqlCommand("dbo.usp_GetReconciliationReport", conn))
            {
                cmd.CommandType = CommandType.StoredProcedure;
                cmd.Parameters.Add("@BranchId", SqlDbType.Int).Value =
                    branchId.HasValue ? (object)branchId.Value : DBNull.Value;

                conn.Open();
                using (SqlDataReader reader = cmd.ExecuteReader())
                {
                    if (reader.Read())
                    {
                        row.TotalDebits = Convert.ToDecimal(reader["TotalDebits"]);
                        row.TotalCredits = Convert.ToDecimal(reader["TotalCredits"]);
                        row.NetImbalance = Convert.ToDecimal(reader["NetImbalance"]);
                        row.PostedTransactionCount = Convert.ToInt32(reader["PostedTransactionCount"]);
                        row.PendingApprovalCount = Convert.ToInt32(reader["PendingApprovalCount"]);
                        row.ActiveAccountCount = Convert.ToInt32(reader["ActiveAccountCount"]);
                    }
                }
            }

            return row;
        }

        public LedgerTransactionResult FreezeOrUnfreezeAccount(int accountId, string newStatus, int actorUserId, string reason)
        {
            var result = new LedgerTransactionResult();

            using (SqlConnection conn = DbHelper.GetConnection())
            using (SqlCommand cmd = new SqlCommand("dbo.usp_FreezeOrUnfreezeAccount", conn))
            {
                cmd.CommandType = CommandType.StoredProcedure;

                cmd.Parameters.Add("@AccountId", SqlDbType.Int).Value = accountId;
                cmd.Parameters.Add("@NewStatus", SqlDbType.VarChar, 20).Value = newStatus.Trim();
                cmd.Parameters.Add("@ActorUserId", SqlDbType.Int).Value = actorUserId;
                cmd.Parameters.Add("@Reason", SqlDbType.NVarChar, 255).Value =
                    string.IsNullOrWhiteSpace(reason) ? (object)DBNull.Value : reason.Trim();

                SqlParameter pCode = new SqlParameter("@StatusCode", SqlDbType.Int)
                {
                    Direction = ParameterDirection.Output
                };
                cmd.Parameters.Add(pCode);

                SqlParameter pMsg = new SqlParameter("@StatusMessage", SqlDbType.VarChar, 255)
                {
                    Direction = ParameterDirection.Output
                };
                cmd.Parameters.Add(pMsg);

                conn.Open();
                cmd.ExecuteNonQuery();

                result.StatusCode = pCode.Value != DBNull.Value ? Convert.ToInt32(pCode.Value) : 1;
                result.StatusMessage = pMsg.Value != DBNull.Value ? pMsg.Value.ToString() : "No status returned.";
            }

            return result;
        }

        public List<BranchAccountInfo> GetAccountsByBranch(int? branchId = null)
        {
            var accounts = new List<BranchAccountInfo>();

            using (SqlConnection conn = DbHelper.GetConnection())
            using (SqlCommand cmd = new SqlCommand("dbo.usp_GetAccountsByBranch", conn))
            {
                cmd.CommandType = CommandType.StoredProcedure;
                cmd.Parameters.Add("@BranchId", SqlDbType.Int).Value =
                    branchId.HasValue ? (object)branchId.Value : DBNull.Value;

                conn.Open();
                using (SqlDataReader reader = cmd.ExecuteReader())
                {
                    while (reader.Read())
                    {
                        accounts.Add(new BranchAccountInfo
                        {
                            AccountId = Convert.ToInt32(reader["AccountId"]),
                            AccountNumber = reader["AccountNumber"].ToString(),
                            CustomerId = Convert.ToInt32(reader["CustomerId"]),
                            CustomerName = reader["CustomerName"].ToString(),
                            PANNumber = reader["PANNumber"] != DBNull.Value ? reader["PANNumber"].ToString() : null,
                            AccountType = reader["AccountType"].ToString(),
                            Balance = Convert.ToDecimal(reader["Balance"]),
                            AvailableBalance = Convert.ToDecimal(reader["AvailableBalance"]),
                            DailyWithdrawalLimit = Convert.ToDecimal(reader["DailyWithdrawalLimit"]),
                            AccountStatus = reader["AccountStatus"].ToString(),
                            BranchId = reader["BranchId"] != DBNull.Value ? Convert.ToInt32(reader["BranchId"]) : (int?)null,
                            BranchCode = reader["BranchCode"] != DBNull.Value ? reader["BranchCode"].ToString() : null,
                            BranchName = reader["BranchName"] != DBNull.Value ? reader["BranchName"].ToString() : null
                        });
                    }
                }
            }

            return accounts;
        }

        public DataTable GetAccountsByBranchTable(int? branchId = null)
        {
            DataTable dt = new DataTable();

            using (SqlConnection conn = DbHelper.GetConnection())
            using (SqlCommand cmd = new SqlCommand("dbo.usp_GetAccountsByBranch", conn))
            using (SqlDataAdapter da = new SqlDataAdapter(cmd))
            {
                cmd.CommandType = CommandType.StoredProcedure;
                cmd.Parameters.Add("@BranchId", SqlDbType.Int).Value =
                    branchId.HasValue ? (object)branchId.Value : DBNull.Value;

                conn.Open();
                da.Fill(dt);
            }

            return dt;
        }

        public List<BranchAccountInfo> GetCustomerOwnAccounts(int userId)
        {
            var accounts = new List<BranchAccountInfo>();

            using (SqlConnection conn = DbHelper.GetConnection())
            using (SqlCommand cmd = new SqlCommand("dbo.usp_GetCustomerOwnAccounts", conn))
            {
                cmd.CommandType = CommandType.StoredProcedure;
                cmd.Parameters.Add("@UserId", SqlDbType.Int).Value = userId;

                conn.Open();
                using (SqlDataReader reader = cmd.ExecuteReader())
                {
                    while (reader.Read())
                    {
                        accounts.Add(new BranchAccountInfo
                        {
                            AccountId = Convert.ToInt32(reader["AccountId"]),
                            AccountNumber = reader["AccountNumber"].ToString(),
                            CustomerId = Convert.ToInt32(reader["CustomerId"]),
                            CustomerName = reader["CustomerName"].ToString(),
                            PANNumber = reader["PANNumber"] != DBNull.Value ? reader["PANNumber"].ToString() : null,
                            AccountType = reader["AccountType"].ToString(),
                            Balance = Convert.ToDecimal(reader["Balance"]),
                            AvailableBalance = Convert.ToDecimal(reader["AvailableBalance"]),
                            DailyWithdrawalLimit = Convert.ToDecimal(reader["DailyWithdrawalLimit"]),
                            AccountStatus = reader["AccountStatus"].ToString(),
                            BranchId = reader["BranchId"] != DBNull.Value ? Convert.ToInt32(reader["BranchId"]) : (int?)null,
                            BranchCode = reader["BranchCode"] != DBNull.Value ? reader["BranchCode"].ToString() : null,
                            BranchName = reader["BranchName"] != DBNull.Value ? reader["BranchName"].ToString() : null
                        });
                    }
                }
            }

            return accounts;
        }

        public DataTable GetCustomerOwnTransactions(int userId, string txnType = null, string status = null)
        {
            DataTable dt = new DataTable();

            using (SqlConnection conn = DbHelper.GetConnection())
            using (SqlCommand cmd = new SqlCommand("dbo.usp_GetCustomerOwnTransactions", conn))
            using (SqlDataAdapter da = new SqlDataAdapter(cmd))
            {
                cmd.CommandType = CommandType.StoredProcedure;
                cmd.Parameters.Add("@UserId", SqlDbType.Int).Value = userId;

                cmd.Parameters.Add("@TxnType", SqlDbType.VarChar, 20).Value =
                    string.IsNullOrWhiteSpace(txnType) || txnType == "All" ? (object)DBNull.Value : txnType.Trim();

                cmd.Parameters.Add("@Status", SqlDbType.VarChar, 30).Value =
                    string.IsNullOrWhiteSpace(status) || status == "All" ? (object)DBNull.Value : status.Trim();

                conn.Open();
                da.Fill(dt);
            }

            return dt;
        }

        public List<BranchAccountInfo> GetCustomerAccounts(int userId)
        {
            var accounts = new List<BranchAccountInfo>();

            using (SqlConnection conn = DbHelper.GetConnection())
            using (SqlCommand cmd = new SqlCommand("dbo.usp_GetCustomerAccounts", conn))
            {
                cmd.CommandType = CommandType.StoredProcedure;
                cmd.Parameters.Add("@UserId", SqlDbType.Int).Value = userId;

                conn.Open();
                using (SqlDataReader reader = cmd.ExecuteReader())
                {
                    while (reader.Read())
                    {
                        accounts.Add(new BranchAccountInfo
                        {
                            AccountId = Convert.ToInt32(reader["AccountId"]),
                            AccountNumber = reader["AccountNumber"].ToString(),
                            CustomerId = Convert.ToInt32(reader["CustomerId"]),
                            CustomerName = reader["CustomerName"].ToString(),
                            PANNumber = reader["PANNumber"] != DBNull.Value ? reader["PANNumber"].ToString() : null,
                            AccountType = reader["AccountType"].ToString(),
                            Balance = Convert.ToDecimal(reader["Balance"]),
                            AvailableBalance = Convert.ToDecimal(reader["AvailableBalance"]),
                            DailyWithdrawalLimit = Convert.ToDecimal(reader["DailyWithdrawalLimit"]),
                            AccountStatus = reader["AccountStatus"].ToString(),
                            BranchId = reader["BranchId"] != DBNull.Value ? Convert.ToInt32(reader["BranchId"]) : (int?)null,
                            BranchCode = reader["BranchCode"] != DBNull.Value ? reader["BranchCode"].ToString() : null,
                            BranchName = reader["BranchName"] != DBNull.Value ? reader["BranchName"].ToString() : null
                        });
                    }
                }
            }

            return accounts;
        }

        public DataTable GetCustomerTransactions(int userId)
        {
            DataTable dt = new DataTable();

            using (SqlConnection conn = DbHelper.GetConnection())
            using (SqlCommand cmd = new SqlCommand("dbo.usp_GetCustomerTransactions", conn))
            using (SqlDataAdapter da = new SqlDataAdapter(cmd))
            {
                cmd.CommandType = CommandType.StoredProcedure;
                cmd.Parameters.Add("@UserId", SqlDbType.Int).Value = userId;

                conn.Open();
                da.Fill(dt);
            }

            return dt;
        }

        public LedgerTransactionResult CreateCustomerAccount(
            string fullName,
            string panNumber,
            string mobileNo,
            string accountType,
            decimal initialDeposit,
            string branchCode,
            int actorUserId)
        {
            var result = new LedgerTransactionResult();

            using (SqlConnection conn = DbHelper.GetConnection())
            using (SqlCommand cmd = new SqlCommand("dbo.usp_CreateCustomerAccount", conn))
            {
                cmd.CommandType = CommandType.StoredProcedure;

                cmd.Parameters.Add("@FullName", SqlDbType.NVarChar, 100).Value = fullName.Trim();
                cmd.Parameters.Add("@PANNumber", SqlDbType.VarChar, 10).Value = panNumber.Trim().ToUpperInvariant();
                cmd.Parameters.Add("@MobileNo", SqlDbType.VarChar, 15).Value = mobileNo.Trim();
                cmd.Parameters.Add("@AccountType", SqlDbType.VarChar, 20).Value = accountType.Trim();

                SqlParameter pDeposit = new SqlParameter("@InitialDeposit", SqlDbType.Decimal)
                {
                    Precision = 19,
                    Scale = 4,
                    Value = initialDeposit
                };
                cmd.Parameters.Add(pDeposit);

                cmd.Parameters.Add("@BranchCode", SqlDbType.VarChar, 20).Value =
                    string.IsNullOrWhiteSpace(branchCode) ? "DEL-01" : branchCode.Trim();
                cmd.Parameters.Add("@ActorUserId", SqlDbType.Int).Value = actorUserId;

                SqlParameter pAccNo = new SqlParameter("@NewAccountNumber", SqlDbType.VarChar, 20)
                {
                    Direction = ParameterDirection.Output
                };
                cmd.Parameters.Add(pAccNo);

                SqlParameter pCode = new SqlParameter("@StatusCode", SqlDbType.Int)
                {
                    Direction = ParameterDirection.Output
                };
                cmd.Parameters.Add(pCode);

                SqlParameter pMsg = new SqlParameter("@StatusMessage", SqlDbType.VarChar, 255)
                {
                    Direction = ParameterDirection.Output
                };
                cmd.Parameters.Add(pMsg);

                conn.Open();
                cmd.ExecuteNonQuery();

                string newAccNo = pAccNo.Value != DBNull.Value ? pAccNo.Value.ToString() : string.Empty;
                result.ReferenceNo = newAccNo;
                result.NewAccountNumber = newAccNo;
                result.StatusCode = pCode.Value != DBNull.Value ? Convert.ToInt32(pCode.Value) : 1;
                result.StatusMessage = pMsg.Value != DBNull.Value ? pMsg.Value.ToString() : "No status returned.";
            }

            return result;
        }

        public LedgerTransactionResult SubmitAccountOpeningRequest(AccountOpeningRequestInput req)
        {
            var result = new LedgerTransactionResult();

            using (SqlConnection conn = DbHelper.GetConnection())
            using (SqlCommand cmd = new SqlCommand("dbo.usp_SubmitAccountOpeningRequest", conn))
            {
                cmd.CommandType = CommandType.StoredProcedure;

                cmd.Parameters.Add("@UserId", SqlDbType.Int).Value = req.UserId;
                cmd.Parameters.Add("@FullName", SqlDbType.NVarChar, 100).Value = req.FullName ?? string.Empty;
                cmd.Parameters.Add("@DateOfBirth", SqlDbType.Date).Value = req.DateOfBirth.Date;
                cmd.Parameters.Add("@Gender", SqlDbType.VarChar, 20).Value = req.Gender ?? "Other";
                cmd.Parameters.Add("@Bio", SqlDbType.NVarChar, 255).Value = req.Bio ?? string.Empty;
                cmd.Parameters.Add("@AadhaarNumber", SqlDbType.VarChar, 12).Value = req.AadhaarNumber ?? string.Empty;
                cmd.Parameters.Add("@PANNumber", SqlDbType.VarChar, 10).Value = (req.PANNumber ?? string.Empty).ToUpperInvariant();
                cmd.Parameters.Add("@MobileNo", SqlDbType.VarChar, 15).Value = req.MobileNo ?? string.Empty;
                cmd.Parameters.Add("@Email", SqlDbType.NVarChar, 150).Value =
                    string.IsNullOrWhiteSpace(req.Email) ? (object)DBNull.Value : req.Email.Trim();
                cmd.Parameters.Add("@ResidentialAddress", SqlDbType.NVarChar, 300).Value = req.ResidentialAddress ?? string.Empty;
                cmd.Parameters.Add("@AccountType", SqlDbType.VarChar, 20).Value = req.AccountType ?? "Savings";
                cmd.Parameters.Add("@BranchCode", SqlDbType.VarChar, 20).Value = string.IsNullOrWhiteSpace(req.BranchCode) ? "DEL-01" : req.BranchCode;

                SqlParameter pDep = new SqlParameter("@InitialDeposit", SqlDbType.Decimal)
                {
                    Precision = 19,
                    Scale = 4,
                    Value = req.InitialDeposit
                };
                cmd.Parameters.Add(pDep);

                SqlParameter pReqId = new SqlParameter("@NewRequestId", SqlDbType.Int) { Direction = ParameterDirection.Output };
                SqlParameter pCode = new SqlParameter("@StatusCode", SqlDbType.Int) { Direction = ParameterDirection.Output };
                SqlParameter pMsg = new SqlParameter("@StatusMessage", SqlDbType.VarChar, 255) { Direction = ParameterDirection.Output };
                cmd.Parameters.Add(pReqId);
                cmd.Parameters.Add(pCode);
                cmd.Parameters.Add(pMsg);

                conn.Open();
                cmd.ExecuteNonQuery();

                result.TransactionId = pReqId.Value != DBNull.Value ? Convert.ToInt64(pReqId.Value) : 0;
                result.StatusCode = pCode.Value != DBNull.Value ? Convert.ToInt32(pCode.Value) : 1;
                result.StatusMessage = pMsg.Value != DBNull.Value ? pMsg.Value.ToString() : "No status returned.";
            }

            return result;
        }

        public DataTable GetMyAccountOpeningRequests(int userId)
        {
            DataTable dt = new DataTable();
            using (SqlConnection conn = DbHelper.GetConnection())
            using (SqlCommand cmd = new SqlCommand("dbo.usp_GetMyAccountOpeningRequests", conn))
            using (SqlDataAdapter da = new SqlDataAdapter(cmd))
            {
                cmd.CommandType = CommandType.StoredProcedure;
                cmd.Parameters.Add("@UserId", SqlDbType.Int).Value = userId;
                conn.Open();
                da.Fill(dt);
            }
            return dt;
        }

        public DataTable GetPendingAccountOpeningRequests(int approverUserId)
        {
            DataTable dt = new DataTable();
            using (SqlConnection conn = DbHelper.GetConnection())
            using (SqlCommand cmd = new SqlCommand("dbo.usp_GetPendingAccountOpeningRequests", conn))
            using (SqlDataAdapter da = new SqlDataAdapter(cmd))
            {
                cmd.CommandType = CommandType.StoredProcedure;
                cmd.Parameters.Add("@ApproverUserId", SqlDbType.Int).Value = approverUserId;
                conn.Open();
                da.Fill(dt);
            }
            return dt;
        }

        public LedgerTransactionResult ApproveOrRejectAccountOpeningRequest(int requestId, int actorUserId, string decision, string reason)
        {
            var result = new LedgerTransactionResult();

            using (SqlConnection conn = DbHelper.GetConnection())
            using (SqlCommand cmd = new SqlCommand("dbo.usp_ApproveOrRejectAccountOpeningRequest", conn))
            {
                cmd.CommandType = CommandType.StoredProcedure;
                cmd.Parameters.Add("@RequestId", SqlDbType.Int).Value = requestId;
                cmd.Parameters.Add("@ActorUserId", SqlDbType.Int).Value = actorUserId;
                cmd.Parameters.Add("@Decision", SqlDbType.VarChar, 20).Value = decision ?? string.Empty;
                cmd.Parameters.Add("@Reason", SqlDbType.NVarChar, 255).Value =
                    string.IsNullOrWhiteSpace(reason) ? (object)DBNull.Value : reason.Trim();

                SqlParameter pAccNo = new SqlParameter("@NewAccountNumber", SqlDbType.VarChar, 20) { Direction = ParameterDirection.Output };
                SqlParameter pCode = new SqlParameter("@StatusCode", SqlDbType.Int) { Direction = ParameterDirection.Output };
                SqlParameter pMsg = new SqlParameter("@StatusMessage", SqlDbType.VarChar, 255) { Direction = ParameterDirection.Output };
                cmd.Parameters.Add(pAccNo);
                cmd.Parameters.Add(pCode);
                cmd.Parameters.Add(pMsg);

                conn.Open();
                cmd.ExecuteNonQuery();

                result.NewAccountNumber = pAccNo.Value != DBNull.Value ? pAccNo.Value.ToString() : string.Empty;
                result.ReferenceNo = result.NewAccountNumber;
                result.StatusCode = pCode.Value != DBNull.Value ? Convert.ToInt32(pCode.Value) : 1;
                result.StatusMessage = pMsg.Value != DBNull.Value ? pMsg.Value.ToString() : "No status returned.";
            }

            return result;
        }
    }
}
