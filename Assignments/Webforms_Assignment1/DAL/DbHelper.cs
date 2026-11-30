using System;
using System.Configuration;
using System.Data;
using System.Data.SqlClient;

namespace Webforms_Assignment1.DAL
{
    public static class DbHelper
    {
        private static readonly string ConnectionString = 
            ConfigurationManager.ConnectionStrings["VaultPulseConnStr"]?.ConnectionString 
            ?? "Server=.;Database=VaultPulseDB;User ID=sa;Password=mcc#1234;TrustServerCertificate=True;";

        public static SqlConnection GetConnection()
        {
            return new SqlConnection(ConnectionString);
        }
    }
}
