using System;
using System.Data;
using System.Data.SqlClient;
using Webforms_Assignment1.Models;

namespace Webforms_Assignment1.DAL
{
    public class TransactionDAL
    {
        public TransactionResult ProcessTransaction(int sourceAccountId, int? targetAccountId, string txnType, decimal amount, string remarks)
        {
            var result = new TransactionResult();

            using (SqlConnection conn = DbHelper.GetConnection())
            using (SqlCommand cmd = new SqlCommand("dbo.usp_ProcessTransaction", conn))
            {
                cmd.CommandType = CommandType.StoredProcedure;

                // Strongly typed parameters
                cmd.Parameters.Add("@SourceAccountId", SqlDbType.Int).Value = sourceAccountId;

                // Handle nullable TargetAccountId using DBNull.Value (strictly required by rubric)
                SqlParameter pTarget = new SqlParameter("@TargetAccountId", SqlDbType.Int);
                pTarget.Value = (object)targetAccountId ?? DBNull.Value;
                cmd.Parameters.Add(pTarget);

                cmd.Parameters.Add("@TxnType", SqlDbType.VarChar, 20).Value = txnType;
                cmd.Parameters.Add("@Amount", SqlDbType.Decimal).Value = amount;
                cmd.Parameters["@Amount"].Precision = 18;
                cmd.Parameters["@Amount"].Scale = 2;

                SqlParameter pRemarks = new SqlParameter("@Remarks", SqlDbType.NVarChar, 255);
                pRemarks.Value = string.IsNullOrWhiteSpace(remarks) ? (object)DBNull.Value : remarks.Trim();
                cmd.Parameters.Add(pRemarks);

                // Output Parameters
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

                result.StatusCode = pCode.Value != DBNull.Value ? Convert.ToInt32(pCode.Value) : 1;
                result.StatusMessage = pMsg.Value != DBNull.Value ? pMsg.Value.ToString() : "No status returned.";
                result.ReferenceNo = pRef.Value != DBNull.Value ? pRef.Value.ToString() : string.Empty;
            }

            return result;
        }

        public DataTable GetTransactionsDataTable(TransactionFilter filter)
        {
            DataTable dt = new DataTable();

            using (SqlConnection conn = DbHelper.GetConnection())
            using (SqlCommand cmd = new SqlCommand("dbo.usp_GetTransactions", conn))
            using (SqlDataAdapter da = new SqlDataAdapter(cmd))
            {
                cmd.CommandType = CommandType.StoredProcedure;

                cmd.Parameters.Add("@AccountNumber", SqlDbType.VarChar, 20).Value = 
                    string.IsNullOrWhiteSpace(filter?.AccountNumber) ? (object)DBNull.Value : filter.AccountNumber.Trim();

                cmd.Parameters.Add("@TxnType", SqlDbType.VarChar, 20).Value = 
                    string.IsNullOrWhiteSpace(filter?.TxnType) || filter.TxnType == "All" ? (object)DBNull.Value : filter.TxnType;

                cmd.Parameters.Add("@ApprovalStatus", SqlDbType.VarChar, 20).Value = 
                    string.IsNullOrWhiteSpace(filter?.ApprovalStatus) || filter.ApprovalStatus == "All" ? (object)DBNull.Value : filter.ApprovalStatus;

                cmd.Parameters.Add("@StartDate", SqlDbType.DateTime).Value = 
                    filter?.StartDate.HasValue == true ? (object)filter.StartDate.Value : DBNull.Value;

                cmd.Parameters.Add("@EndDate", SqlDbType.DateTime).Value = 
                    filter?.EndDate.HasValue == true ? (object)filter.EndDate.Value : DBNull.Value;

                cmd.Parameters.Add("@ReferenceNo", SqlDbType.VarChar, 50).Value = 
                    string.IsNullOrWhiteSpace(filter?.ReferenceNo) ? (object)DBNull.Value : filter.ReferenceNo.Trim();

                cmd.Parameters.Add("@SortExpression", SqlDbType.VarChar, 50).Value = 
                    string.IsNullOrWhiteSpace(filter?.SortExpression) ? "TxnDate DESC" : filter.SortExpression;

                conn.Open();
                da.Fill(dt);
            }

            return dt;
        }

        public TransactionResult UpdateTransactionReview(int txnId, string newStatus, string newRemarks)
        {
            var result = new TransactionResult();

            using (SqlConnection conn = DbHelper.GetConnection())
            using (SqlCommand cmd = new SqlCommand("dbo.usp_UpdateTransactionReview", conn))
            {
                cmd.CommandType = CommandType.StoredProcedure;

                cmd.Parameters.Add("@TxnId", SqlDbType.Int).Value = txnId;
                cmd.Parameters.Add("@NewApprovalStatus", SqlDbType.VarChar, 20).Value = newStatus;
                cmd.Parameters.Add("@NewRemarks", SqlDbType.NVarChar, 255).Value = 
                    string.IsNullOrWhiteSpace(newRemarks) ? (object)DBNull.Value : newRemarks.Trim();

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

        public TransactionResult DeleteOrVoidTransaction(int txnId)
        {
            var result = new TransactionResult();

            using (SqlConnection conn = DbHelper.GetConnection())
            using (SqlCommand cmd = new SqlCommand("dbo.usp_DeleteOrVoidTransaction", conn))
            {
                cmd.CommandType = CommandType.StoredProcedure;

                cmd.Parameters.Add("@TxnId", SqlDbType.Int).Value = txnId;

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

        public BranchSummary GetBranchSummary()
        {
            var summary = new BranchSummary();

            using (SqlConnection conn = DbHelper.GetConnection())
            using (SqlCommand cmd = new SqlCommand("dbo.usp_GetBranchSummary", conn))
            {
                cmd.CommandType = CommandType.StoredProcedure;
                conn.Open();

                using (SqlDataReader reader = cmd.ExecuteReader())
                {
                    if (reader.Read())
                    {
                        summary.TotalDeposits = reader["TotalDeposits"] != DBNull.Value ? Convert.ToDecimal(reader["TotalDeposits"]) : 0.00m;
                        summary.TotalWithdrawals = reader["TotalWithdrawals"] != DBNull.Value ? Convert.ToDecimal(reader["TotalWithdrawals"]) : 0.00m;
                        summary.FlaggedCount = reader["FlaggedCount"] != DBNull.Value ? Convert.ToInt32(reader["FlaggedCount"]) : 0;
                        summary.ActiveAccountsCount = reader["ActiveAccountsCount"] != DBNull.Value ? Convert.ToInt32(reader["ActiveAccountsCount"]) : 0;
                    }
                }
            }

            return summary;
        }
    }
}
