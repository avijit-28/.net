using System;
using System.Collections.Generic;
using System.Web;
using System.Web.SessionState;
using Webforms_Assignment1.Models;

namespace Webforms_Assignment1.BLL
{
    public static class AuthSession
    {
        private const string KeyUserId = "VP_Auth_UserId";
        private const string KeyUsername = "VP_Auth_Username";
        private const string KeyFullName = "VP_Auth_FullName";
        private const string KeyRole = "VP_Auth_Role";
        private const string KeyBranchId = "VP_Auth_BranchId";
        private const string KeyBranchCode = "VP_Auth_BranchCode";
        private const string KeyPermissions = "VP_Auth_Permissions";
        private const string KeyPendingMfaUserId = "VP_Auth_PendingMfaUserId";
        private const string KeyPendingMfaUsername = "VP_Auth_PendingMfaUsername";
        private const string KeyAuthToken = "VP_Auth_Token";
        private const string AuthCookieName = "VP_AuthToken";
        private const string ContextTokenIssuedKey = "VP_AuthToken_Issued";

        private static HttpSessionState Session
        {
            get { return HttpContext.Current != null ? HttpContext.Current.Session : null; }
        }

        public static int? CurrentUserId
        {
            get
            {
                var session = Session;
                if (session == null || session[KeyUserId] == null)
                {
                    return null;
                }
                return Convert.ToInt32(session[KeyUserId]);
            }
        }

        public static string CurrentUsername
        {
            get
            {
                var session = Session;
                return session != null ? session[KeyUsername] as string : null;
            }
        }

        public static string CurrentFullName
        {
            get
            {
                var session = Session;
                return session != null ? session[KeyFullName] as string : null;
            }
        }

        public static string CurrentRole
        {
            get
            {
                var session = Session;
                return session != null ? session[KeyRole] as string : null;
            }
        }

        public static int? CurrentBranchId
        {
            get
            {
                var session = Session;
                if (session == null || session[KeyBranchId] == null)
                {
                    return null;
                }
                return Convert.ToInt32(session[KeyBranchId]);
            }
        }

        public static string CurrentBranchCode
        {
            get
            {
                var session = Session;
                return session != null ? session[KeyBranchCode] as string : null;
            }
        }

        public static HashSet<string> CurrentPermissions
        {
            get
            {
                var session = Session;
                if (session == null)
                {
                    return new HashSet<string>(StringComparer.OrdinalIgnoreCase);
                }

                var perms = session[KeyPermissions] as HashSet<string>;
                return perms ?? new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            }
        }

        public static int? PendingMfaUserId
        {
            get
            {
                var session = Session;
                if (session == null || session[KeyPendingMfaUserId] == null)
                {
                    return null;
                }
                return Convert.ToInt32(session[KeyPendingMfaUserId]);
            }
            set
            {
                var session = Session;
                if (session != null)
                {
                    if (value.HasValue)
                    {
                        session[KeyPendingMfaUserId] = value.Value;
                    }
                    else
                    {
                        session.Remove(KeyPendingMfaUserId);
                    }
                }
            }
        }

        public static string PendingMfaUsername
        {
            get
            {
                var session = Session;
                return session != null ? session[KeyPendingMfaUsername] as string : null;
            }
            set
            {
                var session = Session;
                if (session != null)
                {
                    if (!string.IsNullOrEmpty(value))
                    {
                        session[KeyPendingMfaUsername] = value;
                    }
                    else
                    {
                        session.Remove(KeyPendingMfaUsername);
                    }
                }
            }
        }

        public static bool IsAuthenticated
        {
            get
            {
                if (!CurrentUserId.HasValue || CurrentUserId.Value <= 0)
                {
                    return false;
                }

                var ctx = HttpContext.Current;
                var session = Session;
                if (ctx == null || session == null)
                {
                    return true;
                }

                string expectedToken = session[KeyAuthToken] as string;
                if (string.IsNullOrEmpty(expectedToken))
                {
                    return false;
                }

                // On the same request where the token was just issued, Request.Cookies does not yet have it.
                if (ctx.Items[ContextTokenIssuedKey] != null)
                {
                    return true;
                }

                HttpCookie cookie = ctx.Request != null ? ctx.Request.Cookies[AuthCookieName] : null;
                return cookie != null && string.Equals(cookie.Value, expectedToken, StringComparison.Ordinal);
            }
        }

        public static bool IsCustomer
        {
            get { return IsAuthenticated && string.Equals(CurrentRole, "Customer", StringComparison.OrdinalIgnoreCase); }
        }

        public static bool IsStaff
        {
            get { return IsAuthenticated && !IsCustomer; }
        }

        public static bool HasPermission(string permissionCode)
        {
            if (!IsAuthenticated || string.IsNullOrWhiteSpace(permissionCode))
            {
                return false;
            }

            return CurrentPermissions.Contains(permissionCode.Trim());
        }

        public static void SetPendingMfa(UserRecord user)
        {
            if (user == null)
            {
                throw new ArgumentNullException(nameof(user));
            }

            var session = Session;
            if (session == null)
            {
                return;
            }

            session.Clear();
            RotateSessionId();
            session[KeyPendingMfaUserId] = user.UserId;
            session[KeyPendingMfaUsername] = user.Username;
        }

        public static void EstablishAuthenticatedSession(UserRecord user, IEnumerable<string> permissions)
        {
            if (user == null)
            {
                throw new ArgumentNullException(nameof(user));
            }

            var session = Session;
            if (session == null)
            {
                return;
            }

            session.Clear();
            RotateSessionId();

            session[KeyUserId] = user.UserId;
            session[KeyUsername] = user.Username;
            session[KeyFullName] = user.FullName;
            session[KeyRole] = user.RoleName;
            if (user.BranchId.HasValue)
            {
                session[KeyBranchId] = user.BranchId.Value;
            }
            session[KeyBranchCode] = user.BranchCode;

            var permSet = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            if (permissions != null)
            {
                foreach (string p in permissions)
                {
                    if (!string.IsNullOrWhiteSpace(p))
                    {
                        permSet.Add(p.Trim());
                    }
                }
            }
            session[KeyPermissions] = permSet;
        }

        public static void ClearSession()
        {
            var ctx = HttpContext.Current;
            if (ctx != null && ctx.Session != null)
            {
                ctx.Session.Clear();
                ctx.Session.Abandon();
            }

            if (ctx != null && ctx.Response != null && ctx.Request != null)
            {
                if (ctx.Request.Cookies["ASP.NET_SessionId"] != null)
                {
                    ctx.Response.Cookies.Add(new HttpCookie("ASP.NET_SessionId", string.Empty)
                    {
                        Expires = DateTime.UtcNow.AddDays(-1),
                        HttpOnly = true
                    });
                }

                if (ctx.Request.Cookies[AuthCookieName] != null)
                {
                    ctx.Response.Cookies.Add(new HttpCookie(AuthCookieName, string.Empty)
                    {
                        Expires = DateTime.UtcNow.AddDays(-1),
                        HttpOnly = true
                    });
                }
            }
        }

        public static void RotateSessionId()
        {
            var ctx = HttpContext.Current;
            if (ctx == null || ctx.Session == null || ctx.Response == null)
            {
                return;
            }

            // Issue a fresh anti-fixation token bound to both Session and an HttpOnly cookie
            // (avoids SessionIDManager.SaveSessionID mid-request which desyncs InProc SessionState).
            string token = Guid.NewGuid().ToString("N");
            ctx.Session[KeyAuthToken] = token;
            ctx.Items[ContextTokenIssuedKey] = true;

            var cookie = new HttpCookie(AuthCookieName, token)
            {
                HttpOnly = true,
                Path = "/",
                SameSite = SameSiteMode.Lax
            };
            if (ctx.Request != null && ctx.Request.IsSecureConnection)
            {
                cookie.Secure = true;
            }
            ctx.Response.Cookies.Set(cookie);
        }

        public static void RequireAuth()
        {
            if (IsAuthenticated)
            {
                return;
            }

            var ctx = HttpContext.Current;
            if (ctx == null)
            {
                throw new UnauthorizedAccessException("Authentication is required.");
            }

            string returnUrl = ctx.Request != null ? ctx.Request.RawUrl : string.Empty;
            string loginUrl = "~/Login.aspx";
            if (!string.IsNullOrEmpty(returnUrl) && !returnUrl.EndsWith("Login.aspx", StringComparison.OrdinalIgnoreCase))
            {
                loginUrl += "?ReturnUrl=" + HttpUtility.UrlEncode(returnUrl);
            }

            ctx.Response.Redirect(loginUrl, true);
        }

        public static void RequirePermission(string permissionCode)
        {
            RequireAuth();

            if (!HasPermission(permissionCode))
            {
                var ctx = HttpContext.Current;
                if (ctx != null)
                {
                    ctx.Response.Redirect("~/Default.aspx?error=unauthorized", true);
                }
                else
                {
                    throw new UnauthorizedAccessException("Missing required permission: " + permissionCode);
                }
            }
        }

        public static string GetClientIp()
        {
            var ctx = HttpContext.Current;
            if (ctx == null || ctx.Request == null)
            {
                return null;
            }

            string forwarded = ctx.Request.ServerVariables["HTTP_X_FORWARDED_FOR"];
            if (!string.IsNullOrWhiteSpace(forwarded))
            {
                string[] parts = forwarded.Split(',');
                if (parts.Length > 0 && !string.IsNullOrWhiteSpace(parts[0]))
                {
                    return parts[0].Trim();
                }
            }

            return ctx.Request.UserHostAddress;
        }
    }
}
