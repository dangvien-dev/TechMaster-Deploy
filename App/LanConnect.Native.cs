using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
using System.Security;
namespace TechMaster {
    // Outcome of the Connect flow's test: Code is the Win32 result of the logon (0 = success); CleanupProblem is 0, or the Win32 code of
    // a failed disconnect of the test connection (only possible after a successful logon).
    public sealed class LanConnectTestResult {
        public int Code;
        public int CleanupProblem;
    }
    // Outcome of the shared-printer account test: both Win32 results exactly as Windows returned them. CleanupCode is the result of
    // closing the test connection and means something only when CleanupAttempted is true (a failed logon leaves nothing to close).
    // What each cleanup code allows is decided by the caller.
    public sealed class ServerLogonTestResult {
        public int LogonCode;
        public bool CleanupAttempted;
        public int CleanupCode;
    }
    // Saved Windows credentials for a file server (Credential Manager) and a connection test that stores nothing.
    public static class LanConnectNative {
        [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)]
        private struct CREDENTIAL {
            public int Flags;
            public int Type;
            public string TargetName;
            public string Comment;
            public System.Runtime.InteropServices.ComTypes.FILETIME LastWritten;
            public int CredentialBlobSize;
            public IntPtr CredentialBlob;
            public int Persist;
            public int AttributeCount;
            public IntPtr Attributes;
            public string TargetAlias;
            public string UserName;
        }
        [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)]
        private struct NETRESOURCE {
            public int Scope;
            public int Type;
            public int DisplayType;
            public int Usage;
            public string LocalName;
            public string RemoteName;
            public string Comment;
            public string Provider;
        }
        private const int CRED_TYPE_DOMAIN_PASSWORD=2;
        private const int CRED_PERSIST_LOCAL_MACHINE=2;
        private const int ERROR_NOT_FOUND=1168;
        private const int RESOURCETYPE_ANY=0;
        private const int RESOURCETYPE_DISK=1;
        private const int ERROR_NOT_CONNECTED=2250;
        private const int ERROR_OPEN_FILES=2401;
        private const int ERROR_DEVICE_IN_USE=2404;
        [DllImport("advapi32.dll", CharSet=CharSet.Unicode, SetLastError=true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool CredWriteW(ref CREDENTIAL credential, int flags);
        [DllImport("advapi32.dll", CharSet=CharSet.Unicode, SetLastError=true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool CredReadW(string target, int type, int flags, out IntPtr credential);
        [DllImport("advapi32.dll", CharSet=CharSet.Unicode, SetLastError=true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool CredDeleteW(string target, int type, int flags);
        [DllImport("advapi32.dll")]
        private static extern void CredFree(IntPtr buffer);
        [DllImport("mpr.dll", CharSet=CharSet.Unicode)]
        private static extern int WNetAddConnection2W(ref NETRESOURCE resource, IntPtr password, string userName, int flags);
        [DllImport("mpr.dll", CharSet=CharSet.Unicode)]
        private static extern int WNetCancelConnection2W(string name, int flags, [MarshalAs(UnmanagedType.Bool)] bool force);

        // Connects with the given account without saving anything, then disconnects. Returns the Win32 error code (0 = success).
        // The disconnect is not forced, so Windows refuses to drop a connection that has open files. Checked on Windows 11 with
        // the same account: a mapped drive and a file open through it were not affected (forced or not), while a plain UNC
        // connection to the same share was removed even though a file opened by UNC path stayed readable.
        // This overload does not report the disconnect result; the Connect flow uses TestConnectionChecked.
        public static int TestConnection(string unc, string userName, SecureString password) {
            int cancelResult;
            return TestConnectionCore(unc, userName, password, RESOURCETYPE_DISK, false, out cancelResult);
        }
        // Same test, for the Connect flow, which also needs to know whether the test connection could be closed again.
        public static LanConnectTestResult TestConnectionChecked(string unc, string userName, SecureString password) {
            int cancelResult;
            int logonResult=TestConnectionCore(unc, userName, password, RESOURCETYPE_DISK, false, out cancelResult);
            return ToTestResult(logonResult, cancelResult);
        }
        // Combines the logon result with the result of the non-forced disconnect that follows a successful logon (cancelResult is
        // 0 when there was nothing to disconnect). A failed logon has no connection of ours to close, so it never has a cleanup problem.
        // Not a cleanup problem: 0 (closed); 2250 not connected (nothing left to close); 2401 open files and 2404 device in use (the
        // connection is used by a mapped drive or open files of this account, which the non-forced disconnect leaves alone on purpose).
        // Any other code (bad profile 1206, cannot open profile 1205, extended error 1208, unknown) is kept as the cleanup problem.
        public static LanConnectTestResult ToTestResult(int logonResult, int cancelResult) {
            var outcome=new LanConnectTestResult();
            outcome.Code=logonResult;
            if(logonResult==0 && cancelResult!=0 && cancelResult!=ERROR_NOT_CONNECTED && cancelResult!=ERROR_OPEN_FILES && cancelResult!=ERROR_DEVICE_IN_USE) outcome.CleanupProblem=cancelResult;
            return outcome;
        }
        // resourceType 0 (RESOURCETYPE_ANY) with \\server\IPC$ checks the account on a computer that only shares printers.
        // The disconnect after a successful logon is forced; its result is returned next to the logon result, never merged with it.
        public static ServerLogonTestResult TestConnection(string unc, string userName, SecureString password, int resourceType) {
            int cancelResult;
            int logonResult=TestConnectionCore(unc, userName, password, resourceType, true, out cancelResult);
            return ToServerTestResult(logonResult, cancelResult);
        }
        // TestConnectionCore disconnects only after a successful logon, so only then is cancelResult a Win32 result.
        public static ServerLogonTestResult ToServerTestResult(int logonResult, int cancelResult) {
            var outcome=new ServerLogonTestResult();
            outcome.LogonCode=logonResult;
            outcome.CleanupAttempted=logonResult==0;
            outcome.CleanupCode=cancelResult;
            return outcome;
        }
        private static int TestConnectionCore(string unc, string userName, SecureString password, int resourceType, bool forceDisconnect, out int cancelResult) {
            cancelResult=0;
            if(String.IsNullOrWhiteSpace(unc) || !unc.StartsWith(@"\\")) throw new ArgumentException("UNC path required.");
            if(password==null || password.Length==0) throw new ArgumentException("Password required.");
            if(resourceType!=RESOURCETYPE_ANY && resourceType!=RESOURCETYPE_DISK) throw new ArgumentException("Resource type must be any or disk.");
            var resource=new NETRESOURCE();
            resource.Type=resourceType;
            resource.RemoteName=unc;
            IntPtr secret=Marshal.SecureStringToGlobalAllocUnicode(password);
            try {
                int result=WNetAddConnection2W(ref resource, secret, userName, 0);
                if(result==0) cancelResult=WNetCancelConnection2W(unc, 0, forceDisconnect);
                return result;
            } finally {Marshal.ZeroFreeGlobalAllocUnicode(secret);}
        }
        // Keeps the connection open (nothing saved) so a following call to the server, such as reading its
        // printers, runs with this account. Returns the Win32 error code; close it with CloseConnection.
        public static int OpenConnection(string unc, string userName, SecureString password) {
            if(String.IsNullOrWhiteSpace(unc) || !unc.StartsWith(@"\\")) throw new ArgumentException("UNC path required.");
            if(password==null || password.Length==0) throw new ArgumentException("Password required.");
            var resource=new NETRESOURCE();
            resource.Type=RESOURCETYPE_ANY;
            resource.RemoteName=unc;
            IntPtr secret=Marshal.SecureStringToGlobalAllocUnicode(password);
            try {return WNetAddConnection2W(ref resource, secret, userName, 0);}
            finally {Marshal.ZeroFreeGlobalAllocUnicode(secret);}
        }
        public static int CloseConnection(string unc) {
            return WNetCancelConnection2W(unc, 0, true);
        }
        // Same as cmdkey /add:<server> /user:<user>, without putting the password on a command line.
        public static void SavePassword(string server, string userName, SecureString password) {
            if(String.IsNullOrWhiteSpace(server) || String.IsNullOrWhiteSpace(userName)) throw new ArgumentException("Server and user required.");
            if(password==null || password.Length==0) throw new ArgumentException("Password required.");
            IntPtr secret=Marshal.SecureStringToGlobalAllocUnicode(password);
            try {
                var credential=new CREDENTIAL();
                credential.Type=CRED_TYPE_DOMAIN_PASSWORD;
                credential.TargetName=server;
                credential.UserName=userName;
                credential.Comment="TechMaster LAN";
                credential.CredentialBlob=secret;
                credential.CredentialBlobSize=password.Length*2;
                credential.Persist=CRED_PERSIST_LOCAL_MACHINE;
                if(!CredWriteW(ref credential, 0)) throw new Win32Exception(Marshal.GetLastWin32Error());
            } finally {Marshal.ZeroFreeGlobalAllocUnicode(secret);}
        }
        // User name saved for the server, or null. The password itself cannot be read back.
        public static string SavedUser(string server) {
            IntPtr pointer;
            if(!CredReadW(server, CRED_TYPE_DOMAIN_PASSWORD, 0, out pointer)) {
                int error=Marshal.GetLastWin32Error();
                if(error==ERROR_NOT_FOUND) return null;
                throw new Win32Exception(error);
            }
            try {
                var credential=(CREDENTIAL)Marshal.PtrToStructure(pointer, typeof(CREDENTIAL));
                return credential.UserName??String.Empty;
            } finally {CredFree(pointer);}
        }
        public static bool DeletePassword(string server) {
            if(CredDeleteW(server, CRED_TYPE_DOMAIN_PASSWORD, 0)) return true;
            int error=Marshal.GetLastWin32Error();
            if(error==ERROR_NOT_FOUND) return false;
            throw new Win32Exception(error);
        }
    }
}
