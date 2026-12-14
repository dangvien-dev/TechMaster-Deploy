using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
using System.Security;
using System.Security.Principal;
using System.Text.RegularExpressions;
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
        // B04-F1: false when the session-state gate skipped the logon. LogonCode is then -1, never a success.
        public bool LogonAttempted;
        public int LogonCode;
        public bool CleanupAttempted;
        public int CleanupCode;
        // B04-F1: PreExisting means the same remote name was already connected; OwnershipCode is the Win32 error of the pre-check
        // (0 = state known). In both cases nothing is added or closed, so the typed password is not validated.
        public bool PreExisting;
        public int OwnershipCode;
    }
    // The user Windows Terminal Services (WTS) reports for one Windows session. Status is "Ok" only when Sid holds the SID of the user of an
    // active session. Every other status says what could not be established and leaves Sid empty: "InvalidSession" (no such session id),
    // "NotActive" (the session is disconnected, idle or otherwise not the active one), "NoUser" (user name or domain name empty),
    // "TranslateFailed" (the account has no usable SID) and "ApiFailed" (a WTS call or its cleanup failed). The caller must never replace a
    // missing user with the identity of its own process.
    public sealed class SessionUserResult {
        public string Status="ApiFailed";
        public int SessionId;
        public int ConnectState=-1;
        public string Account="";
        public string Sid="";
        public int Win32Error;
        public string Detail="";
    }
    // One WTS query as the resolver sees it. Buffer is unmanaged memory that the resolver must hand back to its free routine; it is
    // IntPtr.Zero when the query failed, and Error is then the Win32 error.
    public sealed class SessionQueryResult {
        public IntPtr Buffer;
        public int Error;
    }
    // Who is signed in to a Windows session, asked from Windows itself instead of from a process that runs in it.
    public static class LanConnectSession {
        private const int WTS_USER_NAME=5;
        private const int WTS_DOMAIN_NAME=7;
        private const int WTS_CONNECT_STATE=8;
        private const int WTS_ACTIVE=0;
        private const int ERROR_INVALID_DATA=13;
        private const int ERROR_INVALID_PARAMETER=87;
        private const int ERROR_CTX_WINSTATION_NOT_FOUND=7022;
        [DllImport("wtsapi32.dll", CharSet=CharSet.Unicode, SetLastError=true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool WTSQuerySessionInformationW(IntPtr server, int sessionId, int infoClass, out IntPtr buffer, out int bytesReturned);
        [DllImport("wtsapi32.dll")]
        private static extern void WTSFreeMemory(IntPtr memory);

        public static SessionUserResult GetSessionUser(int sessionId) {
            return GetSessionUser(sessionId, QuerySession, FreeBuffer, TranslateToSid);
        }
        // The Win32 calls are passed in so that memory handling and every failure path can be exercised without a second Windows session.
        // Each buffer is freed as soon as its value is copied, before the next query and before the account is translated, so a failure
        // in any later step cannot leak it. The lookup never throws: anything unexpected is reported as "ApiFailed" and Sid stays empty.
        public static SessionUserResult GetSessionUser(int sessionId, Func<int,int,SessionQueryResult> query, Action<IntPtr> free, Func<string,string,string> translate) {
            var outcome=new SessionUserResult();
            outcome.SessionId=sessionId;
            if(sessionId<0) {
                outcome.Status="InvalidSession";
                outcome.Detail="Session id "+sessionId+" is not a Windows session.";
                return outcome;
            }
            try {
                int state;
                int error=ReadNumber(sessionId, WTS_CONNECT_STATE, query, free, out state);
                if(error!=0) return Failed(outcome, error, "The connect state of the session could not be read.");
                outcome.ConnectState=state;
                if(state!=WTS_ACTIVE) {
                    outcome.Status="NotActive";
                    outcome.Detail="The session is not active (connect state "+state+").";
                    return outcome;
                }
                string user;
                error=ReadText(sessionId, WTS_USER_NAME, query, free, out user);
                if(error!=0) return Failed(outcome, error, "The user name of the session could not be read.");
                string domain;
                error=ReadText(sessionId, WTS_DOMAIN_NAME, query, free, out domain);
                if(error!=0) return Failed(outcome, error, "The domain name of the session could not be read.");
                if(String.IsNullOrWhiteSpace(user) || String.IsNullOrWhiteSpace(domain)) {
                    outcome.Status="NoUser";
                    outcome.Detail="The session reports no user name or no domain name.";
                    return outcome;
                }
                string sid;
                try {
                    sid=translate(domain, user);
                } catch(Exception problem) {
                    outcome.Status="TranslateFailed";
                    outcome.Detail="The account "+domain+"\\"+user+" has no SID: "+problem.GetBaseException().Message;
                    return outcome;
                }
                sid=NormalizeSid(sid);
                if(sid==null) {
                    outcome.Status="TranslateFailed";
                    outcome.Detail="The account "+domain+"\\"+user+" did not translate to a valid SID.";
                    return outcome;
                }
                outcome.Account=domain+"\\"+user;
                outcome.Sid=sid;
                outcome.Status="Ok";
                return outcome;
            } catch(Exception problem) {
                outcome.Status="ApiFailed";
                outcome.Account="";
                outcome.Sid="";
                outcome.Detail=problem.GetType().Name+": "+problem.GetBaseException().Message;
                return outcome;
            }
        }
        // 87 (invalid parameter) and 7022 (no such session) are how Windows says the session id does not exist; that is InvalidSession, like a negative id.
        // Every other failure stays ApiFailed. Neither status carries a user.
        private static SessionUserResult Failed(SessionUserResult outcome, int error, string detail) {
            outcome.Status=(error==ERROR_INVALID_PARAMETER || error==ERROR_CTX_WINSTATION_NOT_FOUND) ? "InvalidSession" : "ApiFailed";
            outcome.Win32Error=error;
            outcome.Detail=detail+" Win32 error "+error+".";
            return outcome;
        }
        // Reads one text value. The unmanaged buffer is freed before this returns, whatever happens while it is read; a free routine that
        // throws is not swallowed. Returns 0, or the Win32 error (ERROR_INVALID_DATA when the query gave nothing usable).
        private static int ReadText(int sessionId, int infoClass, Func<int,int,SessionQueryResult> query, Action<IntPtr> free, out string text) {
            text=null;
            SessionQueryResult read=query(sessionId, infoClass);
            if(read==null) return ERROR_INVALID_DATA;
            if(read.Buffer==IntPtr.Zero) return read.Error!=0 ? read.Error : ERROR_INVALID_DATA;
            try {
                text=Marshal.PtrToStringUni(read.Buffer);
            } finally {
                free(read.Buffer);
            }
            return 0;
        }
        // Same for a 32-bit value (the connect state).
        private static int ReadNumber(int sessionId, int infoClass, Func<int,int,SessionQueryResult> query, Action<IntPtr> free, out int number) {
            number=0;
            SessionQueryResult read=query(sessionId, infoClass);
            if(read==null) return ERROR_INVALID_DATA;
            if(read.Buffer==IntPtr.Zero) return read.Error!=0 ? read.Error : ERROR_INVALID_DATA;
            try {
                number=Marshal.ReadInt32(read.Buffer);
            } finally {
                free(read.Buffer);
            }
            return 0;
        }
        // A SID is accepted only as S-1-<authority>-<at least one sub-authority> that Windows itself parses; anything else (an empty string, an
        // SDDL alias such as BA) is not a translation result. Returns the canonical text, or null.
        private static string NormalizeSid(string text) {
            if(String.IsNullOrWhiteSpace(text) || !Regex.IsMatch(text, @"^S-1-\d+(-\d+)+$")) return null;
            try {
                return new SecurityIdentifier(text).Value;
            } catch(ArgumentException) {
                return null;
            }
        }
        private static string TranslateToSid(string domain, string user) {
            return new NTAccount(domain, user).Translate(typeof(SecurityIdentifier)).Value;
        }
        private static SessionQueryResult QuerySession(int sessionId, int infoClass) {
            var read=new SessionQueryResult();
            IntPtr buffer;
            int bytes;
            if(WTSQuerySessionInformationW(IntPtr.Zero, sessionId, infoClass, out buffer, out bytes)) {
                read.Buffer=buffer;
            } else {
                read.Error=Marshal.GetLastWin32Error();
            }
            return read;
        }
        private static void FreeBuffer(IntPtr buffer) {
            WTSFreeMemory(buffer);
        }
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
        [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)]
        private struct USE_INFO_0 {
            public string Local;
            public string Remote;
        }
        [DllImport("netapi32.dll", CharSet=CharSet.Unicode)]
        private static extern int NetUseEnum(string serverName, int level, out IntPtr buffer, int preferredMaximumSize, out int entriesRead, out int totalEntries, ref int resumeHandle);
        [DllImport("netapi32.dll")]
        private static extern int NetApiBufferFree(IntPtr buffer);
        private const int MAX_PREFERRED_LENGTH=-1;
        private const int ERROR_MORE_DATA=234;

        // Connects with the given account without saving anything, then disconnects. Returns the Win32 error code (0 = success).
        // The disconnect is not forced, so Windows refuses to drop a connection that has open files. Checked on Windows 11 with
        // the same account: a mapped drive and a file open through it were not affected (forced or not), while a plain UNC
        // connection to the same share was removed even though a file opened by UNC path stayed readable.
        // This overload does not report the disconnect result; the Connect flow uses TestConnectionChecked.
        public static int TestConnection(string unc, string userName, SecureString password) {
            int cancelResult;
            return TestConnectionCore(unc, userName, password, RESOURCETYPE_DISK, false, true, out cancelResult);
        }
        // Same test, for the Connect flow, which also needs to know whether the test connection could be closed again.
        public static LanConnectTestResult TestConnectionChecked(string unc, string userName, SecureString password) {
            int cancelResult;
            int logonResult=TestConnectionCore(unc, userName, password, RESOURCETYPE_DISK, false, true, out cancelResult);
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
        // The disconnect after a successful logon is not forced (B04): 2401 open files / 2404 device in use mean the connection is
        // still used by a mapped drive or open files of this account and is left alone on purpose. Its result is returned next to the
        // logon result, never merged with it.
        // B04-F1: the remote name is looked up in this logon session's connections first, and only an Absent one is connected.
        // Connecting to a name that is already connected raises its reference count, which the app cannot safely give back.
        // The check and the connect are two calls: a connection made by someone else between them is not detected (TOCTOU).
        public static ServerLogonTestResult TestConnection(string unc, string userName, SecureString password, int resourceType) {
            int state=ConnectionState(unc);
            return ServerLogonWhenAbsent(state, delegate {
                int cancelResult;
                int logonResult=TestConnectionCore(unc, userName, password, resourceType, false, state==0, out cancelResult);
                return ToServerTestResult(logonResult, cancelResult);
            });
        }
        // The gate, with the logon (connect and its cleanup) passed in so that every state can be exercised without SMB.
        // state is what ConnectionState returned: 0 runs the logon once; 1 or a negative value never runs it.
        public static ServerLogonTestResult ServerLogonWhenAbsent(int state, Func<ServerLogonTestResult> logon) {
            if(state==0) return logon();
            var outcome=new ServerLogonTestResult();
            outcome.LogonCode=-1;
            outcome.PreExisting=state==1;
            outcome.OwnershipCode=state<0 ? -state : 0;
            return outcome;
        }
        // 1: the remote name is connected in this logon session (net use); 0: it is not; negative: -(Win32 error) of NetUseEnum,
        // meaning the state is unknown. The remote name is compared without regard to case; \\name and \\IP are different names.
        public static int ConnectionState(string unc) {
            if(String.IsNullOrWhiteSpace(unc) || !unc.StartsWith(@"\\")) throw new ArgumentException("UNC path required.");
            int resume=0;
            int status;
            do {
                IntPtr buffer;
                int read, total;
                status=NetUseEnum(null, 0, out buffer, MAX_PREFERRED_LENGTH, out read, out total, ref resume);
                if(status!=0 && status!=ERROR_MORE_DATA) {
                    if(buffer!=IntPtr.Zero) NetApiBufferFree(buffer);
                    return -status;
                }
                try {
                    int size=Marshal.SizeOf(typeof(USE_INFO_0));
                    for(int i=0; i<read; i++) {
                        var item=(USE_INFO_0)Marshal.PtrToStructure(new IntPtr(buffer.ToInt64()+(long)i*size), typeof(USE_INFO_0));
                        if(String.Equals(item.Remote, unc, StringComparison.OrdinalIgnoreCase)) return 1;
                    }
                } finally {if(buffer!=IntPtr.Zero) NetApiBufferFree(buffer);}
            } while(status==ERROR_MORE_DATA);
            return 0;
        }
        // TestConnectionCore disconnects only after a successful logon, so only then is cancelResult a Win32 result.
        public static ServerLogonTestResult ToServerTestResult(int logonResult, int cancelResult) {
            var outcome=new ServerLogonTestResult();
            outcome.LogonAttempted=true;
            outcome.LogonCode=logonResult;
            outcome.CleanupAttempted=logonResult==0;
            outcome.CleanupCode=cancelResult;
            return outcome;
        }
        // closeAfter false: the connection is not closed (B04-F1: the printer server test only runs here with it true).
        // LAN Connect (disk) callers keep their unchanged behavior and pass true.
        private static int TestConnectionCore(string unc, string userName, SecureString password, int resourceType, bool forceDisconnect, bool closeAfter, out int cancelResult) {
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
                if(result==0 && closeAfter) cancelResult=WNetCancelConnection2W(unc, 0, forceDisconnect);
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
        // Not forced (B04): a connection still used by open files or a mapped drive returns 2401 / 2404 and is not dropped.
        // Returns the Win32 code; the caller classifies it (0 / 2250 closed or nothing to close, 2401 / 2404 still in use, other = failure).
        public static int CloseConnection(string unc) {
            return WNetCancelConnection2W(unc, 0, false);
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
