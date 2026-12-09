# All mutations/CIM/native commands are mocked. No driver installation on the test host.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'DriverFix.Engine.ps1')
. (Join-Path $PSScriptRoot 'DriverFix.Report.ps1')
$checks=0
function Assert($Condition,[string]$Message){if(-not $Condition){throw "FAIL: $Message"};$script:checks++}
function Throws([scriptblock]$Code,[string]$Message){$caught=$false;try{& $Code}catch{$caught=$true};Assert $caught $Message}
function Device([string]$Instance,[string[]]$Ids,[int]$Code=28,[string]$Name='Test device'){
    [pscustomobject]@{Name=$Name;InstanceId=$Instance;HardwareIds=$Ids;ErrorCode=$Code;Description=(Get-DriverFixErrorDescription $Code);Service='test';PnpClass='MEDIA'}
}
function Snapshot([object[]]$Devices){[pscustomobject]@{Time='2026-11-20T10:00:00Z';All=$Devices;Problems=@($Devices|Where-Object ErrorCode -ne 0)}}
$root=Join-Path ([IO.Path]::GetTempPath()) ('tm-driver-tests-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $root|Out-Null
try{
    $pci=@(Get-DriverFixCatalogLinks @('PCI\VEN_8086&DEV_51C8&SUBSYS_72708086&REV_01'))
    Assert ($pci.Count -eq 2 -and $pci[0].Query -ceq 'VEN_8086&DEV_51C8') 'PCI query drops OEM SUBSYS and revision'
    Assert ($pci[0].Url -match 'VEN_8086%26DEV_51C8$' -and $pci[0].Url -notmatch '&DEV') 'Ampersands are URL encoded'
    $acpi=@(Get-DriverFixCatalogLinks @('ACPI\INTC1055\2&DABA3FF&0'))
    Assert ($acpi.Count -eq 2 -and $acpi[0].Query -ceq 'INTC1055') 'ACPI query uses actual ACPI ID'
    $audioId='INTELAUDIO\CTLR_DEV_51C8&LINKTYPE_06&DEVTYPE_06&VEN_8086&DEV_AE50&SUBSYS_72708086'
    $audio=@(Get-DriverFixCatalogLinks @($audioId))
    Assert ($audio.Count -eq 3 -and $audio[0].Query -ceq 'CTLR_DEV_51C8&LINKTYPE_06' -and $audio[2].Query -ceq 'DEV_AE50') 'Audio queries separate controller+linktype and endpoint'
    Assert (-not @($audio|Where-Object Query -eq 'DEV_51C8').Count) 'Controller DEV is never mistaken for the endpoint'
    $dsp=@(Get-DriverFixCatalogLinks @('INTELAUDIO\DSP_CTLR_DEV_51C8&VEN_8086&DEV_0222'))
    Assert ($dsp[0].Query -ceq 'VEN_8086&DEV_0222') 'DSP OED endpoint gets its own Catalog query'
    $usb=@(Get-DriverFixCatalogLinks @('USB\VID_1234&PID_5678&REV_0100','USB\VID_1234&PID_5678'))
    Assert ($usb.Count -eq 2 -and $usb[0].Query -ceq 'VID_1234&PID_5678') 'USB pairs VID/PID and deduplicates fallback IDs'
    $hda=@(Get-DriverFixCatalogLinks @('HDAUDIO\FUNC_01&VEN_10EC&DEV_0256&SUBSYS_12345678&REV_1000'))
    Assert ($hda[0].Query -ceq 'VEN_10EC&DEV_0256') 'Generic HDAUDIO codecs use their own vendor/device pair'
    $acpiVen=@(Get-DriverFixCatalogLinks @('ACPI\VEN_INTC&DEV_1055'))
    Assert ($acpiVen[0].Query -ceq 'INTC1055') 'ACPI VEN/DEV form normalizes to the searchable ACPI token'
    $otherLink=@(Get-DriverFixCatalogLinks @('ROOT\SOMEDEVICE\0000'))
    Assert ($otherLink[0].Query -ceq 'ROOT\SOMEDEVICE') 'Unknown device classes retain the hardware token in generic fallback'
    Assert ($otherLink[0].Kind -ceq 'Catalog' -and $otherLink[0].Label -ceq $otherLink[0].Query) 'Catalog links carry Kind and a display Label'
    # Máy in / MFP: Catalog theo VID/PID thường trống → mở trang hãng (ca thực tế Canon MF240 Code 28, không có class).
    function UsbDevice([string]$Name,[string[]]$Ids,[string]$Class='',[string[]]$Compat=@()){[pscustomobject]@{Name=$Name;InstanceId=($Ids[-1]+'\6&34C0488&0&0000');HardwareIds=$Ids;CompatibleIds=$Compat;ErrorCode=28;PnpClass=$Class;Service=''}}
    $canon=UsbDevice 'MF240 Series UFRII LT' @('USB\VID_04A9&PID_27D2&REV_0100&MI_00','USB\VID_04A9&PID_27D2&MI_00')
    Assert ((Get-DriverFixUsbVid $canon) -ceq '04A9') 'USB VID is read from the first USB hardware ID'
    Assert ((Get-DriverFixPrinterVendor $canon).Name -ceq 'Canon') 'Canon MF240 with no class and VID/PID-only IDs is recognised as a printer by model name'
    $canonLinks=@(Get-DriverFixDriverLinks $canon)
    Assert ($canonLinks.Count -eq 2 -and -not @($canonLinks|Where-Object Kind -ne 'Vendor').Count -and -not @($canonLinks|Where-Object Url -match 'catalog\.update').Count) 'Printer devices get maker links instead of VID/PID Catalog links'
    Assert ($canonLinks[0].Url -match '^https://www\.google\.com/search\?hl=vi&q=Canon%20MF240%20Series%20UFRII%20LT%20driver%20site%3Avn\.canon$' -and $canonLinks[0].Query -ceq 'Canon MF240 Series UFRII LT driver site:vn.canon') 'Maker search is the model name restricted to the maker site, URL encoded'
    Assert ($canonLinks[1].Url -ceq 'https://vn.canon/vi/support' -and (Test-DriverFixAllowedLink $canonLinks[0].Url) -and (Test-DriverFixAllowedLink $canonLinks[1].Url)) 'Maker links are on the allowed-link list'
    $hpLaser=UsbDevice 'HP LaserJet Pro M404' @('USB\VID_03F0&PID_0C17')
    Assert ((Get-DriverFixDriverLinks $hpLaser)[0].Query -ceq 'HP LaserJet Pro M404 driver site:support.hp.com') 'Model already starting with the maker name is not prefixed twice'
    $hpKeyboard=UsbDevice 'HP USB Keyboard' @('USB\VID_03F0&PID_0024') 'Keyboard'
    Assert ($null -eq (Get-DriverFixPrinterVendor $hpKeyboard) -and (Get-DriverFixDriverLinks $hpKeyboard)[0].Kind -ceq 'Catalog' -and (Get-DriverFixDriverLinks $hpKeyboard)[0].Query -ceq 'VID_03F0&PID_0024') 'A non-printer with a mixed-product maker VID keeps the Catalog VID/PID links'
    Assert ($null -eq (Get-DriverFixPrinterVendor (UsbDevice 'Integrated Webcam' @('USB\VID_05CA&PID_0001') 'Camera')) -and $null -eq (Get-DriverFixPrinterVendor (UsbDevice 'SAMSUNG Mobile USB Modem' @('USB\VID_04E8&PID_6860')))) 'Ricoh webcams and Samsung phones are not sent to printer pages'
    $brother=UsbDevice 'USB Printing Support' @('USB\VID_04F9&PID_0100')
    $brotherLinks=@(Get-DriverFixDriverLinks $brother)
    Assert ((Get-DriverFixPrinterVendor $brother).Name -ceq 'Brother' -and $brotherLinks.Count -eq 1 -and $brotherLinks[0].Url -match '^https://support\.brother\.com/') 'Printer-only maker VID is enough; a generic device name gives only the support page, not a useless model search'
    Assert ((Get-DriverFixPrinterVendor (UsbDevice 'L3150' @('USB\VID_04B8&PID_1127') '' @('USB\Class_07&SubClass_01&Prot_02'))).Name -ceq 'Epson' -and (Get-DriverFixPrinterVendor (UsbDevice 'Unknown device' @('USB\VID_04B8&PID_1127') 'Printer')).Name -ceq 'Epson') 'USB printer class (compatible ID) or Printer PnP class marks a mixed-product maker device as a printer'
    Assert ($null -eq (Get-DriverFixPrinterVendor (UsbDevice 'Some Printer' @('USB\VID_1234&PID_5678'))) -and (Get-DriverFixDriverLinks (UsbDevice 'Some Printer' @('USB\VID_1234&PID_5678')))[0].Kind -ceq 'Catalog') 'A printer from a maker not in the table falls back to Catalog'
    $noisy=UsbDevice ("MF240 `"Series`"`r`n  ") @('USB\VID_04A9&PID_27D2')
    Assert ((Get-DriverFixPrinterModel $noisy) -ceq 'MF240 Series') 'Model name drops quotes, control characters and repeated spaces before it is searched'
    $converted2=ConvertTo-DriverFixDevice ([pscustomobject]@{Name='L3150';PNPDeviceID='USB\VID_04B8&PID_1127\A';HardwareID=@('USB\VID_04B8&PID_1127');CompatibleID=@('USB\Class_07&SubClass_01&Prot_02');ConfigManagerErrorCode=28})
    Assert ($converted2.CompatibleIds.Count -eq 1 -and (Get-DriverFixPrinterVendor $converted2).Name -ceq 'Epson') 'Inventory keeps compatible IDs so a USB printer-class device is recognised'
    $vendors=@(Get-DriverFixPrinterVendors)
    Assert ($vendors.Count -eq @($vendors|Select-Object -ExpandProperty Vid -Unique).Count -and -not @($vendors|Where-Object {$_.Vid -cnotmatch '^[0-9A-F]{4}$' -or $_.Support -cnotmatch '^https://' -or -not $_.Site -or $_.Name -match '[^\w.-]' -or (([uri]$_.Support).Host -ne $_.Site -and -not ([uri]$_.Support).Host.EndsWith('.'+$_.Site))}).Count) 'Maker table has unique 4-hex VIDs, HTTPS support pages and Site matching the support host'
    foreach($vendor in $vendors){Assert (Test-DriverFixAllowedLink $vendor.Support) ('Support page of '+$vendor.Name+' is openable')}
    Assert ((Test-DriverFixAllowedLink 'https://www.catalog.update.microsoft.com/Search.aspx?q=VID_04A9') -and -not (Test-DriverFixAllowedLink 'https://www.catalog.update.microsoft.com/Download.aspx') -and -not (Test-DriverFixAllowedLink 'https://www.google.com/maps')) 'Only the Catalog search and Google search pages are openable on the shared hosts'
    foreach($bad in 'http://vn.canon/vi/support','https://evil.example/vn.canon','https://vn.canon.evil.example/','https://user:pw@vn.canon/','https://vn.canon:8443/','file:///C:/Windows/System32/cmd.exe','vn.canon','',$null){Assert (-not (Test-DriverFixAllowedLink $bad)) ("Link is refused: $bad")}
    $printerHtml=ConvertTo-DriverFixDeviceHtml @($canon)
    Assert ($printerHtml -match 'site%3Avn\.canon' -and $printerHtml -notmatch 'catalog\.update' -and $printerHtml -match 'https://vn\.canon/vi/support') 'HTML report lists maker links for a printer instead of Catalog links'
    Assert ((Get-DriverFixErrorDescription 43) -match 'báo lỗi' -and (Get-DriverFixErrorDescription 22) -match 'disable') 'Error descriptions distinguish stopped from disabled'
    $converted=ConvertTo-DriverFixDevice ([pscustomobject]@{Name='';PNPDeviceID='PCI\TEST';HardwareID=@('ID1','ID2');ConfigManagerErrorCode=28})
    Assert ($converted.InstanceId -eq 'PCI\TEST' -and $converted.HardwareIds.Count -eq 2 -and $converted.Name -eq 'PCI\TEST') 'Inventory preserves all IDs and falls back to instance name'
    Assert ($converted.CompatibleIds.Count -eq 0) 'A device without CompatibleID reads as an empty compatible list'
    $before=Snapshot @((Device 'parent' @('ACPI\INTC1055')), (Device 'removed' @('PCI\VEN_8086&DEV_0001')))
    $after=Snapshot @((Device 'parent' @('ACPI\INTC1055') 0),(Device 'child' @($audioId)),(Device 'disabled' @('USB\VID_1234&PID_5678') 22))
    $delta=Compare-DriverFixSnapshot $before $after
    Assert ($delta.Resolved.Count -eq 1 -and $delta.Disappeared.Count -eq 1 -and $delta.NewProblems.Count -eq 2 -and $delta.Disabled.Count -eq 1) 'Diff distinguishes healthy, absent, new, disabled'
    $profile=Get-DriverFixBuiltinProfileJson|ConvertFrom-Json;Assert-DriverFixProfile $profile
    $sourceJson=Join-Path $PSScriptRoot 'DriverFix.SingPC.json'
    if(Test-Path -LiteralPath $sourceJson){
        $json=Get-Content -LiteralPath $sourceJson -Raw -Encoding UTF8|ConvertFrom-Json
        Assert (($json|ConvertTo-Json -Depth 15 -Compress) -ceq ($profile|ConvertTo-Json -Depth 15 -Compress)) 'Source JSON and updater-compatible built-in JSON are identical'
    }
    $machine=[pscustomobject]@{ComputerName='TEST-PC';Manufacturer='SingPC';Model='I5-12450H';Bios='5.32';CPU='Test CPU';RamGB=16;Board='Test <board>';BiosVendor='AMI';OS='Windows Test'}
    Assert (Test-DriverFixProfileMatch $profile $machine $before) 'SingPC matches all three fields'
    $other=$machine.PSObject.Copy();$other.Manufacturer='Another OEM'
    Assert (-not (Test-DriverFixProfileMatch $profile $other $before)) 'Common Intel ID on another OEM does not match SingPC'
    $other=$machine.PSObject.Copy();$other.Bios='5.33'
    Assert (-not (Test-DriverFixProfileMatch $profile $other $before)) 'An unverified BIOS does not silently inherit SingPC fixes'
    $custom=Get-DriverFixBuiltinProfileJson|ConvertFrom-Json
    $custom.id='custom-oem';$custom.match.anyOf=@([pscustomobject]@{hardwarePattern='ACPI\MYDEVICE*'})
    Assert-DriverFixProfile $custom
    Assert (Test-DriverFixProfileMatch $custom $other (Snapshot @((Device 'custom' @('ACPI\MYDEVICE'))))) 'Custom hardware-based profiles work on other models'
    $bad=Get-DriverFixBuiltinProfileJson|ConvertFrom-Json;$bad|Add-Member command 'Invoke-Expression anything'
    Throws {Assert-DriverFixProfile $bad} 'Profiles reject arbitrary commands'
    $bad=Get-DriverFixBuiltinProfileJson|ConvertFrom-Json;$bad.installOrder[0].links=@('file:///C:/danger.cmd')
    Throws {Assert-DriverFixProfile $bad} 'Profiles reject executable/file links'
    $bad=Get-DriverFixBuiltinProfileJson|ConvertFrom-Json;$bad.disable[0].hardwarePatterns=@('PCI\*')
    Throws {Assert-DriverFixProfile $bad} 'Profiles reject broad parent-controller disable patterns'
    $bad=Get-DriverFixBuiltinProfileJson|ConvertFrom-Json;$bad.powerActions[0].id='RunCommand'
    Throws {Assert-DriverFixProfile $bad} 'Only known power actions can run'
    $profiles=Get-DriverFixProfiles (Join-Path $root 'Profiles')
    Assert ($profiles.Items.Count -eq 1 -and (Test-Path (Join-Path $profiles.Directory 'SingPC-i5-12450H.json'))) 'First run materializes editable local JSON'
    $sample=Join-Path $profiles.Directory 'SingPC-i5-12450H.json'
    [IO.File]::WriteAllText($sample,((Get-DriverFixBuiltinProfileJson) -replace 'SingPC I5-12450H · BIOS 5.32','Custom local name'))
    $profiles=Get-DriverFixProfiles $profiles.Directory
    Assert ($profiles.Items[0].name -eq 'Custom local name') 'User profile edits survive module reopen'
    [IO.File]::WriteAllText((Join-Path $profiles.Directory 'broken.json'),'{bad')
    $profiles=Get-DriverFixProfiles $profiles.Directory
    Assert ($profiles.Errors.Count -eq 1 -and $profiles.Items.Count -eq 1) 'One invalid custom JSON does not block valid profiles'
    $repo=Join-Path $root "USB user's drivers";New-Item -ItemType Directory -Path $repo|Out-Null
    $specific='PCI\VEN_8086&DEV_51C8&SUBSYS_72708086';$generic='PCI\VEN_8086&DEV_51C8'
    [IO.File]::WriteAllText((Join-Path $repo 'wrong.inf'),"[Version]`r`nDriverVer=01/01/2026,99.0.0.0`r`n; $generic`r`nX=Install,PCI\VEN_8086&DEV_51C8&SUBSYS_OTHER`r`n")
    [IO.File]::WriteAllText((Join-Path $repo 'generic.inf'),"[Version]`nDriverVer=01/01/2025,9.0.0.0`nX=Install,`"$generic`"`n")
    [IO.File]::WriteAllText((Join-Path $repo 'specific.inf'),"[Version]`nDriverVer=01/01/2024,1.0.0.0`nX=Install,`"$specific`"`n",[Text.Encoding]::Unicode)
    $index=@(Get-DriverFixInfIndex $repo);$dev=Device 'test' @($specific,$generic)
    Assert ($index.Count -eq 3) 'INF discovery supports paths with spaces and apostrophes'
    $candidate=Get-DriverFixInfCandidate $dev $index $null @{}
    Assert ($candidate.Path -like '*specific.inf') 'A specific UTF16 INF outranks a newer generic one'
    Assert (-not (Test-DriverFixInfContainsId ($index|Where-Object Path -like '*wrong.inf').Text $generic)) 'Comment-only ID and foreign SUBSYS do not match'
    Assert (Test-DriverFixInfContainsId ('X=Install,"ACPI\INTC1055"') 'ACPI\INTC1055') 'Backslash and regex characters are escaped literally'
    $attempted=@{};$attempted[($dev.InstanceId+'|'+$candidate.Path+'|'+$candidate.Hash)]=$true
    Assert ((Get-DriverFixInfCandidate $dev $index $null $attempted).Path -like '*generic.inf') 'Already attempted INF/device/hash is not retried'
    $audioDev=Device 'sst-child' @($audioId -replace '&SUBSYS_72708086','')
    $audioIndex=@([pscustomobject]@{Path='new.inf';Version='20.1.0.0';Hash='a';Text=('X=I,"'+$audioDev.HardwareIds[0]+'"')},[pscustomobject]@{Path='matching.inf';Version='10.29.0.12181';Hash='b';Text=('X=I,"'+$audioDev.HardwareIds[0]+'"')})
    Assert ((Get-DriverFixInfCandidate $audioDev $audioIndex $profile @{}).Path -eq 'matching.inf') 'Verified profile keeps SST 10.29.0 branch'
    Assert ((Get-DriverFixInfCandidate $audioDev $audioIndex $null @{}).Path -eq 'new.inf') 'Generic machines are not constrained by SingPC driver versions'
    Assert ((ConvertTo-DriverFixNativeArgument 'C:\my drivers\') -ceq '"C:\my drivers\\"') 'Native quoting doubles a trailing backslash in quoted paths'
    Assert ((ConvertTo-DriverFixNativeArgument 'a"b') -ceq '"a\"b"') 'Native quoting handles embedded quotes without a shell'
    Throws {ConvertTo-DriverFixNativeArgument "bad`nargument"} 'Native arguments reject control characters'
    Assert (Test-DriverFixWmiDeviceMatch 'USB\VID_1234&PID_5678\A_0' 'USB\VID_1234&PID_5678\A') 'WMI mapping accepts only the exact instance with numeric suffix'
    Assert (-not (Test-DriverFixWmiDeviceMatch 'USB\VID_1234&PID_5678\AB_0' 'USB\VID_1234&PID_5678\A')) 'WMI mapping never matches a different USB instance prefix'
    foreach($id in 'UsbSelectiveSuspendAc','PcieLinkStateAc','SleepNeverAc'){Assert ((Get-DriverFixPowerSpec $id).Count -eq 2) "Fixed GUID power spec exists for $id"}
    Throws {Get-DriverFixPowerSpec 'anything'} 'Unknown power settings rejected'
    # All code below uses simulated inventory/native operations.
    $script:fixture=Snapshot @((Device 'one' @('ACPI\INTC1055')))
    function Get-DriverFixSnapshot {return $script:fixture}
    function Get-DriverFixMachine {return $machine}
    $session=New-DriverFixSession (Join-Path $root 'SessionHome')
    $script:admin=$false;$script:nativeCalls=New-Object Collections.ArrayList;$script:mode='normal';$script:stage=0
    function Test-DriverFixAdmin {return $script:admin}
    function Start-Sleep {param($Seconds)}
    function Invoke-DriverFixNative($Session,$Tool,[string[]]$Arguments){
        [void]$script:nativeCalls.Add([pscustomobject]@{Tool=$Tool;Arguments=$Arguments})
        if($script:mode -eq 'throw'){throw 'Mock native failure'}
        if($Tool -eq 'expand'){
            [IO.File]::WriteAllText((Join-Path $Arguments[2] 'fromcab.inf'),"[Version]`nDriverVer=01/01/2024,1.0.0.0`nX=I,ACPI\INTC1055")
        }
        if($Arguments[0] -eq '/add-driver' -and $script:mode -eq 'chain'){
            $script:stage++;$script:fixture=Snapshot @((Device ('child'+$script:stage) @('ACPI\CHAIN0001')))
        }
        if($Arguments[0] -eq '/disable-device'){$script:fixture=Snapshot @((Device $Arguments[1] $audioDev.HardwareIds 22))}
        $exit=if($script:mode -eq 'reboot'){3010}elseif($script:mode -eq 'failed'){5}else{0}
        [pscustomobject]@{ExitCode=$exit;Success=($exit -in 0,3010);RebootRequired=($exit -eq 3010);Output='Current AC Power Setting Index: 0x00000000';Error=''}
    }
    Throws {Invoke-DriverFixInstallSource $session $repo} 'Installer denies non-admin before invoking native tools'
    Throws {Invoke-DriverFixRepository $session $repo} 'Repository denies non-admin before scanning/installing'
    Throws {Invoke-DriverFixDisable $session 'one' @('ACPI\INTC1055')} 'Disable denies non-admin'
    Throws {Invoke-DriverFixPower $session @('SleepNeverAc')} 'Power changes deny non-admin'
    Assert ($script:nativeCalls.Count -eq 0 -and [IO.File]::ReadAllText($session.LogPath) -match 'denied') 'Admin denials are logged and execute nothing'
    $script:admin=$true
    $candidate=Get-DriverFixInfCandidate $dev $index $null @{}
    [IO.File]::AppendAllText($candidate.Path,"`n; changed")
    Throws {Invoke-DriverFixAddPackage $session $candidate.Path 'test' $candidate.Hash} 'An INF changed after matching is never installed'
    Assert ($script:nativeCalls.Count -eq 0) 'Hash mismatch executes no native command'
    $manualRepo=Join-Path $root 'manual source';New-Item -ItemType Directory -Path (Join-Path $manualRepo 'sub') -Force|Out-Null
    [IO.File]::WriteAllText((Join-Path $manualRepo 'sub\match.inf'),"[Version]`nDriverVer=01/01/2024,1.0.0.0`nX=I,ACPI\INTC1055")
    [IO.File]::WriteAllText((Join-Path $manualRepo 'unmatched.inf'),"[Version]`nDriverVer=01/01/2026,9.0.0.0`nX=I,PCI\VEN_1111&DEV_2222")
    $script:mode='reboot'
    $manual=Invoke-DriverFixInstallSource $session $manualRepo
    Assert ($manual.Native.RebootRequired -and $session.Actions[-1].RebootRequired) 'pnputil 3010 is recorded as reboot-required, with no reboot command'
    $adds=@($script:nativeCalls|Where-Object {$_.Arguments[0] -eq '/add-driver'})
    Assert ($adds.Count -eq 1 -and $adds[0].Arguments[1] -ceq (Join-Path (Join-Path $manualRepo 'sub') 'match.inf') -and $adds[0].Arguments.Count -eq 3 -and $adds[0].Arguments[2] -eq '/install') 'B05-R1-01 folder install stages only the Hardware-ID-matched INF: no wildcard, no /subdirs, unmatched INF never reaches pnputil'
    Assert ($session.Current.Problems.Count -eq 1 -and (Compare-DriverFixSnapshot $session.Before $session.Current).Resolved.Count -eq 0) 'Native success never falsely clears unresolved devices'
    $script:mode='normal'
    $cab=Join-Path $root 'downloaded driver.cab';[IO.File]::WriteAllText($cab,'test fixture, not a real CAB')
    $null=Invoke-DriverFixInstallSource $session $cab
    $expandCall=@($script:nativeCalls|Where-Object Tool -eq 'expand')[-1]
    Assert ($expandCall.Arguments[0] -ceq '-F:*' -and $expandCall.Arguments[1] -ceq $cab) 'CAB expands with separate safe arguments'
    Assert (-not (Test-Path -LiteralPath $expandCall.Arguments[2])) 'Owned temporary extraction directory is removed after installation'
    Assert ([IO.File]::ReadAllText($session.LogPath) -match 'cab-source' -and [IO.File]::ReadAllText($session.LogPath) -match 'inf-manifest') 'CAB hash and extracted INF manifest logged'
    $script:mode='failed';Throws {Invoke-DriverFixInstallSource $session $manualRepo} 'Failed hardware rescan is surfaced after a failed install'
    Assert (-not $session.Actions[-1].Success) 'A nonzero native exit is retained as failure'
    # B05-R1-01: nothing without a unique Hardware ID match reaches pnputil.
    $script:mode='normal';$kept=$session.Current
    $unmatchedOnly=Join-Path $root 'unmatched only';New-Item -ItemType Directory -Path $unmatchedOnly|Out-Null
    Copy-Item -LiteralPath (Join-Path $manualRepo 'unmatched.inf') -Destination $unmatchedOnly
    $ambiguous=Join-Path $root 'ambiguous source';New-Item -ItemType Directory -Path $ambiguous|Out-Null
    foreach($name in 'a.inf','b.inf'){Copy-Item -LiteralPath (Join-Path $manualRepo 'sub\match.inf') -Destination (Join-Path $ambiguous $name)}
    $compatDevice=Device 'compat-manual' @('ACPI\NOMATCH');$compatDevice|Add-Member -NotePropertyName CompatibleIds -NotePropertyValue @('ACPI\INTC1055')
    $refused=@(
        @('unmatched INF',$unmatchedOnly,(Device 'one' @('ACPI\INTC1055'))),
        @('Compatible ID only',$manualRepo,$compatDevice),
        @('ambiguous INFs',$ambiguous,(Device 'one' @('ACPI\INTC1055'))),
        @('CAB without a match',$cab,$compatDevice)
    )
    foreach($case in $refused){
        $session.Current=Snapshot @($case[2]);$count=@($script:nativeCalls|Where-Object {$_.Arguments[0] -eq '/add-driver'}).Count
        Throws {Invoke-DriverFixInstallSource $session $case[1]} ('B05-R1-01 '+$case[0]+' is reported, not silently successful')
        Assert (@($script:nativeCalls|Where-Object {$_.Arguments[0] -eq '/add-driver'}).Count -eq $count) ('B05-R1-01 '+$case[0]+' never reaches pnputil')
    }
    $session.Current=$kept
    $script:mode='normal';$script:fixture=Snapshot @((Device 'generic-parent' @('ACPI\CHAIN0001')))
    $machine.Manufacturer='Generic OEM';$machine.Model='Any board';$machine.Bios='1.0'
    $generic=New-DriverFixSession (Join-Path $root 'GenericHome')
    Assert ($null -eq $generic.Profile) 'Generic machine has no required profile'
    $chain=Join-Path $root 'chain';New-Item -ItemType Directory -Path $chain|Out-Null
    [IO.File]::WriteAllText((Join-Path $chain 'chain.inf'),"[Version]`nDriverVer=01/01/2024,1.0.0.0`nX=I,ACPI\CHAIN0001")
    $script:mode='chain';$script:stage=0
    $result=Invoke-DriverFixRepository $generic $chain
    Assert ($result.Rounds -eq 4 -and $result.Attempts -eq 4 -and $script:stage -eq 4) 'Generic OEM works through parent/child chain and never exceeds four rounds'
    Assert ($generic.Current.Problems[0].InstanceId -eq 'child4') 'Child exposed on last round stays visible for further work'
    $script:mode='chain';$script:stage=0;$script:fixture=Snapshot @((Device 'manual-parent' @('ACPI\CHAIN0001')))
    $manualChain=New-DriverFixSession (Join-Path $root 'ManualChainHome')
    $result=Invoke-DriverFixInstallSource $manualChain $chain
    Assert ($result.Rounds -eq 4 -and $result.Attempts -eq 4) 'B05-R1-01 manual source follows parent/child devices for at most four rounds'
    $script:fixture=$generic.Current
    $script:mode='normal';$static=New-DriverFixSession (Join-Path $root 'StaticHome')
    $result=Invoke-DriverFixRepository $static $chain
    Assert ($result.Attempts -eq 1) 'Same device/INF/hash is not repeatedly installed without progress'
    [IO.File]::WriteAllText($static.CancelPath,'cancel');$count=$script:nativeCalls.Count
    $result=Invoke-DriverFixRepository $static $chain
    Assert ($result.Cancelled -and $result.Attempts -eq 0 -and $count -eq $script:nativeCalls.Count) 'Cooperative cancellation runs no next package'
    Throws {Invoke-DriverFixDisable $generic 'child4' @('ACPI\CHAIN0001')} 'Model-specific disable cannot run on an unmatched generic machine'
    $machine.Manufacturer='SingPC';$machine.Model='I5-12450H';$machine.Bios='5.32'
    $script:fixture=Snapshot @($audioDev);$specificSession=New-DriverFixSession (Join-Path $root 'SpecificHome')
    Assert ([bool](Get-DriverFixDisableRule $audioDev $profile)) 'Verified audio endpoint is eligible for explicit disable'
    $parent=Device 'bus' @('PCI\VEN_8086&DEV_51C8');$parent.PnpClass='System'
    Assert (-not (Get-DriverFixDisableRule $parent $profile)) 'Parent SST bus is never disabled'
    Assert (-not (Get-DriverFixDisableRule (Device 'name-only' @('ACPI\UNKNOWN') 28 'Detection Verification') $profile)) 'Names alone never authorize disable'
    $unknownEndpoint=$audioDev.PSObject.Copy();$unknownEndpoint.ErrorCode=-1
    $script:fixture=Snapshot @($unknownEndpoint);$nativeBefore=$script:nativeCalls.Count
    Throws {Invoke-DriverFixDisable $specificSession $unknownEndpoint.InstanceId $unknownEndpoint.HardwareIds} 'Unknown device status cannot authorize disabling even a matching profile endpoint'
    Assert ($script:nativeCalls.Count -eq $nativeBefore) 'Unknown-status disable refusal executes no native command'
    $script:fixture=Snapshot @($audioDev)
    Throws {Invoke-DriverFixDisable $specificSession $audioDev.InstanceId @('WRONG')} 'Disable revalidates IDs after user confirmation'
    Invoke-DriverFixDisable $specificSession $audioDev.InstanceId $audioDev.HardwareIds
    Assert ($specificSession.Actions[-1].Success -and $specificSession.Current.Problems[0].ErrorCode -eq 22) 'Disable is successful only after Code22 readback'
    $callCount=$script:nativeCalls.Count
    Throws {Invoke-DriverFixPower $specificSession @('unknown')} 'Unlisted power action is refused'
    Assert ($script:nativeCalls.Count -eq $callCount) 'Unlisted power action executes no native commands'
    Invoke-DriverFixPower $specificSession @('SleepNeverAc','UsbSelectiveSuspendAc','PcieLinkStateAc')
    $sets=@($script:nativeCalls|Where-Object {$_.Tool -eq 'powercfg' -and $_.Arguments[0] -eq '/setacvalueindex'})
    Assert ($sets.Count -eq 3 -and -not @($script:nativeCalls|Where-Object {$_.Arguments[0] -match 'setdc|reboot'}).Count) 'Power tweaks use fixed AC settings and never change DC or reboot'
    $script:powerRows=@([pscustomobject]@{InstanceName='USB\VID_1234&PID_5678\A_0';Enable=$true},[pscustomobject]@{InstanceName='PCI\UNRELATED_0';Enable=$true})
    $script:fixture=Snapshot @((Device 'USB\VID_1234&PID_5678\A' @('USB\VID_1234&PID_5678') 0));$script:wmiChanged=0
    function Get-CimInstance {param($Namespace,$ClassName,$ErrorAction) return $script:powerRows}
    function Set-CimInstance {param($InputObject,$Property,$ErrorAction) $InputObject.Enable=$Property.Enable;$script:wmiChanged++}
    Invoke-DriverFixPower $specificSession @('UsbHidDevicePower')
    Assert ($script:wmiChanged -eq 1 -and -not $script:powerRows[0].Enable -and $script:powerRows[1].Enable) 'WMI power only touches the exact USB/HID device instance'
    $script:powerRows=@();Invoke-DriverFixPower $specificSession @('UsbHidDevicePower')
    Assert (-not $specificSession.Actions[-1].Success) 'Unsupported WMI is reported as failure instead of success'
    $generic.Current=$after
    $htmlPath=Export-DriverFixReport $generic;$html=[IO.File]::ReadAllText($htmlPath)
    Assert ((Split-Path -Leaf $htmlPath) -match '^TEST-PC_\d{8}-\d{4}\.html$') 'Report filename follows ComputerName_yyyyMMdd-HHmm'
    Assert ($html -match 'Test &lt;board&gt;' -and $html -notmatch 'Test <board>') 'Report escapes machine-provided markup'
    Assert ($html -match 'Hardware ID' -and $html -match 'InstanceId' -and $html -match '%26DEV_') 'Report includes before/after IDs and encoded Catalog links'
    $second=Export-DriverFixReport $generic
    Assert ($second -ne $htmlPath -and (Test-Path -LiteralPath $htmlPath)) 'Repeated exports preserve earlier reports'
    $payloads=@(& git -C (Split-Path -Parent $PSScriptRoot) ls-files '*.cab' '*.inf' '*.sys' '*.cat')
    Assert ($payloads.Count -eq 0) 'No redistributable driver payload is tracked'
    # B05-AC03/AC04: ambiguous INF candidates and 2000-file limit
    $ambigIndex=@(
        [pscustomobject]@{Path='a.inf';Text='[X]`nD=I,PCI\VEN_8086&DEV_1234';Version='1.0.0.0';Hash='h1'},
        [pscustomobject]@{Path='b.inf';Text='[X]`nD=I,PCI\VEN_8086&DEV_1234';Version='1.0.0.0';Hash='h2'}
    )
    Assert ($null -eq (Get-DriverFixInfCandidate (Device 'ambig' @('PCI\VEN_8086&DEV_1234')) $ambigIndex $null @{})) 'B05-AC04 ambiguous equal-version INF candidates refuse automatic install'
    $compatOnly=Device 'compat' @();$compatOnly | Add-Member -NotePropertyName CompatibleIds -NotePropertyValue @('PCI\VEN_8086&DEV_1234')
    Assert ($null -eq (Get-DriverFixInfCandidate $compatOnly @($ambigIndex[0]) $null @{})) 'B05-AC04 compatible ID alone never triggers automatic install'
    Throws {Get-DriverFixInfFiles $chain -MaxFiles 0} 'B05-AC03 MaxFiles limit refuses oversized INF tree' 'hơn 0'
    Write-Host "PASS: $checks Fix Driver assertions. All installation, disable, WMI and native operations were simulated."
}finally{if(Test-Path -LiteralPath $root){Remove-Item -LiteralPath $root -Recurse -Force}}
