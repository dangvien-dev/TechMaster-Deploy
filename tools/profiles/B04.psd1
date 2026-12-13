# FOUNDER-TEST-01 pilot profile: B04 Shared Printer (Issue #77, PR #78), Architect R1 target.
# Data only. Steps map PR #78 "Founder Windows verification at cca5c34":
#   Block A (read-only test suites + index)  -> A1..A5 Script steps, run by the runner.
#   Step 2 R1-01 ownership block (inline)    -> R1-01 Manual/DEFERRED: it is a PowerShell block in the
#                                              PR #78 description, not a tracked repository entry point.
#   Step 3 saved Guest (optional)            -> R1-03 Manual/NOT RUN, optional.
#   Real printer / device scenarios          -> HW Manual/DEFERRED until actually run on hardware.
# Product code under test was verified live on 11/12/2026: PR #78 head 7b02b839 differs from
# cca5c345 only in _architect/TechMaster-Deploy-Handoff.md.
@{
    SchemaVersion = 1
    WorkItem = 'B04'
    Title = 'B04 Shared Printer (Issue #77, PR #78) - Architect R1 verification at cca5c34'
    Reference = 'https://github.com/dangvien-dev/TechMaster-Deploy/pull/78'
    RepositoryIdentity = 'dangvien-dev/TechMaster-Deploy'
    RequiredFiles = @('CLAUDE.md', 'App/PrinterConnect.Core.ps1', 'App/LanConnect.Native.cs', 'App/Test-PrinterConnect.ps1', 'App/Build-UpdateIndex.ps1')
    RequireCleanTree = $true
    ProductCodeSha = 'cca5c34541ce33d1f5a1bcae24c53412cd6421e2'
    ProductPaths = @('App/PrinterConnect.Core.ps1', 'App/LanConnect.Native.cs', 'App/Test-PrinterConnect.ps1', 'update-source.json')
    Steps = @(
        @{
            Id = 'A1-ENCODING'; Title = 'Encoding rules for all tracked .ps1 files (PR #78 Block A)'
            Kind = 'Script'; Mode = 'ReadOnly'; Elevation = 'NonAdmin'; Required = $true; Layer = 'STATIC_SOURCE'
            Script = 'App/Test-Encoding.ps1'; Sta = $true
        }
        @{
            Id = 'A2-PRINTERCONNECT'; Title = 'B04 + R1 failure-injection unit tests (PR #78 Block A)'
            Kind = 'Script'; Mode = 'ReadOnly'; Elevation = 'NonAdmin'; Required = $true; Layer = 'MOCK/UNIT'
            Script = 'App/Test-PrinterConnect.ps1'; Sta = $true
        }
        @{
            Id = 'A3-PRINTERCONNECT-WPF'; Title = 'Printer Connect window XAML/WPF checks (PR #78 Block A)'
            Kind = 'Script'; Mode = 'ReadOnly'; Elevation = 'NonAdmin'; Required = $true; Layer = 'MOCK/UNIT'
            Script = 'App/Test-PrinterConnectWpf.ps1'; Sta = $true
        }
        @{
            Id = 'A4-LANCONNECT'; Title = 'LAN Connect regression tests for LanConnect.Native.cs callers (PR #78 Block A)'
            Kind = 'Script'; Mode = 'ReadOnly'; Elevation = 'NonAdmin'; Required = $true; Layer = 'MOCK/UNIT'
            Script = 'App/Test-LanConnect.ps1'; Sta = $true
        }
        @{
            Id = 'A5-UPDATE-INDEX'; Title = 'update-source.json matches the source tree (PR #78 Block A)'
            Kind = 'Script'; Mode = 'ReadOnly'; Elevation = 'Any'; Required = $true; Layer = 'STATIC_SOURCE'
            Script = 'App/Build-UpdateIndex.ps1'; Arguments = @('-Check')
        }
        @{
            Id = 'R1-01-OWNERSHIP'; Title = 'IPC$ session ownership (c) no prior, (a) pre-existing idle, (b) pre-existing in use'
            Kind = 'Manual'; Mode = 'Mutating'; Elevation = 'Admin'; Required = $true; Layer = 'WINDOWS_VM'
            Impact = 'Creates and removes test-only net use connections to B04-SERVER (IPC$ and print$); Founder types the password at the net use prompt.'
            Disposition = 'DEFERRED'; Owner = 'Founder'
            Reason = 'approved procedure is the inline R1-01 block in the PR #78 description, not a tracked repository script; run that block separately on Win11-Test as Administrator'
            Reference = 'https://github.com/dangvien-dev/TechMaster-Deploy/pull/78 (Founder Windows verification, Step 2)'
            Environment = 'Win11-Test VM elevated + B04-SERVER (445 open, share B04Test, account print)'
        }
        @{
            Id = 'R1-03-SAVED-GUEST'; Title = 'Saved Guest account is rejected before any query, save or connect'
            Kind = 'Manual'; Mode = 'Mutating'; Elevation = 'Any'; Required = $false; Layer = 'WINDOWS_VM'
            Impact = 'Would require creating a saved Guest credential on purpose.'
            Disposition = 'NOT RUN'; Owner = 'Founder'
            Reason = 'PR #78 Step 3 is optional and covered by unit tests (A2); creating a saved Guest credential is not requested'
            Reference = 'https://github.com/dangvien-dev/TechMaster-Deploy/pull/78 (Founder Windows verification, Step 3)'
        }
        @{
            Id = 'HW-REAL-PRINTER'; Title = 'Real shared printer at cca5c34 (Canon LBP2900 / Toshiba): connect, diagnose, stage logging'
            Kind = 'Manual'; Mode = 'Mutating'; Elevation = 'Admin'; Required = $true; Layer = 'REAL_MACHINE'
            Impact = 'Adds a shared printer connection and may save a Windows credential on a real machine.'
            Disposition = 'DEFERRED'; Owner = 'Founder'
            Reason = 'real printer hardware is not part of the VM pilot; previous hardware evidence is at 3595b73, not cca5c34'
            Reference = 'https://github.com/dangvien-dev/TechMaster-Deploy/pull/78 (Evidence: Real hardware)'
            Environment = 'Real Windows client + real shared printer server'
        }
    )
}
