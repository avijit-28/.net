using System;
using System.Collections.Generic;
using System.Data;
using System.Data.SqlClient;
using Webforms_Assignment1.Models;

namespace Webforms_Assignment1.DAL
{
    public class AccountDAL
    {
        public List<Account> GetAccountsForTeller()
        {
            var accounts = new List<Account>();

            using (SqlConnection conn = DbHelper.GetConnection())
            using (SqlCommand cmd = new SqlCommand("dbo.usp_GetAccountsForTeller", conn))
            {
                cmd.CommandType = CommandType.StoredProcedure;
                conn.Open();

                using (SqlDataReader reader = cmd.ExecuteReader())
                {
                    while (reader.Read())
                    {
                        accounts.Add(new Account
                        {
                            AccountId = Convert.ToInt32(reader["AccountId"]),
                            AccountNumber = reader["AccountNumber"].ToString(),
                            AccountType = reader["AccountType"].ToString(),
                            Balance = Convert.ToDecimal(reader["Balance"]),
                            DailyWithdrawalLimit = Convert.ToDecimal(reader["DailyWithdrawalLimit"]),
                            RemainingDailyLimit = Convert.ToDecimal(reader["RemainingDailyLimit"]),
                            AccountStatus = reader["AccountStatus"].ToString(),
                            CustomerName = reader["CustomerName"].ToString(),
                            PANNumber = reader["PANNumber"].ToString()
                        });
                    }
                }
            }

            return accounts;
        }

        public Account GetAccountById(int accountId)
        {
            using (SqlConnection conn = DbHelper.GetConnection())
            using (SqlCommand cmd = new SqlCommand("dbo.usp_GetAccountsForTeller", conn))
            {
                cmd.CommandType = CommandType.StoredProcedure;
                conn.Open();

                using (SqlDataReader reader = cmd.ExecuteReader())
                {
                    while (reader.Read())
                    {
                        if (Convert.ToInt32(reader["AccountId"]) == accountId)
                        {
                            return new Account
                            {
                                AccountId = Convert.ToInt32(reader["AccountId"]),
                                AccountNumber = reader["AccountNumber"].ToString(),
                                AccountType = reader["AccountType"].ToString(),
                                Balance = Convert.ToDecimal(reader["Balance"]),
                                DailyWithdrawalLimit = Convert.ToDecimal(reader["DailyWithdrawalLimit"]),
                                RemainingDailyLimit = Convert.ToDecimal(reader["RemainingDailyLimit"]),
                                AccountStatus = reader["AccountStatus"].ToString(),
                                CustomerName = reader["CustomerName"].ToString(),
                                PANNumber = reader["PANNumber"].ToString()
                            };
                        }
                    }
                }
            }

            return null;
        }
    }
}
