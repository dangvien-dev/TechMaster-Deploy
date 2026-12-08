#requires -Version 5.1
# Standalone UI prototype only. No product actions or system changes.
$ErrorActionPreference='Stop'
if ([Threading.Thread]::CurrentThread.ApartmentState -ne 'STA') { throw 'Run: powershell.exe -STA -NoProfile -ExecutionPolicy Bypass -File .\Run-Prototype.ps1' }
Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
[xml]$xaml=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TechMaster Deploy — Navigation Prototype" Width="1160" Height="800" MinWidth="820" MinHeight="460" WindowStartupLocation="CenterScreen" Background="#F3F6FB" FontFamily="Segoe UI" FontSize="14" Foreground="#10223F" UseLayoutRounding="True">
<Window.Resources>
 <Style x:Key="BaseButton" TargetType="Button"><Setter Property="Padding" Value="13,9"/><Setter Property="Margin" Value="0,0,8,8"/><Setter Property="BorderThickness" Value="0"/><Setter Property="Cursor" Value="Hand"/><Setter Property="Background" Value="#214674"/><Setter Property="Foreground" Value="White"/><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button"><Border x:Name="surface" Background="{TemplateBinding Background}" CornerRadius="8" Padding="{TemplateBinding Padding}"><ContentPresenter HorizontalAlignment="{TemplateBinding HorizontalContentAlignment}" VerticalAlignment="{TemplateBinding VerticalContentAlignment}"/></Border><ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="surface" Property="Opacity" Value=".84"/></Trigger><Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="surface" Property="BorderBrush" Value="#38BDF8"/><Setter TargetName="surface" Property="BorderThickness" Value="2"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
 <Style x:Key="TabButton" TargetType="Button" BasedOn="{StaticResource BaseButton}"><Setter Property="Background" Value="#E7EEF8"/><Setter Property="Foreground" Value="#183655"/><Setter Property="Margin" Value="0,0,6,0"/><Setter Property="MinHeight" Value="40"/></Style>
 <Style x:Key="SideButton" TargetType="Button" BasedOn="{StaticResource BaseButton}"><Setter Property="Background" Value="Transparent"/><Setter Property="Foreground" Value="#D6E4F4"/><Setter Property="HorizontalContentAlignment" Value="Left"/><Setter Property="Margin" Value="0,2"/></Style>
 <Style x:Key="CardBorder" TargetType="Border"><Setter Property="Background" Value="White"/><Setter Property="BorderBrush" Value="#DFE7F1"/><Setter Property="BorderThickness" Value="1"/><Setter Property="CornerRadius" Value="12"/><Setter Property="Padding" Value="14"/><Setter Property="Margin" Value="0,0,12,12"/></Style>
</Window.Resources>
<Grid><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/></Grid.RowDefinitions>
<Border Grid.Row="0" Background="#10223F" Padding="22,16"><DockPanel><StackPanel><TextBlock Text="TechMaster Deploy" Foreground="White" FontSize="22" FontWeight="SemiBold"/><TextBlock Text="Navigation Evolution — prototype độc lập" Foreground="#BED2E9" FontSize="12" Margin="0,5,0,0"/></StackPanel><TextBlock DockPanel.Dock="Right" Text="DEMO • Không thực thi tác vụ thật" Foreground="#BED2E9" VerticalAlignment="Center"/></DockPanel></Border>
<Grid Grid.Row="1"><Grid.ColumnDefinitions><ColumnDefinition Width="205"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
<Border Grid.Column="0" Background="#142B46" Padding="12"><DockPanel><TextBlock DockPanel.Dock="Top" Text="DANH MỤC" Foreground="#7F9AB8" FontSize="11" FontWeight="SemiBold" Margin="8,8,0,12"/><StackPanel x:Name="SideNav"/></DockPanel></Border>
<Grid Grid.Column="1" Margin="22,18,22,18"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/></Grid.RowDefinitions>
<StackPanel Grid.Row="0" Margin="0,0,0,12"><TextBlock x:Name="PageTitle" Text="Máy in &amp; Thiết bị" FontSize="24" FontWeight="SemiBold"/><TextBlock Text="Tab ngang theo nhóm; trạng thái được giữ trong phiên." Foreground="#526880" Margin="0,5,0,0"/><TextBlock x:Name="LayoutDiagnostics" Text="Layout diagnostics: đang đo..." Foreground="#71839A" FontSize="10" Margin="0,4,0,0" TextWrapping="Wrap"/></StackPanel>
<DockPanel Grid.Row="1" x:Name="TabArea" Margin="0,0,0,14"><Grid DockPanel.Dock="Right">
 <!-- DESIGN.md input frame: RoundedClip border, height 40; the clip radius is 8 minus the 1 DIP stroke. -->
 <Border x:Name="MoreFrame" Tag="RoundedClip" Width="116" Height="40" Margin="8,0,0,0" CornerRadius="8" BorderBrush="#C7D5E5" BorderThickness="1" Background="White" Visibility="{Binding Visibility, ElementName=MoreMenu}">
 <ComboBox x:Name="MoreMenu" BorderThickness="0" VerticalContentAlignment="Center" ToolTip="Chuyển nhanh tới tác vụ" AutomationProperties.Name="Thêm">
  <ComboBox.Clip><RectangleGeometry Rect="0,0,114,38" RadiusX="7" RadiusY="7"/></ComboBox.Clip>
  <!-- Item text is hidden by default and shown only when a ComboBoxItem ancestor resolves, so the closed box keeps only the fixed label. -->
  <ComboBox.ItemTemplate><DataTemplate><TextBlock x:Name="itemText" Text="{Binding}" Visibility="Hidden"/><DataTemplate.Triggers><DataTrigger Binding="{Binding IsEnabled, RelativeSource={RelativeSource AncestorType=ComboBoxItem}}" Value="True"><Setter TargetName="itemText" Property="Visibility" Value="Visible"/></DataTrigger></DataTemplate.Triggers></DataTemplate></ComboBox.ItemTemplate>
 </ComboBox>
 </Border>
 <TextBlock x:Name="MoreLabel" Text="Thêm" IsHitTestVisible="False" HorizontalAlignment="Left" VerticalAlignment="Center" Margin="18,0,0,0" Visibility="{Binding Visibility, ElementName=MoreMenu}"/>
</Grid><ScrollViewer x:Name="TabScroller" HorizontalScrollBarVisibility="Hidden" VerticalScrollBarVisibility="Disabled" CanContentScroll="False" PanningMode="HorizontalOnly"><StackPanel x:Name="TabButtons" Orientation="Horizontal"/></ScrollViewer></DockPanel>
<Border Grid.Row="2"><ScrollViewer x:Name="ContentScroller" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled"><StackPanel x:Name="ContentHost"/></ScrollViewer></Border>
</Grid></Grid></Grid></Window>
'@
$window=[Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml))
$sideNav=$window.FindName('SideNav');$pageTitle=$window.FindName('PageTitle');$tabArea=$window.FindName('TabArea');$tabScroller=$window.FindName('TabScroller');$tabButtons=$window.FindName('TabButtons');$moreMenu=$window.FindName('MoreMenu');$moreFrame=$window.FindName('MoreFrame');$contentHost=$window.FindName('ContentHost');$contentScroller=$window.FindName('ContentScroller');$layoutDiagnostics=$window.FindName('LayoutDiagnostics')
$groups=[ordered]@{
 'Tổng quan'=@()
 'Máy in & Thiết bị'=@('Thêm máy in IP','Máy in chia sẻ','Mặc định & A4','Dọn máy in')
 'Mạng & Chia sẻ'=@('Máy chia sẻ','Máy người dùng','Kết nối LAN')
 'Cấu hình Windows'=@('Ngày & số','Bàn phím / EVKey','Menu chuột phải','Ứng dụng mặc định')
 'Chẩn đoán & Sửa lỗi'=@('Fix Driver','Antivirus','Kiểm tra ứng dụng','Kết quả gần nhất','UltraViewer Diagnostic','Kiểm tra mạng','Kiểm tra máy in','Báo cáo chẩn đoán')
 'Cập nhật'=@()
}
$script:activeGroup='Máy in & Thiết bị';$script:activeTab=$null;$script:lastTabByGroup=@{}
function New-Text([string]$s,[double]$size=14,[string]$color='#10223F',[bool]$bold=$false){$t=New-Object Windows.Controls.TextBlock;$t.Text=$s;$t.FontSize=$size;$t.Foreground=$color;$t.TextWrapping='Wrap';if($bold){$t.FontWeight='SemiBold'};return $t}
function New-Card([string]$title,[string]$desc){$b=New-Object Windows.Controls.Border;$b.Style=$window.Resources['CardBorder'];$b.MinWidth=0;$p=New-Object Windows.Controls.StackPanel;[void]$p.Children.Add((New-Text $title 16 '#10223F' $true));$d=New-Text $desc 12 '#526880';$d.Margin='0,5,0,10';[void]$p.Children.Add($d);$a=New-Object Windows.Controls.Button;$a.Content='Mở tác vụ';$a.Style=$window.Resources['BaseButton'];$a.HorizontalAlignment='Left';$a.Tag=$title;$a.Add_Click({param($sender,$eventArgs);[System.Windows.MessageBox]::Show("Prototype: '$($sender.Tag)' chưa kết nối chức năng thật.","TechMaster Deploy")|Out-Null});[void]$p.Children.Add($a);$b.Child=$p;return $b}
$script:minCardWidth=320;$script:cardGap=12
function Write-LayoutDiagnostics {
 $source=[Windows.PresentationSource]::FromVisual($window)
 $scale=if($source){[Math]::Round($source.CompositionTarget.TransformToDevice.M11,2)}else{1.0}
 $viewport=$contentScroller.ViewportWidth
 if(!$script:cardGrid){$layoutDiagnostics.Text=("Layout: viewport {0:N0} DIP | scale {1}x | columns —" -f $viewport,$scale);return}
 $right=0.0
 foreach($card in $script:cardGrid.Children){$edge=$card.TranslatePoint([Windows.Point]::new($card.ActualWidth,0),$contentScroller).X;if($edge -gt $right){$right=$edge}}
 $fit=if($right -le $viewport+1){'OK'}else{'TRÀN'}
 $layoutDiagnostics.Text=("Layout: viewport {0:N0} DIP | grid {1:N0} DIP | scale {2}x | columns {3} | mép phải {4:N0} DIP | {5}" -f $viewport,$script:cardGrid.ActualWidth,$scale,$script:cardGrid.Columns,$right,$fit)
}
function Update-CardGridLayout {
 if($script:cardGrid -and $contentScroller.ActualWidth -gt 0){
  # ScrollViewer width does not depend on its content; ViewportWidth can lag one layout pass behind.
  # The grid has no fixed Width, so it always stretches to the current viewport.
  $usable=$contentScroller.ActualWidth-[Windows.SystemParameters]::VerticalScrollBarWidth
  $columns=if($usable -ge 2*($script:minCardWidth+$script:cardGap)){2}else{1}
  if($script:cardGrid.Columns -ne $columns){$script:cardGrid.Columns=$columns}
 }
 # Background priority runs after layout, so the diagnostics measure what is on screen.
 $window.Dispatcher.BeginInvoke([action]{Write-LayoutDiagnostics},[Windows.Threading.DispatcherPriority]::Background)|Out-Null
}
function Update-OverflowMenu {
 if($script:activeGroup -notin @('Máy in & Thiết bị','Mạng & Chia sẻ','Cấu hình Windows')){return}
 if($tabButtons.Children.Count -eq 0){$moreMenu.Visibility='Collapsed';return}
 $window.Dispatcher.Invoke([action]{},[Windows.Threading.DispatcherPriority]::Loaded)
 $tabButtons.Measure(([Windows.Size]::new([double]::PositiveInfinity,[double]::PositiveInfinity)))
 $total=0.0;$widths=@()
 foreach($b in $tabButtons.Children){$b.Measure(([Windows.Size]::new([double]::PositiveInfinity,[double]::PositiveInfinity)));$w=$b.DesiredSize.Width+6;$widths+=,$w;$total+=$w}
 $available=[Math]::Max(0,$tabArea.ActualWidth-8)
 $needsMore=$total -gt $available
 $moreMenu.Visibility=if($needsMore){'Visible'}else{'Collapsed'}
 if($needsMore){$available=[Math]::Max(0,$available-$moreFrame.Width-8)}
 $remaining=$available;$overflow=@()
 for($i=0;$i -lt $widths.Count;$i++){if($widths[$i] -le $remaining){$remaining-=$widths[$i]}else{$overflow+=([string]$tabButtons.Children[$i].Tag)}}
 $moreMenu.Items.Clear();foreach($item in $overflow){[void]$moreMenu.Items.Add($item)}
 if($moreMenu.SelectedItem -notin $overflow){$moreMenu.SelectedIndex=-1}
}
function Show-Content([string]$g,[string]$task){$contentHost.Children.Clear();$script:cardGrid=$null
 if($g -eq 'Tổng quan'){[void]$contentHost.Children.Add((New-Card 'Thông tin máy' 'Trang điều phối hiển thị trạng thái và thông tin thiết bị.'));[void]$contentHost.Children.Add((New-Card 'Lối vào nhanh' 'Điều hướng các nhóm chức năng chính từ sidebar.'));return}
 if($g -eq 'Cập nhật'){[void]$contentHost.Children.Add((New-Card 'Cập nhật TechMaster Deploy' 'Trang đơn không có tab con; thanh tab được ẩn.'));return}
 if($groups[$g].Count -gt 7){
  $grid=New-Object Windows.Controls.Primitives.UniformGrid;$grid.Columns=2;$grid.HorizontalAlignment='Stretch';$script:cardGrid=$grid
  foreach($n in $groups[$g]){[void]$grid.Children.Add((New-Card $n "Thẻ tác vụ trong nhóm $g."))}
  [void]$contentHost.Children.Add($grid);Update-CardGridLayout;return
 }
 [void]$contentHost.Children.Add((New-Card $task "Nội dung minh họa cho '$task' thuộc nhóm '$g'. Không gọi action handler sản phẩm."))
}
function Select-Task([string]$task){if(!$task){return};$script:activeTab=$task;$script:lastTabByGroup[$script:activeGroup]=$task
 foreach($b in $tabButtons.Children){if($b.Tag -eq $task){$b.Background='#214674';$b.Foreground='White';$b.FontWeight='SemiBold';$b.BringIntoView()}else{$b.Background='#E7EEF8';$b.Foreground='#183655';$b.FontWeight='Normal'}}
 $moreMenu.SelectedItem=$task;Show-Content $script:activeGroup $task
}
function Select-Group([string]$g){$script:activeGroup=$g;$pageTitle.Text=$g;$tasks=@($groups[$g]);$tabButtons.Children.Clear();$moreMenu.Items.Clear()
 if($tasks.Count -lt 2 -or $tasks.Count -gt 7){$tabArea.Visibility='Collapsed';$script:activeTab=$null;Show-Content $g $null}
 else{$tabArea.Visibility='Visible';foreach($task in $tasks){$b=New-Object Windows.Controls.Button;$b.Content=$task;$b.Tag=$task;$b.Style=$window.Resources['TabButton'];$b.Add_Click({param($sender,$eventArgs);Select-Task ([string]$sender.Tag)});[void]$tabButtons.Children.Add($b);[void]$moreMenu.Items.Add($task)}
 $chosen=$script:lastTabByGroup[$g];if(!$chosen -or $tasks -notcontains $chosen){$chosen=$tasks[0]};Select-Task $chosen;$window.Dispatcher.BeginInvoke([action]{Update-OverflowMenu;Update-CardGridLayout},[Windows.Threading.DispatcherPriority]::Loaded)|Out-Null}
 foreach($b in $sideNav.Children){if($b.Tag -eq $g){$b.Background='#284D79';$b.Foreground='White';$b.FontWeight='SemiBold'}else{$b.Background='Transparent';$b.Foreground='#D6E4F4';$b.FontWeight='Normal'}}
}
foreach($g in $groups.Keys){$b=New-Object Windows.Controls.Button;$b.Content=$g;$b.Tag=$g;$b.Style=$window.Resources['SideButton'];$b.Add_Click({param($sender,$eventArgs);Select-Group ([string]$sender.Tag)});[void]$sideNav.Children.Add($b)}
$moreMenu.Add_SelectionChanged({param($sender,$eventArgs);if($sender.SelectedItem -and [string]$sender.SelectedItem -ne $script:activeTab){Select-Task ([string]$sender.SelectedItem)}})
$tabScroller.Add_PreviewMouseWheel({param($sender,$eventArgs);if($eventArgs.Delta -ne 0){$sender.ScrollToHorizontalOffset([Math]::Max(0,$sender.HorizontalOffset-($eventArgs.Delta*0.8)));$eventArgs.Handled=$true}})
$tabScroller.Add_SizeChanged({param($sender,$eventArgs);Update-OverflowMenu})
$tabArea.Add_SizeChanged({param($sender,$eventArgs);Update-OverflowMenu})
$contentScroller.Add_SizeChanged({param($sender,$eventArgs);Update-CardGridLayout})
$contentScroller.Add_ScrollChanged({param($sender,$eventArgs);Update-CardGridLayout})
$window.Add_SizeChanged({param($sender,$eventArgs);Update-OverflowMenu;Update-CardGridLayout})
Select-Group $script:activeGroup
$window.Add_ContentRendered({Update-CardGridLayout;Update-OverflowMenu})
$window.ShowDialog()|Out-Null
