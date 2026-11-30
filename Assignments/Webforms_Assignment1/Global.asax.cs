using System;
using System.IO;
using System.Web;
using System.Web.Optimization;
using System.Web.Routing;

namespace Webforms_Assignment1
{
    public class Global : HttpApplication
    {
        void Application_Start(object sender, EventArgs e)
        {
            // Code that runs on application startup
            RouteConfig.RegisterRoutes(RouteTable.Routes);
            BundleConfig.RegisterBundles(BundleTable.Bundles);
        }

        void Session_Start(object sender, EventArgs e)
        {
            // Ensure ASP.NET issues and persists the session cookie so ViewStateUserKey stays consistent across anonymous GET/POST
            if (Session != null && Session["__vp_init"] == null)
            {
                Session["__vp_init"] = 1;
            }
        }

        void Application_Error(object sender, EventArgs e)
        {
            Exception ex = Server.GetLastError();
            if (ex == null) return;

            string correlationId = Guid.NewGuid().ToString("N").Substring(0, 12).ToUpperInvariant();
            try
            {
                string logDir = Server.MapPath("~/App_Data");
                if (!string.IsNullOrEmpty(logDir) && Directory.Exists(logDir))
                {
                    string logPath = Path.Combine(logDir, "error.log");
                    string rawUrl = Request != null ? Request.RawUrl : "N/A";
                    string entry = string.Format("[{0:u}] CorrelationId={1} Path={2} Exception={3}{4}---{4}",
                        DateTime.UtcNow,
                        correlationId,
                        rawUrl,
                        ex.GetBaseException(),
                        Environment.NewLine);
                    File.AppendAllText(logPath, entry);
                }
            }
            catch
            {
                // Avoid secondary exceptions during error logging
            }

            if (Context != null)
            {
                Context.Items["ErrorCorrelationId"] = correlationId;
            }

            Server.ClearError();
            if (Response != null && !Response.IsRequestBeingRedirected)
            {
                Response.Redirect("~/Error.aspx?cid=" + HttpUtility.UrlEncode(correlationId), false);
                Context.ApplicationInstance.CompleteRequest();
            }
        }
    }
}