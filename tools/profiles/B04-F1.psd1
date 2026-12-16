# FOUNDER-TEST-01 profile: B04-F1 (Issue #88, PR #89) Windows field validation of the IPC$ session gate. Data only.
# Run from an ELEVATED Windows PowerShell 5.1 (the field steps need Administrator):
#   & <runner checkout>\tools\Founder-Test.ps1 -WorkItem B04-F1 -RepoRoot <clone under test> -AllowMutating
# Layer of every field step: REAL_MACHINE (or WINDOWS_VM if run on a VM). A step that cannot isolate its measurement, whose
# baseline is not clean or whose ownership is ambiguous exits 3 = INCONCLUSIVE. The runner compares one expected exit code, so it
# lists exit 3 as FAIL; the step log's last line 'RESULT <case>: INCONCLUSIVE (exit 3)' is the classification (never PASS, not a product FAIL).
# Steps already proven at the exact head by CI (Test-PrinterConnect / Test-LanConnect / Test-PrinterConnectWpf) are not repeated here.
# Inputs are read from B04F1_SERVER, B04F1_PRINTER_SHARE, B04F1_PRINT_ACCOUNT, B04F1_DATA_SHARE, B04F1_SHARE_ACCOUNT or prompted;
# passwords are prompted as SecureString per step and are never logged.
@{
    SchemaVersion = 1
    WorkItem = 'B04-F1'
    Title = 'B04-F1 IPC$ session gate - Windows field validation (Issue #88, PR #89)'
    Reference = 'https://github.com/dangvien-dev/TechMaster-Deploy/pull/89'
    RepositoryIdentity = 'dangvien-dev/TechMaster-Deploy'
    RequiredFiles = @('CLAUDE.md', 'App/PrinterConnect.Core.ps1', 'App/LanConnect.Native.cs', 'tools/B04-F1-Field.ps1')
    RequireCleanTree = $true
    ProductCodeSha = '0126ada0b5ff94a5e164c95fddab986113ee460c'
    ProductPaths = @('App/PrinterConnect.Core.ps1', 'App/LanConnect.Native.cs', 'App/Test-PrinterConnect.ps1', 'update-source.json')
    Steps = @(
        @{
            Id = 'F0-PREFLIGHT'; Title = 'Elevation, port 445, clean baseline of connections to the target server, NetUseEnum readable'
            Kind = 'Script'; Mode = 'ReadOnly'; Elevation = 'Admin'; Required = $true; Layer = 'REAL_MACHINE'
            Script = 'tools/B04-F1-Field.ps1'; Arguments = @('-Case', 'Preflight'); Interactive = $true
        }
        @{
            Id = 'F1-PRESENT-QUERY'; Title = 'Present: remote-printer query alone, isolated IPC$ UseCount before/after, then Diagnose (AC03/AC04, Founder item 1)'
            Kind = 'Script'; Mode = 'Mutating'; Elevation = 'Admin'; Required = $true; Layer = 'REAL_MACHINE'
            Script = 'tools/B04-F1-Field.ps1'; Arguments = @('-Case', 'C1'); Interactive = $true
            Impact = 'Creates one test-only IPC$ connection to the target server with the printer account, reads the server, then closes only that connection (non-forced). No credential, driver or printer change.'
        }
        @{
            Id = 'F2-PRESENT-APPLY'; Title = 'Present: Apply (typed and saved-password paths) stops before credential write, driver and Add-Printer (Founder item 2)'
            Kind = 'Script'; Mode = 'Mutating'; Elevation = 'Admin'; Required = $true; Layer = 'REAL_MACHINE'
            Script = 'tools/B04-F1-Field.ps1'; Arguments = @('-Case', 'C2'); Interactive = $true
            Impact = 'Creates one test-only IPC$ connection, runs Apply twice against it (side effects are replaced by throwing recorders), closes only that connection (non-forced).'
        }
        @{
            Id = 'F3-MAPPED-DRIVE-OPEN-FILE'; Title = 'Present + mapped drive + open file: Diagnose and Apply leave session, drive and handle usable (Founder item 3)'
            Kind = 'Script'; Mode = 'Mutating'; Elevation = 'Admin'; Required = $true; Layer = 'REAL_MACHINE'
            Script = 'tools/B04-F1-Field.ps1'; Arguments = @('-Case', 'C3'); Interactive = $true
            Impact = 'Creates test-only IPC$ and data-share connections, one mapped drive letter and one open file handle (a temporary file only if the share has none), then removes only what it created (non-forced).'
        }
        @{
            Id = 'F4-CASE-D-1219'; Title = 'Case D: other share on the same server with another account, IPC$ Absent -> raw 1219 and same-server-conflict message (Founder item 4)'
            Kind = 'Script'; Mode = 'Mutating'; Elevation = 'Admin'; Required = $true; Layer = 'REAL_MACHINE'
            Script = 'tools/B04-F1-Field.ps1'; Arguments = @('-Case', 'C4'); Interactive = $true
            Impact = 'Creates a test-only connection to a data share with the second account, a mapped drive and an open handle, runs one Apply with the printer account, removes only what it created (non-forced).'
        }
        @{
            Id = 'F5-ABSENT-AUTH-CLEANUP'; Title = 'Absent: typed-credential authentication and ONE non-forced cleanup, 0/2250/2401/2404 semantics; 2401/2404 are terminal (Founder item 5, partial: full Apply is F5-FULL-APPLY-ABSENT, DEFERRED)'
            Kind = 'Script'; Mode = 'Mutating'; Elevation = 'Admin'; Required = $true; Layer = 'REAL_MACHINE'
            Script = 'tools/B04-F1-Field.ps1'; Arguments = @('-Case', 'C5'); Interactive = $true
            Impact = 'Opens and closes a test IPC$ session twice with the printer account (logon test, then Diagnose). No Credential Manager write, no driver, no printer.'
        }
        @{
            Id = 'F5-FULL-APPLY-ABSENT'; Title = 'Absent: full Apply on a real machine (credential write, driver, Add-Printer) - NOT RUN / DEFERRED for this phase'
            Kind = 'Manual'; Mode = 'Mutating'; Elevation = 'Admin'; Required = $true; Layer = 'REAL_MACHINE'
            Impact = 'Would write or replace a Credential Manager entry and add a printer connection on the machine; the harness refuses those calls by design.'
            Disposition = 'DEFERRED'; Owner = 'Founder'
            Reason = 'not part of this field-test phase; full Absent validation is NOT claimed complete. F5-ABSENT-AUTH-CLEANUP proves only the Absent authentication and cleanup contract.'
            Reference = 'https://github.com/dangvien-dev/TechMaster-Deploy/pull/89#issuecomment-7701225902 (item 5)'
        }
        @{
            Id = 'F6-UNKNOWN'; Title = 'Unknown: pre-check failure forces no add/open/close/query/credential write/driver/Add-Printer; ownership code captured (Founder item 6)'
            Kind = 'Manual'; Mode = 'Mutating'; Elevation = 'Admin'; Required = $true; Layer = 'REAL_MACHINE'
            Impact = 'Would require making NetUseEnum fail, which needs the Windows Workstation (LanmanWorkstation) service stopped: that breaks every network connection on the machine.'
            Disposition = 'NOT RUN'; Owner = 'Founder'
            Reason = 'NOT RUN, environment limitation: no safe way to reproduce a real NetUseEnum failure; the LanmanWorkstation (Workstation) service is NOT stopped. The Unknown branch is proven by mock/CI only until a safe method exists.'
            Reference = 'https://github.com/dangvien-dev/TechMaster-Deploy/pull/89#issuecomment-7701225902 (item 6)'
        }
        @{
            Id = 'F7-APPLY-RETRY-PRESENT'; Title = 'Apply retry while IPC$ stays Present: still blocked, session never closed, UseCount constant (Founder item 7)'
            Kind = 'Script'; Mode = 'Mutating'; Elevation = 'Admin'; Required = $true; Layer = 'REAL_MACHINE'
            Script = 'tools/B04-F1-Field.ps1'; Arguments = @('-Case', 'C7'); Interactive = $true
            Impact = 'Creates one test-only IPC$ connection, runs Apply three rounds (typed + saved path each), closes only that connection (non-forced).'
        }
    )
}
