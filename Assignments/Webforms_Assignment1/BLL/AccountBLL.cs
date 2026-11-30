using System;
using System.Collections.Generic;
using Webforms_Assignment1.DAL;
using Webforms_Assignment1.Models;

namespace Webforms_Assignment1.BLL
{
    public class AccountBLL
    {
        private readonly AccountDAL _accountDAL;

        public AccountBLL()
        {
            _accountDAL = new AccountDAL();
        }

        public List<Account> GetAccountsForTeller()
        {
            return _accountDAL.GetAccountsForTeller();
        }

        public Account GetAccountById(int accountId)
        {
            if (accountId <= 0)
                throw new ArgumentException("Invalid Account ID specified.");

            return _accountDAL.GetAccountById(accountId);
        }
    }
}
