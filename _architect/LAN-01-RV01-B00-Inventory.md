# LAN-01 / RV01-B00 — Inventory chi tiết

Các file dưới đây thuộc allowlist B00 tại SHA `47e60088296aad8634c5867e7dbd0b516169dad6`. Danh sách ghi các khai báo hàm, native interop và dependency nạp trực tiếp. Báo cáo chính mô tả dependency đến Windows và luồng gọi.


### [App/Chay-Tu-Mang.bat](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Chay-Tu-Mang.bat) (5 dòng)

- [L5](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Chay-Tu-Mang.bat#L5) `powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Network.Launch.ps1"`

### [App/DesktopIdentity.cs](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/DesktopIdentity.cs) (31 dòng)

- [L5](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/DesktopIdentity.cs#L5) `[DllImport("shell32.dll", CharSet=CharSet.Unicode)]`
- [L6](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/DesktopIdentity.cs#L6) `private static extern int SetCurrentProcessExplicitAppUserModelID(string id);`
- [L7](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/DesktopIdentity.cs#L7) `[DllImport("shell32.dll")]`
- [L8](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/DesktopIdentity.cs#L8) `private static extern int GetCurrentProcessExplicitAppUserModelID(out IntPtr id);`
- [L9](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/DesktopIdentity.cs#L9) `public static void Initialize() {`
- [L13](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/DesktopIdentity.cs#L13) `[DllImport("user32.dll")]`
- [L14](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/DesktopIdentity.cs#L14) `private static extern bool ShowWindowAsync(IntPtr window, int command);`
- [L15](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/DesktopIdentity.cs#L15) `[DllImport("user32.dll")]`
- [L16](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/DesktopIdentity.cs#L16) `private static extern bool IsIconic(IntPtr window);`
- [L17](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/DesktopIdentity.cs#L17) `[DllImport("user32.dll")]`
- [L18](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/DesktopIdentity.cs#L18) `private static extern bool SetForegroundWindow(IntPtr window);`
- [L19](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/DesktopIdentity.cs#L19) `public static bool ActivateWindow(IntPtr window) {`
- [L24](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/DesktopIdentity.cs#L24) `public static string CurrentId() {`

### [App/LanAccounts.Core.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Core.ps1) (167 dòng)

- [L5](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Core.ps1#L5) `. (Join-Path $PSScriptRoot 'Windows.Tools.ps1')`
- [L14](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Core.ps1#L14) `Initialize-DeployLanNative`
- [L15](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Core.ps1#L15) `if(-not ('TechMaster.LanAccountsNative' -as [type])){Add-Type -Path (Join-Path $PSScriptRoot 'LanAccounts.Native.cs')}`
- [L17](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Core.ps1#L17) `Assert-DeployLanAdmin`
- [L21](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Core.ps1#L21) `Get-DeployLanAccountRights`
- [L22](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Core.ps1#L22) `Add-DeployLanAccountRights`
- [L23](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Core.ps1#L23) `Remove-DeployLanAccountRights`
- [L24](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Core.ps1#L24) `Get-DeployLanGroupSids`
- [L25](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Core.ps1#L25) `Test-DeployLanPasswordMatch`
- [L26](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Core.ps1#L26) `Open-DeployLanHiddenKey`
- [L34](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Core.ps1#L34) `Get-DeployLanHidden`
- [L39](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Core.ps1#L39) `Set-DeployLanHidden`
- [L43](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Core.ps1#L43) `Remove-DeployLanHidden`
- [L47](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Core.ps1#L47) `Get-DeployLanRole`
- [L52](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Core.ps1#L52) `Find-DeployLanUser`
- [L53](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Core.ps1#L53) `Test-DeployLanOwned`
- [L54](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Core.ps1#L54) `Get-DeployLanAccountState`
- [L86](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Core.ps1#L86) `ConvertTo-DeployLanError`
- [L90](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Core.ps1#L90) `Set-DeployLanAccount`
- [L148](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Core.ps1#L148) `Invoke-DeployLanAccounts`

### [App/LanAccounts.Native.cs](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Native.cs) (141 dòng)

- [L28](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Native.cs#L28) `[DllImport("advapi32.dll")]`
- [L29](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Native.cs#L29) `private static extern uint LsaOpenPolicy(IntPtr systemName, ref LSA_OBJECT_ATTRIBUTES attributes, int access, out IntPtr policy);`
- [L30](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Native.cs#L30) `[DllImport("advapi32.dll")]`
- [L31](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Native.cs#L31) `private static extern uint LsaAddAccountRights(IntPtr policy, byte[] sid, LSA_UNICODE_STRING[] rights, int count);`
- [L32](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Native.cs#L32) `[DllImport("advapi32.dll")]`
- [L33](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Native.cs#L33) `private static extern uint LsaRemoveAccountRights(IntPtr policy, byte[] sid, [MarshalAs(UnmanagedType.U1)] bool allRights, LSA_UNICODE_STRING[] rights, int count);`
- [L34](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Native.cs#L34) `[DllImport("advapi32.dll")]`
- [L35](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Native.cs#L35) `private static extern uint LsaEnumerateAccountRights(IntPtr policy, byte[] sid, out IntPtr rights, out int count);`
- [L36](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Native.cs#L36) `[DllImport("advapi32.dll")]`
- [L37](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Native.cs#L37) `private static extern uint LsaFreeMemory(IntPtr buffer);`
- [L38](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Native.cs#L38) `[DllImport("advapi32.dll")]`
- [L39](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Native.cs#L39) `private static extern uint LsaClose(IntPtr policy);`
- [L40](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Native.cs#L40) `[DllImport("advapi32.dll")]`
- [L41](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Native.cs#L41) `private static extern int LsaNtStatusToWinError(uint status);`
- [L42](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Native.cs#L42) `[DllImport("netapi32.dll", CharSet=CharSet.Unicode)]`
- [L43](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Native.cs#L43) `private static extern int NetUserGetLocalGroups(string server, string user, int level, int flags, out IntPtr buffer, int preferredMaximum, out int entriesRead, out int totalEntries);`
- [L44](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Native.cs#L44) `[DllImport("netapi32.dll")]`
- [L45](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Native.cs#L45) `private static extern int NetApiBufferFree(IntPtr buffer);`
- [L47](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Native.cs#L47) `private static byte[] SidBytes(string sid) {`
- [L53](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Native.cs#L53) `private static IntPtr OpenPolicy() {`
- [L61](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Native.cs#L61) `private static LSA_UNICODE_STRING[] Strings(string[] values, List<IntPtr> allocated) {`
- [L72](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Native.cs#L72) `public static string[] GetRights(string sid) {`
- [L90](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Native.cs#L90) `public static void AddRights(string sid, string[] rights) {`
- [L103](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Native.cs#L103) `public static void RemoveAllRights(string sid) {`
- [L111](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Native.cs#L111) `public static string[] LocalGroupSids(string userName) {`
- [L126](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Native.cs#L126) `public static bool SecureEquals(SecureString first, SecureString second) {`

### [App/LanAccounts.UI.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.UI.ps1) (119 dòng)

- [L1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.UI.ps1#L1) `Set-DeployLanAccountsView`
- [L15](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.UI.ps1#L15) `Get-DeployLanAccountRequests`
- [L30](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.UI.ps1#L30) `Clear-DeployLanPasswords`
- [L36](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.UI.ps1#L36) `Set-DeployLanAccountsBusy`
- [L40](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.UI.ps1#L40) `Start-DeployLanAccountsTask`
- [L59](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.UI.ps1#L59) `. $core`
- [L76](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.UI.ps1#L76) `New-DeployLanAccountsWindow`
- [L119](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.UI.ps1#L119) `Show-DeployLanAccounts`

### [App/LanAccountsWindow.xml](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccountsWindow.xml) (43 dòng)


### [App/LanConnect.Core.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Core.ps1) (136 dòng)

- [L4](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Core.ps1#L4) `. (Join-Path $PSScriptRoot 'Windows.Tools.ps1')`
- [L5](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Core.ps1#L5) `Initialize-DeployConnectNative`
- [L6](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Core.ps1#L6) `if(-not ('TechMaster.LanConnectNative' -as [type])){Add-Type -Path (Join-Path $PSScriptRoot 'LanConnect.Native.cs')}`
- [L8](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Core.ps1#L8) `Test-DeployShareLogon`
- [L9](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Core.ps1#L9) `Save-DeployShareCredential`
- [L10](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Core.ps1#L10) `Get-DeployShareCredentialUser`
- [L11](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Core.ps1#L11) `Remove-DeployShareCredential`
- [L12](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Core.ps1#L12) `ConvertFrom-DeployShareUnc`
- [L19](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Core.ps1#L19) `Get-DeployShareLogonError`
- [L34](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Core.ps1#L34) `Get-DeployDesktopUserSid`
- [L44](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Core.ps1#L44) `Assert-DeployConnectUser`
- [L52](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Core.ps1#L52) `Get-DeployDesktopPath`
- [L53](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Core.ps1#L53) `New-DeployShareShortcut`
- [L62](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Core.ps1#L62) `Get-DeployUsedDriveLetters`
- [L68](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Core.ps1#L68) `Get-DeployFreeDriveLetters`
- [L72](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Core.ps1#L72) `Get-DeployDriveMapping`
- [L78](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Core.ps1#L78) `Write-DeployDriveMapping`
- [L89](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Core.ps1#L89) `Connect-DeployLanShare`
- [L129](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Core.ps1#L129) `Remove-DeployLanConnection`

### [App/LanConnect.Native.cs](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Native.cs) (126 dòng)

- [L39](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Native.cs#L39) `[DllImport("advapi32.dll", CharSet=CharSet.Unicode, SetLastError=true)]`
- [L41](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Native.cs#L41) `private static extern bool CredWriteW(ref CREDENTIAL credential, int flags);`
- [L42](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Native.cs#L42) `[DllImport("advapi32.dll", CharSet=CharSet.Unicode, SetLastError=true)]`
- [L44](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Native.cs#L44) `private static extern bool CredReadW(string target, int type, int flags, out IntPtr credential);`
- [L45](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Native.cs#L45) `[DllImport("advapi32.dll", CharSet=CharSet.Unicode, SetLastError=true)]`
- [L47](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Native.cs#L47) `private static extern bool CredDeleteW(string target, int type, int flags);`
- [L48](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Native.cs#L48) `[DllImport("advapi32.dll")]`
- [L49](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Native.cs#L49) `private static extern void CredFree(IntPtr buffer);`
- [L50](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Native.cs#L50) `[DllImport("mpr.dll", CharSet=CharSet.Unicode)]`
- [L51](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Native.cs#L51) `private static extern int WNetAddConnection2W(ref NETRESOURCE resource, IntPtr password, string userName, int flags);`
- [L52](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Native.cs#L52) `[DllImport("mpr.dll", CharSet=CharSet.Unicode)]`
- [L53](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Native.cs#L53) `private static extern int WNetCancelConnection2W(string name, int flags, [MarshalAs(UnmanagedType.Bool)] bool force);`
- [L56](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Native.cs#L56) `public static int TestConnection(string unc, string userName, SecureString password) {`
- [L60](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Native.cs#L60) `public static int TestConnection(string unc, string userName, SecureString password, int resourceType) {`
- [L76](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Native.cs#L76) `public static int OpenConnection(string unc, string userName, SecureString password) {`
- [L86](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Native.cs#L86) `public static int CloseConnection(string unc) {`
- [L90](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Native.cs#L90) `public static void SavePassword(string server, string userName, SecureString password) {`
- [L107](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Native.cs#L107) `public static string SavedUser(string server) {`
- [L119](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Native.cs#L119) `public static bool DeletePassword(string server) {`

### [App/LanConnect.UI.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.UI.ps1) (83 dòng)

- [L1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.UI.ps1#L1) `Set-DeployConnectDrives`
- [L8](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.UI.ps1#L8) `Set-DeployConnectBusy`
- [L12](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.UI.ps1#L12) `Start-DeployConnectTask`
- [L33](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.UI.ps1#L33) `. $core`
- [L50](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.UI.ps1#L50) `New-DeployConnectWindow`
- [L83](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.UI.ps1#L83) `Show-DeployConnect`

### [App/LanConnectWindow.xml](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnectWindow.xml) (30 dòng)


### [App/LanShare.Core.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShare.Core.ps1) (222 dòng)

- [L4](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShare.Core.ps1#L4) `. (Join-Path $PSScriptRoot 'LanAccounts.Core.ps1')`
- [L10](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShare.Core.ps1#L10) `Get-DeployShareFolderCheck`
- [L33](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShare.Core.ps1#L33) `Get-DeployShareDriveType`
- [L34](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShare.Core.ps1#L34) `ConvertTo-DeployShareName`
- [L44](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShare.Core.ps1#L44) `Test-DeployShareName`
- [L49](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShare.Core.ps1#L49) `ConvertTo-DeploySharePath`
- [L50](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShare.Core.ps1#L50) `Get-DeployAdminsAccount`
- [L51](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShare.Core.ps1#L51) `Get-DeployShareRights`
- [L52](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShare.Core.ps1#L52) `Get-DeployFolderSddl`
- [L56](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShare.Core.ps1#L56) `Set-DeployFolderAccess`
- [L68](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShare.Core.ps1#L68) `Get-DeployFolderAccess`
- [L81](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShare.Core.ps1#L81) `Get-DeployShareAccessMap`
- [L95](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShare.Core.ps1#L95) `Get-DeployShareFirewallState`
- [L101](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShare.Core.ps1#L101) `Enable-DeployShareFirewall`
- [L109](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShare.Core.ps1#L109) `Get-DeployNetworkProfiles`
- [L112](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShare.Core.ps1#L112) `Get-DeployShareAddresses`
- [L119](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShare.Core.ps1#L119) `Get-DeployShareState`
- [L140](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShare.Core.ps1#L140) `Set-DeployFolderShare`

### [App/LanShare.UI.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShare.UI.ps1) (138 dòng)

- [L1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShare.UI.ps1#L1) `Select-DeployFolder`
- [L2](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShare.UI.ps1#L2) `Add-Type -AssemblyName System.Windows.Forms`
- [L11](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShare.UI.ps1#L11) `Set-DeployShareAccessChoice`
- [L15](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShare.UI.ps1#L15) `Get-DeployShareAccessChoice`
- [L16](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShare.UI.ps1#L16) `Set-DeployShareView`
- [L51](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShare.UI.ps1#L51) `Set-DeployShareBusy`
- [L55](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShare.UI.ps1#L55) `Start-DeployShareTask`
- [L81](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShare.UI.ps1#L81) `. $core`
- [L97](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShare.UI.ps1#L97) `New-DeployShareWindow`
- [L138](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShare.UI.ps1#L138) `Show-DeployShare`

### [App/LanShareWindow.xml](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShareWindow.xml) (45 dòng)


### [App/Network.Launch.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Network.Launch.ps1) (16 dòng)

- [L6](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Network.Launch.ps1#L6) `. (Join-Path $PSScriptRoot 'Network.Sync.ps1')`

### [App/Network.Sync.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Network.Sync.ps1) (233 dòng)

- [L1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Network.Sync.ps1#L1) `# Client side of "Chạy TechMaster qua mạng" (Network.Launch.ps1, opened from \\MÁY\TechMaster$\App).`
- [L13](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Network.Sync.ps1#L13) `Test-DeployNetworkPath`
- [L20](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Network.Sync.ps1#L20) `Get-DeployNetworkBlobHash`
- [L26](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Network.Sync.ps1#L26) `Get-DeployNetworkSha256`
- [L30](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Network.Sync.ps1#L30) `ConvertFrom-DeployNetworkIndex`
- [L48](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Network.Sync.ps1#L48) `Test-DeployNetworkBytes`
- [L53](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Network.Sync.ps1#L53) `Test-DeployNetworkFile`
- [L58](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Network.Sync.ps1#L58) `Get-DeployNetworkTarget`
- [L62](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Network.Sync.ps1#L62) `Test-DeployNetworkLocked`
- [L76](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Network.Sync.ps1#L76) `Get-DeployNetworkLocalVersion`
- [L82](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Network.Sync.ps1#L82) `Get-DeployNetworkIndexFile`
- [L87](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Network.Sync.ps1#L87) `Get-DeployNetworkSourceProblems`
- [L93](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Network.Sync.ps1#L93) `Copy-DeployNetworkStage`
- [L129](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Network.Sync.ps1#L129) `Protect-DeployNetworkFolder`
- [L145](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Network.Sync.ps1#L145) `Install-DeployNetworkCopy`
- [L186](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Network.Sync.ps1#L186) `Start-DeployNetworkApp`
- [L193](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Network.Sync.ps1#L193) `Get-DeployNetworkElevatedCommand`
- [L211](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Network.Sync.ps1#L211) `# Entry used by Network.Launch.ps1. Returns what happened; throws with a message for the user.`
- [L212](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Network.Sync.ps1#L212) `Start-DeployNetworkRun`

### [App/NetworkRun.Core.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/NetworkRun.Core.ps1) (139 dòng)

- [L5](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/NetworkRun.Core.ps1#L5) `. (Join-Path $PSScriptRoot 'LanShare.Core.ps1')`
- [L6](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/NetworkRun.Core.ps1#L6) `. (Join-Path $PSScriptRoot 'Network.Sync.ps1')`
- [L11](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/NetworkRun.Core.ps1#L11) `$script:DeployNetworkRequired=@('version.txt','App\TechMaster-Deploy.ps1','App\Network.Launch.ps1','App\Network.Sync.ps1','App\Chay-Tu-Mang.bat')`
- [L13](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/NetworkRun.Core.ps1#L13) `Get-DeployNetworkRoot`
- [L27](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/NetworkRun.Core.ps1#L27) `Get-DeployNetworkAccounts`
- [L35](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/NetworkRun.Core.ps1#L35) `Get-DeployNetworkShare`
- [L41](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/NetworkRun.Core.ps1#L41) `Get-DeployNetworkClientPaths`
- [L45](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/NetworkRun.Core.ps1#L45) `Test-DeployNetworkNtfs`
- [L47](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/NetworkRun.Core.ps1#L47) `Clear-DeployNetworkFolderAccess`
- [L55](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/NetworkRun.Core.ps1#L55) `Get-DeployNetworkRunState`
- [L73](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/NetworkRun.Core.ps1#L73) `Set-DeployNetworkRunShare`
- [L129](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/NetworkRun.Core.ps1#L129) `Remove-DeployNetworkRunShare`

### [App/NetworkRun.UI.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/NetworkRun.UI.ps1) (120 dòng)

- [L1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/NetworkRun.UI.ps1#L1) `Set-DeployNetworkRunView`
- [L31](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/NetworkRun.UI.ps1#L31) `Set-DeployNetworkRunBusy`
- [L37](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/NetworkRun.UI.ps1#L37) `Start-DeployNetworkRunTask`
- [L62](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/NetworkRun.UI.ps1#L62) `. $core`
- [L79](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/NetworkRun.UI.ps1#L79) `New-DeployNetworkRunWindow`
- [L120](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/NetworkRun.UI.ps1#L120) `Show-DeployNetworkRun`

### [App/NetworkRunWindow.xml](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/NetworkRunWindow.xml) (41 dòng)


### [App/Pdf.Printer.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Pdf.Printer.ps1) (19 dòng)

- [L2](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Pdf.Printer.ps1#L2) `Get-DeployPdfPrinterInventory`
- [L8](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Pdf.Printer.ps1#L8) `Complete-DeployFoxitReader`

### [App/PrinterConnect.Core.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1) (611 dòng)

- [L10](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L10) `. (Join-Path $PSScriptRoot 'Windows.Tools.ps1')`
- [L11](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L11) `. (Join-Path $PSScriptRoot 'LanConnect.Core.ps1')`
- [L12](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L12) `. (Join-Path $PSScriptRoot 'Defaults.Core.ps1')`
- [L18](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L18) `ConvertFrom-DeployPrinterAddress`
- [L31](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L31) `ConvertFrom-DeployPrinterPortNumber`
- [L38](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L38) `Assert-DeployPrinterName`
- [L44](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L44) `ConvertFrom-DeployPrinterShare`
- [L49](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L49) `Get-DeployPrinterPortName`
- [L55](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L55) `Test-DeployPrinterAdmin`
- [L56](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L56) `Test-DeployTcpPort`
- [L64](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L64) `Test-DeployPing`
- [L68](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L68) `Test-DeployServerLogon`
- [L73](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L73) `Open-DeployServerSession`
- [L77](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L77) `Close-DeployServerSession`
- [L81](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L81) `Get-DeploySpoolerState`
- [L82](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L82) `Restart-DeployPrintSpooler`
- [L83](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L83) `Get-DeployPrinterArchitecture`
- [L88](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L88) `Get-DeployPrinterEnvironment`
- [L91](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L91) `Get-DeployInstalledPrinterDrivers`
- [L95](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L95) `Get-DeployRemotePrinterDriver`
- [L100](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L100) `Invoke-DeployPnputil`
- [L115](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L115) `Invoke-DeployPrinterTestPage`
- [L122](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L122) `Get-DeployPrinterRpcBackupPath`
- [L128](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L128) `Open-DeployPrinterPolicyRoot`
- [L132](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L132) `Get-DeployPrinterRpcSetting`
- [L142](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L142) `Set-DeployPrinterRpcSetting`
- [L157](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L157) `Get-DeployPrinterErrorCode`
- [L188](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L188) `Format-DeployPrinterCode`
- [L189](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L189) `Get-DeployPrinterErrorText`
- [L232](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L232) `Remove-DeployInfComment`
- [L240](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L240) `Resolve-DeployInfString`
- [L251](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L251) `Read-DeployInfText`
- [L260](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L260) `Get-DeployPrinterInfModels`
- [L313](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L313) `Get-DeployPrinterDriverPackages`
- [L333](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L333) `Install-DeployPrinterDriver`
- [L353](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L353) `Get-DeployPrinterRpcView`
- [L364](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L364) `Set-DeployPrinterRpcCompatibility`
- [L399](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L399) `New-DeployPrinterCheck`
- [L400](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L400) `Format-DeployPrinterDiagnosis`
- [L406](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L406) `Get-DeployIpPrinterDiagnosis`
- [L426](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L426) `Get-DeploySharePrinterDiagnosis`
- [L468](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L468) `Complete-DeployPrinterSetup`
- [L482](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L482) `Add-DeployIpPrinter`
- [L521](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L521) `Get-DeployPrinterContext`
- [L526](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L526) `Connect-DeploySharedPrinter`
- [L583](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L583) `Invoke-DeployPrinterConnectAction`

### [App/PrinterConnect.UI.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.UI.ps1) (160 dòng)

- [L1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.UI.ps1#L1) `New-DeployPrinterDriverItem`
- [L2](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.UI.ps1#L2) `Set-DeployPrinterDriverList`
- [L16](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.UI.ps1#L16) `Set-DeployPrinterRpcState`
- [L22](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.UI.ps1#L22) `Set-DeployPrinterConnectBusy`
- [L26](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.UI.ps1#L26) `Get-DeployPrinterConnectPayload`
- [L59](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.UI.ps1#L59) `Start-DeployPrinterConnectTask`
- [L81](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.UI.ps1#L81) `. $core`
- [L97](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.UI.ps1#L97) `Complete-DeployPrinterConnectTask`
- [L111](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.UI.ps1#L111) `Select-DeployPrinterDriverFolder`
- [L112](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.UI.ps1#L112) `Add-Type -AssemblyName System.Windows.Forms`
- [L117](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.UI.ps1#L117) `New-DeployPrinterConnectWindow`
- [L160](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.UI.ps1#L160) `Show-DeployPrinterConnect`

### [App/PrinterConnectWindow.xml](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnectWindow.xml) (55 dòng)


### [App/Test-LanAccounts.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Test-LanAccounts.ps1) (109 dòng)


### [App/Test-LanAccountsWpf.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Test-LanAccountsWpf.ps1) (63 dòng)


### [App/Test-LanConnect.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Test-LanConnect.ps1) (75 dòng)


### [App/Test-LanShare.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Test-LanShare.ps1) (123 dòng)


### [App/Test-LanShareWpf.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Test-LanShareWpf.ps1) (139 dòng)


### [App/Test-NetworkRun.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Test-NetworkRun.ps1) (225 dòng)


### [App/Test-PrinterConnect.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Test-PrinterConnect.ps1) (268 dòng)


### [App/Test-PrinterConnectWpf.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Test-PrinterConnectWpf.ps1) (145 dòng)


### [App/Test-WpfRuntime.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Test-WpfRuntime.ps1) (28 dòng)


### [App/Wpf.Runtime.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Wpf.Runtime.ps1) (348 dòng)

- [L2](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Wpf.Runtime.ps1#L2) `Initialize-DeployRoundedBorder`
- [L29](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Wpf.Runtime.ps1#L29) `Initialize-DeployRoundedButtons`
- [L73](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Wpf.Runtime.ps1#L73) `Initialize-DeployCheckBoxes`
- [L107](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Wpf.Runtime.ps1#L107) `Test-DeploySingleLineInput`
- [L111](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Wpf.Runtime.ps1#L111) `Initialize-DeployInputRows`
- [L138](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Wpf.Runtime.ps1#L138) `Initialize-DeployTables`
- [L180](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Wpf.Runtime.ps1#L180) `Set-DeployNoticeKind`
- [L194](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Wpf.Runtime.ps1#L194) `Set-DeployNotice`
- [L198](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Wpf.Runtime.ps1#L198) `Initialize-DeployNotice`
- [L218](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Wpf.Runtime.ps1#L218) `Import-DeployWindow`
- [L219](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Wpf.Runtime.ps1#L219) `Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase`
- [L220](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Wpf.Runtime.ps1#L220) `if (-not ('TechMaster.DesktopIdentity' -as [type])) { Add-Type -Path (Join-Path $PSScriptRoot 'DesktopIdentity.cs') }`
- [L264](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Wpf.Runtime.ps1#L264) `New-DeployTimer`
- [L271](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Wpf.Runtime.ps1#L271) `Start-DeployWork`
- [L285](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Wpf.Runtime.ps1#L285) `Request-DeployWorkCancel`
- [L292](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Wpf.Runtime.ps1#L292) `Receive-DeployWork`
- [L303](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Wpf.Runtime.ps1#L303) `New-DeployConfirmWindow`
- [L316](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Wpf.Runtime.ps1#L316) `Show-DeployMessage`
- [L321](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Wpf.Runtime.ps1#L321) `Confirm-Box`
- [L326](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Wpf.Runtime.ps1#L326) `Select-DeployOption`
- [L335](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Wpf.Runtime.ps1#L335) `Request-DeployText`
- [L343](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Wpf.Runtime.ps1#L343) `Select-DeployFile`

### [FixClone/DriverFix.Core.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Core.ps1) (242 dòng)

- [L2](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Core.ps1#L2) `. (Join-Path $PSScriptRoot 'DriverFix.Profiles.ps1')`
- [L3](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Core.ps1#L3) `Get-DriverFixHome`
- [L7](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Core.ps1#L7) `Get-DriverFixErrorDescription`
- [L12](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Core.ps1#L12) `ConvertTo-DriverFixDevice`
- [L21](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Core.ps1#L21) `Get-DriverFixSnapshot`
- [L27](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Core.ps1#L27) `Get-DriverFixCodeText`
- [L32](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Core.ps1#L32) `Get-DriverFixVisibleDevices`
- [L36](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Core.ps1#L36) `Get-DriverFixScanSummary`
- [L48](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Core.ps1#L48) `Get-DriverFixMachine`
- [L54](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Core.ps1#L54) `Compare-DriverFixSnapshot`
- [L64](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Core.ps1#L64) `Get-DriverFixCatalogLinks`
- [L94](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Core.ps1#L94) `Get-DriverFixPrinterVendors`
- [L107](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Core.ps1#L107) `Get-DriverFixUsbVid`
- [L114](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Core.ps1#L114) `Test-DriverFixPrinterDevice`
- [L123](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Core.ps1#L123) `Get-DriverFixPrinterVendor`
- [L131](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Core.ps1#L131) `Get-DriverFixPrinterModel`
- [L138](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Core.ps1#L138) `Get-DriverFixVendorLinks`
- [L148](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Core.ps1#L148) `Get-DriverFixDriverLinks`
- [L154](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Core.ps1#L154) `Test-DriverFixAllowedLink`
- [L163](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Core.ps1#L163) `Test-DriverFixHardwarePattern`
- [L166](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Core.ps1#L166) `Assert-DriverFixProperties`
- [L169](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Core.ps1#L169) `Assert-DriverFixPatterns`
- [L178](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Core.ps1#L178) `Assert-DriverFixProfile`
- [L204](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Core.ps1#L204) `Get-DriverFixProfiles`
- [L222](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Core.ps1#L222) `Test-DriverFixProfileMatch`
- [L232](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Core.ps1#L232) `Get-DriverFixStep`
- [L236](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Core.ps1#L236) `Get-DriverFixProfileText`

### [FixClone/DriverFix.Engine.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Engine.ps1) (256 dòng)

- [L2](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Engine.ps1#L2) `. (Join-Path $PSScriptRoot 'DriverFix.Core.ps1')`
- [L3](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Engine.ps1#L3) `Write-DriverFixLog`
- [L7](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Engine.ps1#L7) `Test-DriverFixAdmin`
- [L10](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Engine.ps1#L10) `Assert-DriverFixAdmin`
- [L14](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Engine.ps1#L14) `New-DriverFixSession`
- [L36](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Engine.ps1#L36) `Add-DriverFixAction`
- [L40](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Engine.ps1#L40) `Update-DriverFixSession`
- [L46](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Engine.ps1#L46) `ConvertTo-DriverFixNativeArgument`
- [L51](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Engine.ps1#L51) `Invoke-DriverFixNative`
- [L72](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Engine.ps1#L72) `Test-DriverFixCancelled`
- [L73](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Engine.ps1#L73) `Invoke-DriverFixRescan`
- [L80](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Engine.ps1#L80) `Get-DriverFixInfFiles`
- [L92](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Engine.ps1#L92) `Get-DriverFixInfIndex`
- [L102](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Engine.ps1#L102) `Test-DriverFixInfContainsId`
- [L107](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Engine.ps1#L107) `Get-DriverFixInfCandidate`
- [L118](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Engine.ps1#L118) `Invoke-DriverFixAddPackage`
- [L126](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Engine.ps1#L126) `Invoke-DriverFixInstallSource`
- [L159](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Engine.ps1#L159) `Invoke-DriverFixRepository`
- [L182](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Engine.ps1#L182) `Assert-DriverFixCurrentProfile`
- [L189](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Engine.ps1#L189) `Get-DriverFixDisableRule`
- [L194](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Engine.ps1#L194) `Invoke-DriverFixDisable`
- [L207](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Engine.ps1#L207) `Get-DriverFixPowerSpec`
- [L215](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Engine.ps1#L215) `Test-DriverFixWmiDeviceMatch`
- [L218](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Engine.ps1#L218) `Invoke-DriverFixPower`

### [FixClone/DriverFix.Profiles.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Profiles.ps1) (118 dòng)

- [L3](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Profiles.ps1#L3) `Get-DriverFixBuiltinProfileJson`

### [FixClone/DriverFix.Report.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Report.ps1) (37 dòng)

- [L1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Report.ps1#L1) `. (Join-Path $PSScriptRoot 'DriverFix.Core.ps1')`
- [L2](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Report.ps1#L2) `ConvertTo-DriverFixHtml`
- [L3](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Report.ps1#L3) `ConvertTo-DriverFixDeviceHtml`
- [L12](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Report.ps1#L12) `Export-DriverFixReport`

### [FixClone/DriverFix.SingPC.json](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.SingPC.json) (112 dòng)


### [FixClone/DriverFix.md](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.md) (90 dòng)


### [FixClone/DriverFix.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.ps1) (189 dòng)

- [L3](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.ps1#L3) `. (Join-Path $PSScriptRoot 'Load-Ui.ps1')`
- [L4](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.ps1#L4) `. (Join-Path $PSScriptRoot 'DriverFix.Engine.ps1')`
- [L5](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.ps1#L5) `. (Join-Path $PSScriptRoot 'DriverFix.Report.ps1')`
- [L14](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.ps1#L14) `Set-DriverFixStatus`
- [L15](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.ps1#L15) `Select-DriverFixFolder`
- [L16](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.ps1#L16) `Add-Type -AssemblyName System.Windows.Forms`
- [L20](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.ps1#L20) `Update-DriverFixLinks`
- [L36](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.ps1#L36) `Update-DriverFixSelection`
- [L44](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.ps1#L44) `Update-DriverFixView`
- [L62](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.ps1#L62) `Set-DriverFixBusy`
- [L69](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.ps1#L69) `Start-DriverFixOperation`
- [L79](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.ps1#L79) `. $engine`
- [L80](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.ps1#L80) `. $report`
- [L178](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.ps1#L178) `. (Join-Path (Split-Path -Parent $PSScriptRoot) 'App/Info.UI.ps1')`

### [FixClone/DriverFix.xml](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.xml) (33 dòng)


### [FixClone/Test-DriverFix.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/Test-DriverFix.ps1) (230 dòng)


### [FixClone/Test-DriverFixInventory.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/Test-DriverFixInventory.ps1) (64 dòng)


### [FixClone/Test-DriverFixWpf.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/Test-DriverFixWpf.ps1) (55 dòng)


## Dependency chung và điểm vào

- [App/Windows.Tools.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Windows.Tools.ps1) cung cấp logging và các thao tác máy in mà core gọi.
- [App/MainWindow.xml](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/MainWindow.xml#L74) và [App/TechMaster-Deploy.ps1]( https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/TechMaster-Deploy.ps1#L121) khai báo và bind điểm vào WPF.
- [FixClone/Load-Ui.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/Load-Ui.ps1) được entry Fix Driver nạp.
- [.github/workflows/windows-smoke.yml](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/.github/workflows/windows-smoke.yml#L50) khai báo CI kiểm thử.
