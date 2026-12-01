# LAN-01 / RV01-B00 — Inventory chi tiết

Các file dưới đây thuộc allowlist B00 tại SHA `47e60088296aad8634c5867e7dbd0b516169dad6`. Danh sách ghi các khai báo hàm, native interop và dependency nạp trực tiếp. Báo cáo chính mô tả dependency đến Windows và luồng gọi.


### [App/Chay-Tu-Mang.bat](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Chay-Tu-Mang.bat) (5 dòng) · blob `f1c279b44524edf6a859066ae067075e17253ec9`

- [L5](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Chay-Tu-Mang.bat#L5) `powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Network.Launch.ps1"`

### [App/DesktopIdentity.cs](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/DesktopIdentity.cs) (31 dòng) · blob `bb34f93c55a2f04be740191d3f4bc657db4e4642`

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

### [App/LanAccounts.Core.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Core.ps1) (167 dòng) · blob `ab8fd837c5fcd1ca0e755929ecd6f8dd56b73acf`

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

### [App/LanAccounts.Native.cs](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Native.cs) (141 dòng) · blob `c615c628cf7100848f2ec6a88693fc30adeda56d`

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

### [App/LanAccounts.UI.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.UI.ps1) (119 dòng) · blob `2c8f5c02801342c71dfd79bdd8fc7360e4b32eb1`

- [L1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.UI.ps1#L1) `Set-DeployLanAccountsView`
- [L15](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.UI.ps1#L15) `Get-DeployLanAccountRequests`
- [L30](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.UI.ps1#L30) `Clear-DeployLanPasswords`
- [L36](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.UI.ps1#L36) `Set-DeployLanAccountsBusy`
- [L40](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.UI.ps1#L40) `Start-DeployLanAccountsTask`
- [L59](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.UI.ps1#L59) `. $core`
- [L76](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.UI.ps1#L76) `New-DeployLanAccountsWindow`
- [L119](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.UI.ps1#L119) `Show-DeployLanAccounts`

### [App/LanAccountsWindow.xml](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccountsWindow.xml) (43 dòng) · blob `9a87df72fdfc28296f01b9a247e0d852f324b00a`


### [App/LanConnect.Core.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Core.ps1) (136 dòng) · blob `f7a8dc03823b877c378b76692769908638183449`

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

### [App/LanConnect.Native.cs](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Native.cs) (126 dòng) · blob `e99874be1280b8477873a0297ce1bb90d438c685`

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

### [App/LanConnect.UI.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.UI.ps1) (83 dòng) · blob `b38fbe09d2bd4c3e524bacf47bebc97a5e536601`

- [L1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.UI.ps1#L1) `Set-DeployConnectDrives`
- [L8](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.UI.ps1#L8) `Set-DeployConnectBusy`
- [L12](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.UI.ps1#L12) `Start-DeployConnectTask`
- [L33](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.UI.ps1#L33) `. $core`
- [L50](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.UI.ps1#L50) `New-DeployConnectWindow`
- [L83](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.UI.ps1#L83) `Show-DeployConnect`

### [App/LanConnectWindow.xml](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnectWindow.xml) (30 dòng) · blob `ad82b014ff8e703f7169b27e4b1d934b16d23f5e`


### [App/LanShare.Core.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShare.Core.ps1) (222 dòng) · blob `b31e40aa18d9d8be01f75d7e550d29f56b428489`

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

### [App/LanShare.UI.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShare.UI.ps1) (138 dòng) · blob `f1e128dd34ccf3e09ae0ec587b02a0cebbdd740d`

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

### [App/LanShareWindow.xml](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShareWindow.xml) (45 dòng) · blob `c7e99a48b53511804cff5a70400d8ed80b1001b1`


### [App/Network.Launch.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Network.Launch.ps1) (16 dòng) · blob `514025ef0ef035d45cab1c7188c09fd002c753ab`

- [L6](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Network.Launch.ps1#L6) `. (Join-Path $PSScriptRoot 'Network.Sync.ps1')`

### [App/Network.Sync.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Network.Sync.ps1) (233 dòng) · blob `6a892272b2adc016d2921d05dddd81b059218a60`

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

### [App/NetworkRun.Core.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/NetworkRun.Core.ps1) (139 dòng) · blob `87d457d6ef24a540062109d8806391d6cdd049fe`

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

### [App/NetworkRun.UI.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/NetworkRun.UI.ps1) (120 dòng) · blob `d024a4a959471d7f1dda62040e61cafe83cdd186`

- [L1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/NetworkRun.UI.ps1#L1) `Set-DeployNetworkRunView`
- [L31](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/NetworkRun.UI.ps1#L31) `Set-DeployNetworkRunBusy`
- [L37](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/NetworkRun.UI.ps1#L37) `Start-DeployNetworkRunTask`
- [L62](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/NetworkRun.UI.ps1#L62) `. $core`
- [L79](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/NetworkRun.UI.ps1#L79) `New-DeployNetworkRunWindow`
- [L120](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/NetworkRun.UI.ps1#L120) `Show-DeployNetworkRun`

### [App/NetworkRunWindow.xml](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/NetworkRunWindow.xml) (41 dòng) · blob `a59f3b83c4010e542366be43eb0ec4eb402db10a`


### [App/Pdf.Printer.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Pdf.Printer.ps1) (19 dòng) · blob `5665d3db6980c98f9ef283ce242daeb2469510a9`

- [L2](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Pdf.Printer.ps1#L2) `Get-DeployPdfPrinterInventory`
- [L8](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Pdf.Printer.ps1#L8) `Complete-DeployFoxitReader`

### [App/PrinterConnect.Core.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1) (611 dòng) · blob `39ae9ea03d5123f6c50ac054cb40ea345985fe37`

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

### [App/PrinterConnect.UI.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.UI.ps1) (160 dòng) · blob `e6227417cbb3333b40c6066da614f3df2826c54d`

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

### [App/PrinterConnectWindow.xml](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnectWindow.xml) (55 dòng) · blob `3f8e0440595e8458954b43d7acc86eb7a2171f3b`


### [App/Test-LanAccounts.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Test-LanAccounts.ps1) (109 dòng) · blob `5ede6c54f84167185a6ee3af84d3d09c9c7087c7`


### [App/Test-LanAccountsWpf.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Test-LanAccountsWpf.ps1) (63 dòng) · blob `a19a48950afbe081213db315277f0ee39d394250`


### [App/Test-LanConnect.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Test-LanConnect.ps1) (75 dòng) · blob `7bcb7f574a7704c2ac430fd75d4ac8f3ac06f4e8`


### [App/Test-LanShare.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Test-LanShare.ps1) (123 dòng) · blob `ac7634e76ff5f488d24c13d1495de80487987287`


### [App/Test-LanShareWpf.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Test-LanShareWpf.ps1) (139 dòng) · blob `dc3ffb81ddfc8bb8a3c7b164010650079b5ccd9d`


### [App/Test-NetworkRun.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Test-NetworkRun.ps1) (225 dòng) · blob `035f711008202a64bfc1330787581f2a7fce530b`


### [App/Test-PrinterConnect.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Test-PrinterConnect.ps1) (268 dòng) · blob `859ed14f32ed1332481d190078ee7cc9af44b84c`


### [App/Test-PrinterConnectWpf.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Test-PrinterConnectWpf.ps1) (145 dòng) · blob `9da3879035e247bc87769d5c3c2f1686a31c6523`


### [App/Test-WpfRuntime.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Test-WpfRuntime.ps1) (28 dòng) · blob `5941c059b1f937f1fde5890cb005db092f4794f5`


### [App/Wpf.Runtime.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Wpf.Runtime.ps1) (348 dòng) · blob `6703ea442f0d8ca6dfa6c6c8fb7e73fe8c84cf5b`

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

### [FixClone/DriverFix.Core.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Core.ps1) (242 dòng) · blob `ac03ffc49c9a54e9c2eed13934e336a4008813e5`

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

### [FixClone/DriverFix.Engine.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Engine.ps1) (256 dòng) · blob `b6f1398a2a090d621adb04529343f013c7acfe98`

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

### [FixClone/DriverFix.Profiles.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Profiles.ps1) (118 dòng) · blob `1ce24cb09c6618c5bd92ac173a5cb2ccd6567d10`

- [L3](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Profiles.ps1#L3) `Get-DriverFixBuiltinProfileJson`

### [FixClone/DriverFix.Report.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Report.ps1) (37 dòng) · blob `b8728ce4edcf5f41ca72ba608d14c6e9610c748f`

- [L1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Report.ps1#L1) `. (Join-Path $PSScriptRoot 'DriverFix.Core.ps1')`
- [L2](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Report.ps1#L2) `ConvertTo-DriverFixHtml`
- [L3](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Report.ps1#L3) `ConvertTo-DriverFixDeviceHtml`
- [L12](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Report.ps1#L12) `Export-DriverFixReport`

### [FixClone/DriverFix.SingPC.json](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.SingPC.json) (112 dòng) · blob `1f83eb10691ba37e628b9049910c3133315d0c11`


### [FixClone/DriverFix.md](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.md) (90 dòng) · blob `0267bdab889a17db8c345daa0c9faf452619b760`


### [FixClone/DriverFix.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.ps1) (189 dòng) · blob `c3d95d6a552d542be8c6aaf460dd084f54dfca3f`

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

### [FixClone/DriverFix.xml](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.xml) (33 dòng) · blob `0321780b127893222477883f6a8f190f565be619`


### [FixClone/Test-DriverFix.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/Test-DriverFix.ps1) (230 dòng) · blob `4be7a75c8900148675a65074735d793f2d03f4a6`


### [FixClone/Test-DriverFixInventory.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/Test-DriverFixInventory.ps1) (64 dòng) · blob `d5617c5016a26d2ad290323a04ddc7bd093add46`


### [FixClone/Test-DriverFixWpf.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/Test-DriverFixWpf.ps1) (55 dòng) · blob `0c73fa01ea949c7c8e7c83a72a13707b92eb1cbc`


## Dependency chung và điểm vào

- [App/Windows.Tools.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Windows.Tools.ps1) cung cấp logging và các thao tác máy in mà core gọi.
- [App/MainWindow.xml](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/MainWindow.xml#L74) và [App/TechMaster-Deploy.ps1]( https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/TechMaster-Deploy.ps1#L121) khai báo và bind điểm vào WPF.
- [FixClone/Load-Ui.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/Load-Ui.ps1) được entry Fix Driver nạp.
- [.github/workflows/windows-smoke.yml](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/.github/workflows/windows-smoke.yml#L50) khai báo CI kiểm thử.

## R1 — Bản đồ lời gọi dùng chung

Các dòng dưới đây thuộc commit baseline ở đầu tài liệu. Mã blob cạnh từng mục trong phần trên định danh nội dung tệp tại baseline. B06 phụ trách thay đổi cấu hình và dữ liệu ghi log, B07 phụ trách vòng đời UI/Worker. Các batch nghiệp vụ kiểm tra lời gọi trong luồng của mình.

| Caller và dòng | Callee và dòng | Batch |
|---|---|---|
| `LanAccounts.UI.ps1:62`, `LanShare.UI.ps1:84`, `LanConnect.UI.ps1:34`, `PrinterConnect.UI.ps1:82`, `NetworkRun.UI.ps1:65` | `App/Windows.Tools.ps1:2` — `Get-DeployWindowsToolsLog` cấp đường dẫn log | B02–B06 |
| `LanAccounts.Core.ps1:99,130,134,141`, `LanShare.Core.ps1:105,162,164,180,212`, `NetworkRun.Core.ps1:52,82,120,136` | `App/Windows.Tools.ps1:7` — `Write-DeployWindowsToolsLog` ghi sự kiện, dữ liệu và lỗi | B06 |
| `LanConnect.Core.ps1:100,103,108,114,122,133` | `App/Windows.Tools.ps1:7` — ghi UNC, server, user, kết quả và dấu vết mapping | B02, B06 |
| `PrinterConnect.Core.ps1:342,368,375,391,489,532,565–568,592,598` | `App/Windows.Tools.ps1:7` — ghi đích, driver/INF, trạng thái RPC, kết quả chẩn đoán và lỗi | B03–B06 |
| `FixClone/DriverFix.ps1:3` → `FixClone/Load-Ui.ps1:1–3` | Nạp `App/Wpf.Runtime.ps1`, thử `FixClone/App` trước, rồi `App` ở thư mục cha theo thứ tự ứng viên của loader | B05, B07 |
| `FixClone/DriverFix.ps1:69–110` | Tạo và đọc job qua `Start-DeployWork` (271), `New-DeployTimer` (264), `Receive-DeployWork` (292) trong `App/Wpf.Runtime.ps1`. Worker nạp Engine/Report; hủy qua marker ở UI dòng 183, đọc bởi `Test-DriverFixCancelled` tại `FixClone/DriverFix.Engine.ps1:72` | B05, B07 |
| `LanAccounts.UI.ps1:56,79,85`, `LanShare.UI.ps1:78,101,107`, `LanConnect.UI.ps1:30,57,63`, `PrinterConnect.UI.ps1:78,129,134`, `NetworkRun.UI.ps1:59,83,89` | `App/Wpf.Runtime.ps1:264,271,292` — dispatcher timer, khởi chạy và thu kết quả/dispose. Helper `Request-DeployWorkCancel` ở dòng 285 được gọi trong `App/Test-WpfRuntime.ps1:23` | B07 |
| `App/Wpf.Runtime.ps1:218–221` | `Import-DeployWindow` nạp và gọi `TechMaster.DesktopIdentity.Initialize` trước khi tạo cửa sổ | B07 |
| `FixClone/DriverFix.ps1:79–91` | `FixClone/DriverFix.Engine.ps1:3,14,51,73,126,159,194,218` — log, session, công cụ native và dispatch nghiệp vụ. `FixClone/DriverFix.Report.ps1:12` xuất báo cáo | B05–B07 |

`Windows.Tools.ps1` dùng chung với tác vụ Windows ngoài LAN. Phần R1 theo các caller LAN/Printer và các ranh giới log/identity của chúng. `App/Info.UI.ps1` do Fix Driver nạp ở dòng 178 thuộc cửa sổ thông tin, ghi nhận ở ranh giới UI B07. Workflow và entry point vẫn được lập chỉ mục để truy vết CI và route.

### Blob của dependency và điểm vào bổ sung

- App/Windows.Tools.ps1 · blob `81a2e3958f73df9f7553bfcea41b4894189e87ac`
- FixClone/Load-Ui.ps1 · blob `125367653b9fbe8581e6109eba03db18686bed6f`
- App/Info.UI.ps1 · blob `ba9094d3f3120d6614de49a3656470cc2ebb6882`
- App/MainWindow.xml · blob `8cba91c2f530ff6b109371ca1e87209266fc82ec`
- App/TechMaster-Deploy.ps1 · blob `f77567b23703be4e977a65b82673284b6ffe0759`
- .github/workflows/windows-smoke.yml · blob `326d382d07962641f8f773fc19272d61156b0d1d`

## R2 — Đối chiếu dependency cấp hàm

Baseline `47e60088296aad8634c5867e7dbd0b516169dad6`. Đã kiểm các điểm vào và cạnh bất thường trong luồng LAN, Printer, Fix Driver và WPF của B00 bằng mã nguồn tại baseline. Bảng dưới bổ sung cho sơ đồ R1. Cột cạnh ghi đường gọi và liên kết vị trí thực thi. Các giá trị blob ở bảng kế tiếp định danh cả hai đầu của từng cạnh.

| Cạnh và nhánh | Caller | Callee | Batch |
|---|---|---|---|
| Worker Printer Apply → dispatcher | [App/PrinterConnect.UI.ps1:84](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.UI.ps1#L84) | [App/PrinterConnect.Core.ps1:583](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L583) | B03/B04/B07 |
| Dispatcher Apply → Add-DeployIpPrinter | [App/PrinterConnect.Core.ps1:603](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L603) | [App/PrinterConnect.Core.ps1:482](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L482) | B03 |
| Dispatcher Apply → Connect-DeploySharedPrinter | [App/PrinterConnect.Core.ps1:604](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L604) | [App/PrinterConnect.Core.ps1:526](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L526) | B04 |
| Add-DeployIpPrinter → Complete-DeployPrinterSetup | [App/PrinterConnect.Core.ps1:516](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L516) | [App/PrinterConnect.Core.ps1:468](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L468) | B03 |
| Connect-DeploySharedPrinter → Complete-DeployPrinterSetup (A4=false) | [App/PrinterConnect.Core.ps1:576](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L576) | [App/PrinterConnect.Core.ps1:468](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L468) | B04 |
| Printer Core → import Defaults.Core | [App/PrinterConnect.Core.ps1:12](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L12) | [App/Defaults.Core.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Defaults.Core.ps1) | B03/B04/B06 |
| Complete-DeployPrinterSetup → Set-DeployPrinterDefaults | [App/PrinterConnect.Core.ps1:472](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L472) | [App/Defaults.Core.ps1:108](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Defaults.Core.ps1#L108) | B03/B04/B06 |
| Complete-DeployPrinterSetup → Invoke-DeployPrinterTestPage | [App/PrinterConnect.Core.ps1:477](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L477) | [App/PrinterConnect.Core.ps1:115](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L115) | B03/B04 |
| Defaults.Core → import Windows.Tools | [App/Defaults.Core.ps1:2](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Defaults.Core.ps1#L2) | [App/Windows.Tools.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Windows.Tools.ps1) | B06 |
| Set-DeployPrinterDefaults → Assert-DeployPrinterAdmin | [App/Defaults.Core.ps1:109](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Defaults.Core.ps1#L109) | [App/Defaults.Core.ps1:6](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Defaults.Core.ps1#L6) | B06 |
| Get/Set-DeployPrinterManagement → Open-DeployMenuRegistry (HKCU) | [App/Defaults.Core.ps1:13](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Defaults.Core.ps1#L13) | [App/Windows.Tools.ps1:44](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Windows.Tools.ps1#L44) | B06 |
| Set-DeployPrinterManagement → Open-DeployMenuRegistry (write) | [App/Defaults.Core.ps1:21](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Defaults.Core.ps1#L21) | [App/Windows.Tools.ps1:44](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Windows.Tools.ps1#L44) | B06 |
| Get-DeployDefaultPrinter → DefaultsNative.Printer → winspool | [App/Defaults.Core.ps1:10](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Defaults.Core.ps1#L10) | [App/Defaults.Native.cs:24](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Defaults.Native.cs#L24) | B03/B04/B06 |
| Set-DeployDefaultPrinterNative → DefaultsNative.SetPrinter → winspool | [App/Defaults.Core.ps1:11](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Defaults.Core.ps1#L11) | [App/Defaults.Native.cs:36](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Defaults.Native.cs#L36) | B03/B04/B06 |
| Initialize-DeployDefaultsNative → Add-Type Defaults.Native.cs | [App/Defaults.Core.ps1:4](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Defaults.Core.ps1#L4) | [App/Defaults.Native.cs](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Defaults.Native.cs) | B03/B04/B06 |
| Connect-DeploySharedPrinter → Assert-DeployConnectUser | [App/PrinterConnect.Core.ps1:529](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L529) | [App/LanConnect.Core.ps1:44](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Core.ps1#L44) | B02/B04 |
| Connect-DeploySharedPrinter → Save-DeployShareCredential | [App/PrinterConnect.Core.ps1:539](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L539) | [App/LanConnect.Core.ps1:9](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Core.ps1#L9) | B02/B04/B06 |
| Connect-DeploySharedPrinter → Get-DeployShareCredentialUser | [App/PrinterConnect.Core.ps1:540](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L540) | [App/LanConnect.Core.ps1:10](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Core.ps1#L10) | B02/B04/B06 |
| Get-DeploySharePrinterDiagnosis → Open-DeployServerSession | [App/PrinterConnect.Core.ps1:442](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L442) | [App/PrinterConnect.Core.ps1:73](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L73) | B02/B04 |
| Get-DeploySharePrinterDiagnosis finally → Close-DeployServerSession, lỗi cleanup bị bỏ qua | [App/PrinterConnect.Core.ps1:451](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L451) | [App/PrinterConnect.Core.ps1:77](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L77) | B02/B04 |
| NetworkRun.Core → import LanShare.Core | [App/NetworkRun.Core.ps1:5](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/NetworkRun.Core.ps1#L5) | [App/LanShare.Core.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShare.Core.ps1) | B02/B06 |
| LanShare.Core → import LanAccounts.Core | [App/LanShare.Core.ps1:4](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShare.Core.ps1#L4) | [App/LanAccounts.Core.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Core.ps1) | B02/B06 |
| LanAccounts.Core → import Windows.Tools | [App/LanAccounts.Core.ps1:5](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Core.ps1#L5) | [App/Windows.Tools.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Windows.Tools.ps1) | B06 |
| LanConnect.Core → import Windows.Tools | [App/LanConnect.Core.ps1:4](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Core.ps1#L4) | [App/Windows.Tools.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Windows.Tools.ps1) | B02/B06 |
| PrinterConnect.Core → import Windows.Tools | [App/PrinterConnect.Core.ps1:10](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L10) | [App/Windows.Tools.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Windows.Tools.ps1) | B03/B04/B06 |
| PrinterConnect.Core → import LanConnect.Core | [App/PrinterConnect.Core.ps1:11](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L11) | [App/LanConnect.Core.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Core.ps1) | B02/B04 |
| Confirm-Box → New-DeployConfirmWindow | [App/Wpf.Runtime.ps1:322](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Wpf.Runtime.ps1#L322) | [App/Wpf.Runtime.ps1:303](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Wpf.Runtime.ps1#L303) | B06/B07 |
| New-DeployConfirmWindow → ConfirmWindow.xml | [App/Wpf.Runtime.ps1:304](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Wpf.Runtime.ps1#L304) | [App/ConfirmWindow.xml](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/ConfirmWindow.xml) | B06/B07 |
| Start-DriverFixOperation catch → Write-DriverFixLog (operation-failed) | [FixClone/DriverFix.ps1:95](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.ps1#L95) | [FixClone/DriverFix.Engine.ps1:3](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Engine.ps1#L3) | B05/B07 |
| Start-DriverFixOperation catch → Write-DriverFixLog (scan-failed) | [FixClone/DriverFix.ps1:97](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.ps1#L97) | [FixClone/DriverFix.Engine.ps1:3](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Engine.ps1#L3) | B05/B07 |
| Invoke-DriverFixNative catch → Write-DriverFixLog (native-failed) | [FixClone/DriverFix.Engine.ps1:69](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Engine.ps1#L69) | [FixClone/DriverFix.Engine.ps1:3](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Engine.ps1#L3) | B05/B07 |
| Worker → Get-DeployWindowsToolsLog | [App/LanAccounts.UI.ps1:62](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.UI.ps1#L62) | [App/Windows.Tools.ps1:2](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Windows.Tools.ps1#L2) | B02/B06/B07 |
| Worker catch → Write-DeployWindowsToolsLog | [App/LanAccounts.UI.ps1:64](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.UI.ps1#L64) | [App/Windows.Tools.ps1:7](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Windows.Tools.ps1#L7) | B02/B06/B07 |
| Dispatcher polling → Receive-DeployWork | [App/LanAccounts.UI.ps1:85](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.UI.ps1#L85) | [App/Wpf.Runtime.ps1:292](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Wpf.Runtime.ps1#L292) | B07 |
| Worker → Get-DeployWindowsToolsLog | [App/LanShare.UI.ps1:84](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShare.UI.ps1#L84) | [App/Windows.Tools.ps1:2](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Windows.Tools.ps1#L2) | B02/B06/B07 |
| Worker catch → Write-DeployWindowsToolsLog | [App/LanShare.UI.ps1:86](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShare.UI.ps1#L86) | [App/Windows.Tools.ps1:7](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Windows.Tools.ps1#L7) | B02/B06/B07 |
| Dispatcher polling → Receive-DeployWork | [App/LanShare.UI.ps1:107](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShare.UI.ps1#L107) | [App/Wpf.Runtime.ps1:292](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Wpf.Runtime.ps1#L292) | B07 |
| Worker → Get-DeployWindowsToolsLog | [App/LanConnect.UI.ps1:34](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.UI.ps1#L34) | [App/Windows.Tools.ps1:2](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Windows.Tools.ps1#L2) | B02/B06/B07 |
| Worker catch → Write-DeployWindowsToolsLog | [App/LanConnect.UI.ps1:40](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.UI.ps1#L40) | [App/Windows.Tools.ps1:7](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Windows.Tools.ps1#L7) | B02/B06/B07 |
| Dispatcher polling → Receive-DeployWork | [App/LanConnect.UI.ps1:63](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.UI.ps1#L63) | [App/Wpf.Runtime.ps1:292](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Wpf.Runtime.ps1#L292) | B07 |
| Worker → Get-DeployWindowsToolsLog | [App/NetworkRun.UI.ps1:65](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/NetworkRun.UI.ps1#L65) | [App/Windows.Tools.ps1:2](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Windows.Tools.ps1#L2) | B02/B06/B07 |
| Worker catch → Write-DeployWindowsToolsLog | [App/NetworkRun.UI.ps1:69](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/NetworkRun.UI.ps1#L69) | [App/Windows.Tools.ps1:7](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Windows.Tools.ps1#L7) | B02/B06/B07 |
| Dispatcher polling → Receive-DeployWork | [App/NetworkRun.UI.ps1:89](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/NetworkRun.UI.ps1#L89) | [App/Wpf.Runtime.ps1:292](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Wpf.Runtime.ps1#L292) | B07 |
| Worker → Get-DeployWindowsToolsLog | [App/PrinterConnect.UI.ps1:82](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.UI.ps1#L82) | [App/Windows.Tools.ps1:2](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Windows.Tools.ps1#L2) | B03/B04/B06/B07 |
| Worker catch → Write-DeployWindowsToolsLog | [App/PrinterConnect.UI.ps1:87](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.UI.ps1#L87) | [App/Windows.Tools.ps1:7](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Windows.Tools.ps1#L7) | B03/B04/B06/B07 |
| Dispatcher polling → Receive-DeployWork | [App/PrinterConnect.UI.ps1:134](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.UI.ps1#L134) | [App/Wpf.Runtime.ps1:292](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Wpf.Runtime.ps1#L292) | B07 |
| Core → Write-DeployWindowsToolsLog (114, 119, 122, 125, 131, 137, 143, 147) | [App/Defaults.Core.ps1:114](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Defaults.Core.ps1#L114) | [App/Windows.Tools.ps1:7](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Windows.Tools.ps1#L7) | B03/B04/B06 |
| Core → Write-DeployWindowsToolsLog (99, 105, 110, 130, 134, 141) | [App/LanAccounts.Core.ps1:99](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Core.ps1#L99) | [App/Windows.Tools.ps1:7](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Windows.Tools.ps1#L7) | B02/B06 |
| Core → Write-DeployWindowsToolsLog (100, 103, 108, 114, 122, 133) | [App/LanConnect.Core.ps1:100](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Core.ps1#L100) | [App/Windows.Tools.ps1:7](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Windows.Tools.ps1#L7) | B02/B06 |
| Core → Write-DeployWindowsToolsLog (105, 106, 162, 164, 172, 180, 194, 212) | [App/LanShare.Core.ps1:105](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShare.Core.ps1#L105) | [App/Windows.Tools.ps1:7](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Windows.Tools.ps1#L7) | B02/B06 |
| Core → Write-DeployWindowsToolsLog (52, 82, 87, 92, 96, 110, 120, 136) | [App/NetworkRun.Core.ps1:52](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/NetworkRun.Core.ps1#L52) | [App/Windows.Tools.ps1:7](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Windows.Tools.ps1#L7) | B02/B06 |
| Core → Write-DeployWindowsToolsLog (335, 342, 344, 348, 368, 375, 391, 394, 477, 489, 492, 503, 513, 532, 537, 547, 566, 571, 592, 598) | [App/PrinterConnect.Core.ps1:335](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1#L335) | [App/Windows.Tools.ps1:7](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Windows.Tools.ps1#L7) | B03/B04/B06 |

| Tệp đối chiếu | Blob baseline |
|---|---|
| [App/ConfirmWindow.xml](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/ConfirmWindow.xml) | `600e1dd5dbca9e40b92ee06382e89af5f19381f6` |
| [App/Defaults.Core.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Defaults.Core.ps1) | `416d9bbe23ca9bd2614e3e2f4d63f729acd211ff` |
| [App/Defaults.Native.cs](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Defaults.Native.cs) | `632904a5c1700924d9b4361bc62979381adf0139` |
| [App/LanAccounts.Core.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.Core.ps1) | `ab8fd837c5fcd1ca0e755929ecd6f8dd56b73acf` |
| [App/LanAccounts.UI.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.UI.ps1) | `2c8f5c02801342c71dfd79bdd8fc7360e4b32eb1` |
| [App/LanConnect.Core.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.Core.ps1) | `f7a8dc03823b877c378b76692769908638183449` |
| [App/LanConnect.UI.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.UI.ps1) | `b38fbe09d2bd4c3e524bacf47bebc97a5e536601` |
| [App/LanShare.Core.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShare.Core.ps1) | `b31e40aa18d9d8be01f75d7e550d29f56b428489` |
| [App/LanShare.UI.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShare.UI.ps1) | `f1e128dd34ccf3e09ae0ec587b02a0cebbdd740d` |
| [App/NetworkRun.Core.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/NetworkRun.Core.ps1) | `87d457d6ef24a540062109d8806391d6cdd049fe` |
| [App/NetworkRun.UI.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/NetworkRun.UI.ps1) | `d024a4a959471d7f1dda62040e61cafe83cdd186` |
| [App/PrinterConnect.Core.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.Core.ps1) | `39ae9ea03d5123f6c50ac054cb40ea345985fe37` |
| [App/PrinterConnect.UI.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.UI.ps1) | `e6227417cbb3333b40c6066da614f3df2826c54d` |
| [App/Windows.Tools.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Windows.Tools.ps1) | `81a2e3958f73df9f7553bfcea41b4894189e87ac` |
| [App/Wpf.Runtime.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/Wpf.Runtime.ps1) | `6703ea442f0d8ca6dfa6c6c8fb7e73fe8c84cf5b` |
| [FixClone/DriverFix.Engine.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.Engine.ps1) | `b6f1398a2a090d621adb04529343f013c7acfe98` |
| [FixClone/DriverFix.ps1](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/FixClone/DriverFix.ps1) | `c3d95d6a552d542be8c6aaf460dd084f54dfca3f` |

- Đã lần cả năm worker qua tạo log, dispatch, nhánh lỗi trong worker và thu kết quả. Lỗi trước khi gọi Core, chẳng hạn lỗi nạp tệp hoặc chuẩn bị đường dẫn log, có thể đi qua lỗi pipeline và UI thay vì sự kiện `failed` của Core. Các handler đóng cửa sổ kiểm tra job tại [App/LanAccounts.UI.ps1:114](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanAccounts.UI.ps1#L114), [App/LanShare.UI.ps1:133](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanShare.UI.ps1#L133), [App/LanConnect.UI.ps1:78](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/LanConnect.UI.ps1#L78), [App/NetworkRun.UI.ps1:115](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/NetworkRun.UI.ps1#L115), [App/PrinterConnect.UI.ps1:155](https://github.com/dangvien-dev/TechMaster-Deploy/blob/47e60088296aad8634c5867e7dbd0b516169dad6/App/PrinterConnect.UI.ps1#L155). Fix Driver dùng sink riêng, marker hủy và chặn đóng khi còn job.
- `LanConnect.Core.ps1:5–12` nạp `LanConnect.Native.cs` để đọc/ghi credential. Printer dùng native đó qua cả helper Core và các wrapper phiên tại `PrinterConnect.Core.ps1:68–79`. Các action dọn máy in trong Defaults đi từ entry riêng, ngoài nhánh Printer Apply đã audit.
- Các logger được rà theo call site. `Get-DeployWindowsToolsLog` tạo thư mục và cấp đường dẫn. `Write-DeployWindowsToolsLog` append JSONL gồm Time, Event và Data. Nhánh Printer dùng chung LogPath qua Core, Defaults Core và worker catch. Nội dung kiểm tra là tên trường và trình tự, không đưa log máy khách vào hồ sơ.
