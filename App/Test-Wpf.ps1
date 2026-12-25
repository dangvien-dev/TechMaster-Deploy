# Windows-only native WPF load/layout smoke; never launches deployment actions.
$ErrorActionPreference = 'Stop'
if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) { throw 'Run this native WPF smoke test on Windows, in STA.' }
if ([Threading.Thread]::CurrentThread.ApartmentState -ne 'STA') { throw 'Use powershell.exe -STA -File App/Test-Wpf.ps1.' }
$checks = 0
function Assert($condition, $message) { if (-not $condition) { throw "FAIL: $message" }; $script:checks++ }
function Get-VisualPixel($visual,[int]$x,[int]$y){
    $w=[int][Math]::Ceiling($visual.ActualWidth);$h=[int][Math]::Ceiling($visual.ActualHeight)
    $bitmap=[Windows.Media.Imaging.RenderTargetBitmap]::new($w,$h,96,96,[Windows.Media.PixelFormats]::Pbgra32)
    $drawing=New-Object Windows.Media.DrawingVisual;$context=$drawing.RenderOpen()
    try{$context.DrawRectangle([Windows.Media.VisualBrush]::new($visual),$null,[Windows.Rect]::new(0,0,$visual.ActualWidth,$visual.ActualHeight))}finally{$context.Close()}
    $bitmap.Render($drawing);$pixels=New-Object byte[] 4
    $bitmap.CopyPixels([Windows.Int32Rect]::new($x,$y,1,1),$pixels,4,0)
    return ($pixels -join ',')
}
function Assert-RoundedCornerPixels($frame) {
    foreach($scale in 1.0,1.25,1.5){
        $width=[int][Math]::Ceiling($frame.ActualWidth*$scale);$height=[int][Math]::Ceiling($frame.ActualHeight*$scale)
        $bitmap=[Windows.Media.Imaging.RenderTargetBitmap]::new($width,$height,(96*$scale),(96*$scale),[Windows.Media.PixelFormats]::Pbgra32)
        $drawing=New-Object Windows.Media.DrawingVisual
        $context=$drawing.RenderOpen()
        try{$context.DrawRectangle([Windows.Media.VisualBrush]::new($frame),$null,[Windows.Rect]::new(0,0,$frame.ActualWidth,$frame.ActualHeight))}finally{$context.Close()}
        $bitmap.Render($drawing)
        $pixels=New-Object byte[] ($width*$height*4);$bitmap.CopyPixels($pixels,($width*4),0)
        $start=[int][Math]::Ceiling($scale);$end=[int][Math]::Floor(7*$scale)
        foreach($corner in 'TL','TR','BL','BR'){
            $ink=0
            for($y=$start;$y -le $end;$y++){
                for($x=$start;$x -le $end;$x++){
                    $px=if($corner.EndsWith('R')){$width-1-$x}else{$x}
                    $py=if($corner.StartsWith('B')){$height-1-$y}else{$y}
                    $i=4*($py*$width+$px)
                    if($pixels[$i+3] -gt 64 -and ([int]$pixels[$i]-[int]$pixels[$i+2]) -gt 4){$ink++}
                }
            }
            Assert ($ink -ge 3) "Rounded stroke visible at $corner / scale $scale (pixels=$ink)"
        }
    }
}
$main = . (Join-Path $PSScriptRoot 'TechMaster-Deploy.ps1') -ValidateOnly
Assert ($main -is [Windows.Window]) 'Main shell is a native WPF Window'
$navigation = $main.FindName('Navigation'); $pageTabs = $main.FindName('tabs')
$pages = @($navigation.Items | Where-Object { [string]$_.Tag }); $groups = @($navigation.Items | Where-Object { -not [string]$_.Tag })
Assert ($pages.Count -eq 10 -and $groups.Count -eq 4 -and $pageTabs.Items.Count -eq 10) 'Tổng quan plus nine pages in four menu groups'
Assert ((@($groups | ForEach-Object { [string]$_.Content }) -join '|') -ceq 'CÀI ĐẶT|HỆ THỐNG & THIẾT BỊ|TRIỂN KHAI|HỖ TRỢ') 'Menu groups follow the functional order'
$navSequence = @($navigation.Items | ForEach-Object { if ([string]$_.Tag) { [string]$_.Tag } else { [string]$_.Content } })
$diagIndex = $navSequence.IndexOf('tabDiagnostics')
$customizeNavIndex = $navSequence.IndexOf('tabCustomize')
$deployNavIndex = $navSequence.IndexOf('TRIỂN KHAI')
$supportNavIndex = $navSequence.IndexOf('HỖ TRỢ')
$supportNavItemIndex = $navSequence.IndexOf('tabSupport')
$cloneNavIndex = $navSequence.IndexOf('tabClone')
$updateNavIndex = $navSequence.IndexOf('tabUpdate')
Assert ($diagIndex -eq ($customizeNavIndex + 1) -and $diagIndex -lt $deployNavIndex) 'Diagnostics immediately follows Cấu hình Windows and precedes TRIỂN KHAI in Navigation'
Assert ($diagIndex -lt $supportNavIndex -or $diagIndex -gt $supportNavItemIndex) 'Diagnostics is not placed inside the HỖ TRỢ group in Navigation'
Assert ($updateNavIndex -eq ($cloneNavIndex + 1) -and $updateNavIndex -lt $supportNavIndex) 'Update is placed outside HỖ TRỢ, between Clone & Triển khai and HỖ TRỢ in Navigation'
Assert ($supportNavItemIndex -eq ($supportNavIndex + 1) -and $supportNavItemIndex -eq ($navSequence.Count - 1)) 'HỖ TRỢ contains only tabSupport'
$tabSequence = @($pageTabs.Items | ForEach-Object { $_.Name })
$diagTabIndex = $tabSequence.IndexOf('tabDiagnostics')
$customizeTabIndex = $tabSequence.IndexOf('tabCustomize')
$cloneTabIndex = $tabSequence.IndexOf('tabClone')
Assert ($diagTabIndex -eq ($customizeTabIndex + 1) -and $diagTabIndex -lt $cloneTabIndex) 'Diagnostics immediately follows Cấu hình Windows and precedes Clone & Triển khai in TabControl'
Assert ($pageTabs.SelectedItem.Name -ceq 'tabOverview' -and $navigation.SelectedItem.Tag -ceq 'tabOverview') 'The app opens on Tổng quan'
Assert (@($groups | Where-Object { $_.IsEnabled -or $_.Focusable }).Count -eq 0) 'Group headings cannot be focused or chosen'
Assert ((@($pageTabs.Items | ForEach-Object { $_.Name }) -join ',') -ceq (@($pages | ForEach-Object { $_.Tag }) -join ',')) 'Pages are in the same order as the menu'
foreach ($item in $pages) {
    $navigation.SelectedItem = $item
    Assert ($pageTabs.SelectedItem.Name -ceq $item.Tag -and $pageTabs.SelectedItem.Header -ceq $item.Content) "Menu $($item.Content) opens its page"
}
$navigation.SelectedItem = $groups[0]
Assert ($navigation.SelectedItem -eq $pages[-1] -and $pageTabs.SelectedItem.Name -ceq $pages[-1].Tag) 'Selecting a group heading keeps the current page'
foreach ($name in 'goWindows','goSoftware','goLicense','goCustomize','goPrinter','goLan','goClone','goDiagnostics','goUpdate','goLanFromPrinter') {
    $go = $main.FindName($name)
    $go.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
    Assert ($pageTabs.SelectedItem.Name -ceq $go.Tag -and $navigation.SelectedItem.Tag -ceq $go.Tag) "$name opens $($go.Tag) and selects its menu item"
}
Select-DeployPage 'tabPrinter'
$main.FindName('headerUpdate').RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
Assert ($pageTabs.SelectedItem.Name -ceq 'tabUpdate') 'Header Update button opens the Cập nhật page'
Assert ($main.FindName('ovWebCommand').Text -ceq $script:DeployWebCommand -and $main.FindName('lanWebCommand').Text -ceq $script:DeployWebCommand -and $script:DeployWebCommand -ceq 'irm https://dangvien-dev.github.io/tm.txt | iex') 'Tổng quan and Mạng LAN show the same web command'
$overview = [pscustomobject]@{Computer='PC-TEST';Model='Dell Latitude · S/N ABC';Windows='Windows 11 Pro 24H2 · build 26100.2314 · 64-bit';Cpu='Intel Core i5 · 8 nhân / 12 luồng';Ram='16 GB';Disk='C: trống 120 GB / 476 GB · SSD';Address='192.168.1.20 (Ethernet)';WindowsLicense='CHƯA kích hoạt';Office='không đọc được';Header='Máy: PC-TEST'}
Set-DeployOverviewView $main $overview
Assert ($main.FindName('ovComputer').Text -ceq 'PC-TEST' -and $main.FindName('ovDisk').Text -ceq $overview.Disk -and $main.FindName('btnOverviewCopy').IsEnabled -and $main.FindName('btnOverviewCopy').Tag -eq $overview) 'Tổng quan shows every field and keeps the snapshot for copying'
Assert ($main.FindName('ovState').Text -match 'chưa kích hoạt' -and $main.FindName('ovState').Text -match 'Chưa đọc được: Office') 'Tổng quan points out an inactive Windows and names fields it could not read'
foreach ($inlineName in 'updInline','updHeading','updCurrent','updNew','updMessage','updProgress','updContinue','updHistoryBox','updHistory') { Assert ($null -ne $main.FindName($inlineName)) "Inline update control $inlineName exists" }
Select-DeployPage 'tabUpdate'
$main.FindName('updHeading').Text = 'Có bản cập nhật mới'; $main.FindName('updNew').Text = '9.0.0.0'
Select-DeployPage 'tabOverview'; Select-DeployPage 'tabUpdate'
Assert ($main.FindName('updHeading').Text -ceq 'Có bản cập nhật mới' -and $main.FindName('updNew').Text -ceq '9.0.0.0') 'Inline update state survives navigating to another page and back'
Assert ($null -ne $main.FindName('Navigation') -and $null -ne $main.FindName('Sidebar')) 'Sidebar and navigation remain next to the inline update page'
Select-DeployPage 'tabOverview'
foreach ($scale in 1.0,1.25,1.5) {
    $size = New-Object Windows.Size((1366 / $scale), (768 / $scale))
    $main.Content.Measure($size); $main.Content.Arrange((New-Object Windows.Rect($size))); $main.UpdateLayout()
    Assert ($main.FindName('headerUpdate').ActualHeight -gt 0 -and $main.FindName('headerUpdate').ActualHeight -eq $main.FindName('btnRefresh').ActualHeight) "Aligned header button height at scale $scale"
    $headerFrame = $main.FindName('header').Parent
    Assert ($headerFrame.ActualHeight -gt 0 -and $headerFrame.ActualHeight -le 64) "Compact header is at most 64 DIP high at scale $scale (found $($headerFrame.ActualHeight))"
    Assert ($main.FindName('lblInfo').ActualHeight -gt 0 -and $main.FindName('lblInfo').ActualHeight -le 20 -and $main.FindName('lblTitle').ActualHeight + $main.FindName('lblInfo').ActualHeight -le $main.FindName('header').ActualHeight) "Header title and machine info are not clipped or wrapped at scale $scale"
    $updatePoint = $main.FindName('headerUpdate').TranslatePoint((New-Object Windows.Point(0,0)), $main.FindName('header'))
    $refreshPoint = $main.FindName('btnRefresh').TranslatePoint((New-Object Windows.Point(0,0)), $main.FindName('header'))
    Assert ($updatePoint.X + $main.FindName('headerUpdate').ActualWidth -le $refreshPoint.X -and $refreshPoint.X + $main.FindName('btnRefresh').ActualWidth -le $main.FindName('header').ActualWidth + 0.5) "Header buttons do not overlap each other or leave the header at scale $scale"
    Assert ($main.FindName('goWindows').ActualWidth -gt 150 -and $main.FindName('goDiagnostics').ActualHeight -ge 70 -and $main.FindName('ovWebCommand').ActualWidth -gt 200 -and $main.FindName('ovComputer').ActualWidth -gt 0) "Tổng quan tiles and command are laid out at scale $scale"
    foreach ($button in 'btnHealthCheck','btnOfficeRescue','chkAvDeep','btnAvDiagnostic','btnAvRepair','btnAvLastResult','avBar','lblAvProgress','avProgressPanel','btnDefaults','btnPrinterCleanup','btnPrinterIp','btnPrinterShare','btnDefaultApps','btnLanAccounts','btnLanShare','btnLanConnect','btnLanDiscovery','btnNetworkRun','btnLanCopyCommand','btnOverviewNetworkRun','btnOverviewCopyCommand','btnOverviewRefresh','btnOverviewCopy','btnOverviewChanges','btnOverviewGuide','btnPaintStore','btnDriverFix','btnDriverGuide','btnFormat','btnKeyboard','btnExport','bDl','btnWindowsIso','btnBasicAppInstall','checkUpdate','btnManageApps','btnQuickGuide','btnContact','btnResetIdentity','btnSaveIdentity','btnRemoveLogo','btnWindowsSetupKey','btnConfirmRetail','btnConfirmCompany') {
        Assert ($null -ne $main.FindName($button)) "$button exists at scale $scale"
    }
}
# Render actual focused buttons: the focus ring must not reflow or clip text.
$preview=Import-DeployWindow (Join-Path $PSScriptRoot 'MainWindow.xml')
try {
    $preview.Show()
    $preview.WindowState='Maximized'
    $preview.Dispatcher.Invoke([Action]{},[Windows.Threading.DispatcherPriority]::ApplicationIdle)
    Assert ($preview.ActualWidth -ge [Windows.SystemParameters]::WorkArea.Width-2 -and $preview.ActualHeight -ge [Windows.SystemParameters]::WorkArea.Height-2) 'Maximized window fills the work area without right/bottom gaps'
    $preview.WindowState='Normal';$preview.UpdateLayout()
    $nav=$preview.FindName('Navigation');$sidebar=$nav.Parent.Parent
    $beforeLock=Get-VisualPixel $sidebar 4 22
    $nav.IsEnabled=$false;$preview.UpdateLayout()
    $preview.Dispatcher.Invoke([Action]{},[Windows.Threading.DispatcherPriority]::ApplicationIdle)
    $afterLock=Get-VisualPixel $sidebar 4 22
    Assert ($beforeLock -ceq '70,43,20,255' -and $afterLock -ceq $beforeLock) 'Locked navigation retains its navy background rather than turning white'
    $nav.IsEnabled=$true
    $update=$preview.FindName('headerUpdate');$refresh=$preview.FindName('btnRefresh')
    foreach($button in $refresh,$update){$button.ApplyTemplate()|Out-Null}
    [void]$refresh.Focus();$preview.UpdateLayout()
    $label=$update.Template.FindName('ButtonContent',$update)
    $before=$label.TranslatePoint((New-Object Windows.Point(0,($label.ActualHeight/2))),$update).Y
    [void]$update.Focus();$preview.UpdateLayout()
    $focused=$label.TranslatePoint((New-Object Windows.Point(0,($label.ActualHeight/2))),$update).Y
    $other=$refresh.Template.FindName('ButtonContent',$refresh)
    $otherY=$other.TranslatePoint((New-Object Windows.Point(0,($other.ActualHeight/2))),$refresh).Y
    Assert ($update.IsKeyboardFocused) 'Update button receives real keyboard focus'
    Assert ([Math]::Abs($focused-$before) -le 1) 'Focus does not move Update text'
    Assert ([Math]::Abs($focused-$update.ActualHeight/2) -le 1 -and [Math]::Abs($focused-$otherY) -le 1) 'Both header labels remain vertically centered'
    Assert ($label.ActualHeight -le $update.ActualHeight-$update.Padding.Top-$update.Padding.Bottom) 'Update label fits inside fixed button height'
    $preview.FindName('tabs').SelectedItem=$preview.FindName('tabLicense');$preview.UpdateLayout()
    $input=$preview.FindName('Company');$input.Text='Nội dung mẫu';$input.SelectAll()
    Assert ($input.SelectedText -ceq 'Nội dung mẫu' -and $input.Parent.Clip -is [Windows.Media.RectangleGeometry]) 'Rounded input retains native text editing and receives a size-aware clip'
    $preview.FindName('tabs').SelectedItem=$preview.FindName('tabSoftware');$preview.UpdateLayout()
    $picker=$preview.FindName('cbProduct');[void]$picker.Items.Add('Office A');[void]$picker.Items.Add('Office B');$picker.SelectedIndex=1
    $preview.Dispatcher.Invoke([Action]{},[Windows.Threading.DispatcherPriority]::ApplicationIdle)
    [void]$picker.Focus();$picker.IsDropDownOpen=$true;$preview.UpdateLayout()
    $preview.Dispatcher.Invoke([Action]{},[Windows.Threading.DispatcherPriority]::ApplicationIdle)
    Assert ($picker.SelectedItem -eq 'Office B') 'Rounded selector retains native selection'
    Assert ($picker.IsLoaded -and $picker.IsDropDownOpen) ("Rounded selector popup opens after Loaded; loaded=$($picker.IsLoaded), open=$($picker.IsDropDownOpen), visible=$($picker.IsVisible)")
    $picker.IsDropDownOpen=$false
    $key=$preview.FindName('tbOffKey')
    $frame=$key.Parent
    while($frame -and $frame.Tag -cne 'RoundedClip'){$frame=[Windows.Media.VisualTreeHelper]::GetParent($frame)}
    Assert ($null -ne $frame) 'Office key uses a rounded frame'
    [void]$update.Focus();$preview.UpdateLayout()
    Assert-RoundedCornerPixels $frame
    [void]$key.Focus();$preview.UpdateLayout()
    Assert-RoundedCornerPixels $frame


} finally {$preview.Close()}
$selected = Get-OffSel
Assert ($selected.Id -eq 'HomeBusiness2024Retail' -and $selected.Arch -eq '64' -and $selected.Langs.Count -eq 2) 'Office defaults preserved'
$rb32.IsChecked = $true
Assert ((Get-OffSel).Arch -eq '32') 'WPF architecture choice reaches Office selection'
$languageChoices[0].IsChecked = $false
Assert (((Get-OffSel).Langs -join ',') -eq 'en-us') 'WPF language selection reaches Office options'
Assert ($basicAppChoices.Count -eq 12) 'All existing apps retained plus UltraViewer'
$ultraChoice=@($basicAppChoices|Where-Object {$_.Tag.Name -eq 'UltraViewer'})
Assert ($ultraChoice.Count -eq 1 -and $ultraChoice[0].Tag.Source -eq 'Official' -and $ultraChoice[0].Tag.Version -eq '6.6.133' -and -not $ultraChoice[0].IsChecked) 'UltraViewer is optional and uses the chosen official version'
foreach ($node in $markup.SelectNodes('//*[@x:Name and not(ancestor::*[local-name()="ControlTemplate"])]', $ns)) {
    $name = $node.GetAttribute('Name', 'http://schemas.microsoft.com/winfx/2006/xaml')
    Assert ($null -ne $main.FindName($name)) "XAML control $name resolves"
}
# Report settings actions use an isolated directory, never the checkout's identity.
$identityFixture=Join-Path ([IO.Path]::GetTempPath()) ('tm-settings-ui-'+[guid]::NewGuid().ToString('N'))
$previousReportDirectory=$DirBB
try{
    $DirBB=$identityFixture
    $Company.Text='Đơn vị kiểm tra';$Address.Text='Địa chỉ kiểm tra';$Phone.Text='0123';$Technician.Text='Kỹ thuật viên kiểm tra'
    $main.FindName('btnSaveIdentity').RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
    $settingsPath=Join-Path $identityFixture 'BienBan-Config.json'
    $saved=[IO.File]::ReadAllText($settingsPath)|ConvertFrom-Json
    Assert ($saved.Company -ceq 'Đơn vị kiểm tra') 'Save button persists edited settings without exporting a report'
    $Address.Text='';$Phone.Text=''
    $main.FindName('btnSaveIdentity').RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
    $saved=[IO.File]::ReadAllText($settingsPath)|ConvertFrom-Json
    Assert ($saved.Address -ceq '' -and $saved.Phone -ceq '' -and $saved.Company -ceq 'Đơn vị kiểm tra') 'Save button persists cleared fields while retaining other values'
    $logoFixture=Join-Path $identityFixture 'Logo.svg'
    [IO.File]::WriteAllText($logoFixture,'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10"><path d="M0 0H10V10H0Z"/></svg>')
    [IO.File]::WriteAllText((Join-Path $identityFixture 'customer-report.html'),'retained')
    Update-LogoPreview
    Assert ($main.FindName('btnRemoveLogo').IsEnabled -and $main.FindName('logoBox').Source) 'A stored logo enables the remove action and renders its preview'
    $before=[IO.File]::ReadAllText($settingsPath)
    $main.FindName('btnRemoveLogo').RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
    Assert (-not (Test-Path $logoFixture) -and -not $main.FindName('logoBox').Source -and -not $main.FindName('btnRemoveLogo').IsEnabled) 'Remove-logo button clears the stored file, preview and enabled state'
    Assert ([IO.File]::ReadAllText($settingsPath) -ceq $before -and (Test-Path (Join-Path $identityFixture 'customer-report.html'))) 'Remove-logo button preserves settings and existing reports'
}finally{$DirBB=$previousReportDirectory;if(Test-Path $identityFixture){Remove-Item $identityFixture -Recurse -Force}}
# Exercise both real handover dialogs and export handlers, without opening a browser.
$confirmationOutput=Join-Path ([IO.Path]::GetTempPath()) ('tm-confirm-ui-'+[guid]::NewGuid().ToString('N'))
$confirmationSupplier=[pscustomobject]@{Company='Supplier test';Address='';Phone='';Technician='Test tech'}
$confirmationSnapshot=[pscustomobject]@{Computer='TEST';Model='Model';Serial='Serial';CheckedAt=(Get-Date);Products=@([pscustomobject]@{Name='Windows 11 Pro';KeyTail='12345';Status='Đã kích hoạt'})}
function Start-Process{param($FilePath)$script:confirmationOpened=$FilePath}
try{
    foreach($kind in 'Retail','Company'){
        $confirm=New-DeployLicenseConfirmationWindow -Template $kind -Supplier $confirmationSupplier -CustomerName 'Test customer' -Snapshot $confirmationSnapshot -OutputDirectory $confirmationOutput
        Assert ($confirm.FindName('CompanyFields').Visibility.ToString() -eq $(if($kind -eq 'Company'){'Visible'}else{'Collapsed'})) "$kind shows only its relevant fields"
        $confirm.FindName('Export').RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
        Assert (-not $confirm.Tag.Path -and $confirm.FindName('Validation').Text) 'An unselected product cannot be confirmed'
        $confirm.Tag.Choices[0].Check.IsChecked=$true
        $confirm.FindName('Export').RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
        Assert ((Test-Path $confirm.Tag.Path) -and $script:confirmationOpened -eq $confirm.Tag.Path) "$kind export writes and opens its own document"
    }
    Assert (@(Get-ChildItem $confirmationOutput -File).Count -eq 2) 'Retail and company actions produce separate files'
}finally{Remove-Item Function:Start-Process;if(Test-Path $confirmationOutput){Remove-Item $confirmationOutput -Recurse -Force}}
$updater = . (Join-Path $PSScriptRoot 'Update-App.ps1') -Root (Split-Path -Parent $PSScriptRoot) -ValidateOnly
Assert ($updater -is [Windows.Window]) 'Updater is a native WPF Window'
foreach ($state in 'Available','Ready','Applying','Latest','History','Error','Complete','RollbackReady') {
    Set-UpdateView $state 'Test only'
    $view = Get-DeployUpdateView $state
    Assert ($updater.FindName('Primary').Content -ceq $view.primary) "$state primary action shown correctly"
    Assert ($updater.FindName('Primary').IsEnabled -eq (-not $view.busy)) "$state correctly enables actions"
}
Set-UpdateView 'Applying' 'Test only'
Assert (-not $updater.FindName('Cancel').IsEnabled) 'Apply cannot be interrupted by Close button'
$precheck = . (Join-Path (Split-Path -Parent $PSScriptRoot) 'FixClone/Master-Preflight.ps1') -AfterClone -ValidateOnly
Assert ($precheck -is [Windows.Window] -and $null -ne $precheck.FindName('CleanDesktop')) 'Native WPF Sysprep/desktop preflight loads without running deployment'
Set-UpdateView 'Complete' 'Hoàn tất'
Assert ($updater.FindName('Cancel').Visibility -eq 'Collapsed' -and $updater.FindName('Primary').Content -eq 'Đóng và mở ứng dụng') 'Completed update has exactly one Close button'
Assert ($updater.FindName('ChoosePackage').Visibility -eq 'Collapsed') 'Offline installer is hidden after completion'
Assert ($null -ne $main.Icon -and $null -ne $updater.Icon) 'Application windows use TechMaster icon'
Assert ([TechMaster.DesktopIdentity]::CurrentId() -ceq 'TechMaster.Deploy') 'PowerShell host uses TechMaster taskbar identity'
$dialog=New-DeployConfirmWindow 'Test' 'Cài đặt bản cập nhật' 'Cài đặt' -Danger
Assert ($dialog.FindName('Confirm').Content -eq 'Cài đặt' -and $dialog.FindName('Cancel').IsDefault -and $dialog.Tag -eq $false) 'Styled confirmation defaults to Cancel'
Assert ($dialog.FindName('Input').Visibility -eq 'Collapsed') 'Destructive confirmation requires no typed phrase'
$dialog.FindName('Confirm').RaiseEvent((New-Object Windows.RoutedEventArgs([Windows.Controls.Button]::ClickEvent)))
Assert ($dialog.Tag -eq $true) 'Confirm button returns explicit consent'
$dialog=New-DeployConfirmWindow 'Test' 'Thông báo' 'Đóng' -Information
Assert ($dialog.FindName('Cancel').Visibility -eq 'Collapsed' -and $dialog.FindName('Confirm').IsDefault) 'Information dialog shows one Close button'
$dialog.Close()
$diag=Import-DeployWindow (Join-Path $PSScriptRoot 'DiagnosticsWindow.xml')
$size=New-Object Windows.Size(760,590);$diag.Content.Measure($size);$diag.Content.Arrange((New-Object Windows.Rect($size)));$diag.UpdateLayout()
$heights=@('Export','Copy','Close'|ForEach-Object{$diag.FindName($_).ActualHeight})
Assert ($null -ne $diag.FindName('Heading') -and $heights[0] -gt 0 -and $heights[0] -eq $heights[1] -and $heights[1] -eq $heights[2]) "Diagnostic Export / Copy / Close buttons share one height ($($heights -join '/'))"
$diag.Close()
. (Join-Path $PSScriptRoot 'AV.Repair.UI.ps1')
$fakeReport=[pscustomobject]@{Defender=[pscustomobject]@{Mode='Normal'};AllowedIds=@('1');Exclusions=@('D:\');Infector=@('AppInit_DLLs đang nạp: x');Detections=@([pscustomobject]@{Threat='Virus:Win32/Floxif.H';Files=@([pscustomobject]@{Path='D:\a.exe';Present=$true})});Drives=@([pscustomobject]@{Drive='G:'})}
$repair=New-DeployAvRepairWindow $fakeReport
$size=New-Object Windows.Size(860,700);$repair.Content.Measure($size);$repair.Content.Arrange((New-Object Windows.Rect($size)));$repair.UpdateLayout()
$boxes=@($repair.Tag.Boxes)
Assert ($boxes.Count -ge 8 -and -not ($boxes|Where-Object{$_.Tag.Id -eq 'OfflineScan'}).IsChecked -and ($boxes|Where-Object{$_.Tag.Id -eq 'Quarantine'}).IsChecked) 'Repair window lists the plan; offline scan unchecked, quarantine pre-selected'
foreach($b in $boxes){$b.IsChecked=$false}
$repair.FindName('Recommended').RaiseEvent((New-Object Windows.RoutedEventArgs([Windows.Controls.Button]::ClickEvent)))
Assert (@($boxes|Where-Object IsChecked).Count -eq @($boxes|Where-Object{$_.Tag.Recommended}).Count) 'Select recommended restores the default selection without running anything'
$h=@('OpenLog','Recommended','Run','Close'|ForEach-Object{$repair.FindName($_).ActualHeight})
Assert ($h[0] -gt 0 -and ($h|Sort-Object -Unique).Count -eq 1) "Repair window buttons share one height ($($h -join '/'))"
$repair.Close()
$root=Split-Path -Parent $PSScriptRoot
$office= . (Join-Path $root 'Office/Office-Cleanup.ps1') -Mode Inspect -ValidateOnly
Assert ($office -is [Windows.Window] -and $office.FindName('Keys').IsReadOnly -and -not $office.FindName('DeleteKeys').IsEnabled) 'Office inventory UI is read-only in Inspect mode'
$rescue= . (Join-Path $root 'Office/Office-Rescue.ps1') -Path 'C:\Docs\a.docx' -ValidateOnly
foreach($scale in 1.0,1.5){$size=New-Object Windows.Size((1000/$scale),(740/$scale));$rescue.Content.Measure($size);$rescue.Content.Arrange((New-Object Windows.Rect($size)));$rescue.UpdateLayout()
    Assert ($rescue.FindName('Inspect').IsEnabled -and -not $rescue.FindName('Cancel').IsEnabled -and -not $rescue.FindName('CopyReport').IsEnabled -and -not $rescue.FindName('SaveReport').IsEnabled -and $rescue.FindName('Report').IsReadOnly) "Office Rescue opens idle and read-only at scale $scale"
    # The 40 DIP input frame is applied at load time and checked by App/Test-DesignRules.ps1 for this window.
    Assert ($rescue.FindName('FilePath').Text -eq 'C:\Docs\a.docx' -and $rescue.FindName('FilePath').Parent -is [Windows.Controls.Border] -and $null -eq $rescue.FindName('Browse')) "Office Rescue keeps the pasted path in a framed input and has no file picker at scale $scale"}
$rescue.Close()
& (Join-Path $root 'Office/Test-OfficeRescue.ps1')
$ultra= . (Join-Path $root 'FixClone/UltraViewer-Reset.ps1') -ValidateOnly
Assert ($ultra -is [Windows.Window] -and $null -ne $ultra.FindName('Restore')) 'UltraViewer UI loads with restore action; no identity mutation'
$keyboard= . (Join-Path $root 'FixClone/Fix-BanPhim.ps1') -ValidateOnly
Assert ($keyboard -is [Windows.Window]) 'Keyboard graphical choices load without changing input settings'
$master= . (Join-Path $root 'FixClone/Master-Preflight.ps1') -ValidateOnly
Assert ($master.FindName('CleanOfficeTrial').IsChecked -and $master.FindName('PrepareUltra').IsChecked -and -not $master.FindName('CleanWindowsSetupKey').IsChecked) 'Master preflight offers conservative trial cleanup and clone identity preparation'
$master.Close()
$windowsKeyView= . (Join-Path $root 'FixClone/Windows-SetupKey.ps1') -ValidateOnly
Assert ($windowsKeyView -is [Windows.Window] -and -not $windowsKeyView.FindName('Clean').IsEnabled -and -not $windowsKeyView.FindName('Restore').IsEnabled) 'Windows setup-key review requires inspection before any cleanup or undo is enabled'
$windowsKeyView.Close(); $keyboard.Close(); $ultra.Close(); $office.Close(); $precheck.Close()
$docs=New-DeployInfoWindow (Split-Path -Parent $PSScriptRoot) -Kind Changes
Assert ($docs -is [Windows.Window] -and $docs.FindName('Sections').Items.Count -ge 3 -and $docs.FindName('ContentTitle').Text -match 'Phiên bản') 'Changelog is readable in WPF with initial content'
$docs.Show();$docs.UpdateLayout()
$docs.FindName('Sections').SelectedIndex=1
Assert ($docs.FindName('ContentTitle').Text -eq $docs.FindName('Sections').SelectedItem.Heading) 'Choosing a release updates its content'
$guide=New-DeployInfoWindow (Split-Path -Parent $PSScriptRoot) -Kind Guide -Section 'Liên hệ / góp ý'
Assert ($guide.FindName('Sections').SelectedItem.Label -eq 'Liên hệ / góp ý' -and $guide.FindName('Notes').Items.Count -gt 0) 'Guide opens the requested contact topic'
Assert ($guide.FindName('ZaloLink').NavigateUri.AbsoluteUri -ceq 'https://zalo.me/0976852096' -and $guide.FindName('MailLink').NavigateUri.AbsoluteUri -ceq 'mailto:vienkendo@gmail.com') 'User-provided contact links are present without sending anything'
$docs.Close();$guide.Close()
$store=Join-Path ([IO.Path]::GetTempPath()) ('tm-manager-'+[guid]::NewGuid().ToString('N')+'/CustomApps.json')
$manager=New-DeployCustomAppsWindow $store $script:builtInBasicApps
$messageFn=${function:Show-DeployMessage}
function Show-DeployMessage([string]$message){throw ('Native UI action failed: '+$message)}
try{
    Assert ($manager -is [Windows.Window] -and $manager.FindName('Apps').Items.Count -eq 0) 'Custom-app manager opens without writing a catalog'
    $manager.Show();$manager.UpdateLayout()
    $manager.FindName('AppName').Text='Demo package';$manager.FindName('PackageId').Text='Example.Package'
    $manager.FindName('Save').RaiseEvent((New-Object Windows.RoutedEventArgs([Windows.Controls.Button]::ClickEvent)))
    Assert ((Test-Path -LiteralPath $store) -and @(Get-DeployCustomApps $store).Count -eq 1 -and $manager.Tag.Changed) 'Saving in the manager writes only the supplied local catalog'
    $manager.FindName('Provider').SelectedIndex=1
    Assert ($manager.FindName('LocalFields').Visibility -eq 'Visible') 'Choosing local installers shows the EXE/MSI fields'
}finally{Set-Item Function:Show-DeployMessage $messageFn;$manager.Close();if(Test-Path -LiteralPath (Split-Path -Parent $store)){Remove-Item -LiteralPath (Split-Path -Parent $store) -Recurse -Force}}
Set-DeployUpdateAvailability $true '9.0.0.0'
Assert ($main.FindName('UpdateBadge').Visibility -eq 'Visible' -and $main.FindName('headerUpdate').ToolTip -match '9.0.0.0') 'New update is represented by a red badge and accessible tooltip'
Set-DeployUpdateAvailability $false
Assert ($main.FindName('UpdateBadge').Visibility -eq 'Collapsed') 'Latest state hides the badge'
$window=$updater
$script:updateCompletionClosed=$false
$updater.Add_Closed({$script:updateCompletionClosed=$true})
Assert (-not $script:session.OpenApplication) 'Completion remains visible without automatically launching an app'
$updater.FindName('Primary').RaiseEvent((New-Object Windows.RoutedEventArgs([Windows.Controls.Button]::ClickEvent)))
Assert ($script:updateCompletionClosed -and $script:session.OpenApplication) 'Completion button closes the updater before requesting application launch'
$main.Close()
Write-Host "PASS: $checks native WPF assertions; Tổng quan and nine grouped pages, control binding, layout, Office defaults and updater states."
