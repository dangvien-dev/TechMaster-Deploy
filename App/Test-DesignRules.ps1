# Checks the design rules in DESIGN.md on every WPF window of the app, laid out at 100 % and 150 % scale.
# Rules: (1) every CheckBox has a rounded box, (2) single-line inputs in rounded frames share one height,
# (3) inputs on the same row are top-aligned, (4) a button on an input's row has the input's height and top,
# (5) buttons on one line of a horizontal StackPanel / WrapPanel share height and top,
# (6) every displayed ScrollBar is slim, has a rounded thumb and no arrow buttons.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Wpf.Runtime.ps1')
$checks=0
function Assert($c,$m){if(-not $c){throw "FAIL: $m"};$script:checks++}
$root=Split-Path -Parent $PSScriptRoot
$files=@(foreach($folder in 'App','FixClone','Office','KichHoat','BienBan'){
    Get-ChildItem -LiteralPath (Join-Path $root $folder) -Filter '*.xml' -ErrorAction SilentlyContinue | Where-Object {
        $head=[IO.File]::ReadAllText($_.FullName);$head.TrimStart([char]0xFEFF).TrimStart().StartsWith('<Window')
    }
})
Assert ($files.Count -ge 15) "All app windows are found ($($files.Count))"
function Get-DeployLogicalItems($start) {
    $queue=New-Object Collections.Queue;$queue.Enqueue($start)
    while($queue.Count){
        $item=$queue.Dequeue();$item
        foreach($child in [Windows.LogicalTreeHelper]::GetChildren($item)){if($child -is [Windows.DependencyObject]){$queue.Enqueue($child)}}
    }
}
function Get-DeployInputFrames($field) {
    $frames=New-Object Collections.ArrayList
    $node=$field
    # Walk the whole logical tree so "exactly one wrapper" does not depend on nesting depth.
    while($node){
        $node=[Windows.LogicalTreeHelper]::GetParent($node)
        if($node -is [Windows.Controls.Border] -and $node.Tag -ceq 'RoundedClip'){[void]$frames.Add($node)}
    }
    return $frames.ToArray()
}
function Get-DeployInputFrameProblem($field) {
    # Empty when the input sits as the direct child of exactly one RoundedClip frame of the standard height.
    $frames=@(Get-DeployInputFrames $field)
    if($frames.Count -ne 1){return "must have exactly one RoundedClip wrapper (found $($frames.Count))"}
    # Import-DeployWindow re-parents the child as RoundedClip > Grid > Border 'RoundedContent' > input.
    $holder=[Windows.LogicalTreeHelper]::GetParent($field)
    if($holder -is [Windows.Controls.Border] -and $holder.Tag -ceq 'RoundedContent'){$holder=[Windows.LogicalTreeHelper]::GetParent([Windows.LogicalTreeHelper]::GetParent($holder))}
    if(-not [object]::ReferenceEquals($holder,$frames[0])){return 'must be the direct child of its RoundedClip wrapper'}
    if($frames[0].Height -ne $script:DeployInputHeight){return "frame height must be $($script:DeployInputHeight) (found $($frames[0].Height))"}
    return ''
}
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
function Test-DeployInputActualHeight($frame) {
    # The laid-out frame, not only its Height property, must be the standard height (MaxHeight or a style can hold it lower).
    return ([Math]::Abs($frame.ActualHeight-$script:DeployInputHeight) -lt 0.6)
}
# Self-check: the rule rejects an unwrapped, an indirectly wrapped, a double-wrapped (at any depth) and a wrongly sized input,
# and still treats a multiline TextBox as outside its scope.
$sample=[Windows.Markup.XamlReader]::Parse(@'
<StackPanel xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml">
 <TextBox x:Name="Bare"/>
 <Border Tag="RoundedClip" Height="40"><Grid><TextBox x:Name="Nested"/></Grid></Border>
 <Border Tag="RoundedClip"><Border Tag="RoundedClip" Height="40"><PasswordBox x:Name="Double"/></Border></Border>
 <Border Tag="RoundedClip" Height="32"><ComboBox x:Name="Short"/></Border>
 <Border Tag="RoundedClip" Height="40"><TextBox x:Name="Good"/></Border>
 <Border x:Name="Clipped" Tag="RoundedClip" Height="40" CornerRadius="8" BorderThickness="1"><TextBox x:Name="Rounded"/></Border>
 <Border x:Name="ClippedNested" Tag="RoundedClip" Height="40" CornerRadius="8" BorderThickness="1"><Grid><TextBox x:Name="RoundedNested"/></Grid></Border>
 <Border Tag="RoundedClip"><StackPanel><StackPanel><StackPanel><StackPanel><StackPanel><StackPanel><Border Tag="RoundedClip" Height="40"><TextBox x:Name="DeepDouble"/></Border></StackPanel></StackPanel></StackPanel></StackPanel></StackPanel></StackPanel></Border>
 <Border x:Name="Squeezed" Tag="RoundedClip" Height="40" MaxHeight="30"><TextBox/></Border>
 <Border x:Name="FullHeight" Tag="RoundedClip" Height="40"><TextBox/></Border>
 <TextBox x:Name="Notes" AcceptsReturn="True" TextWrapping="Wrap"/>
</StackPanel>
'@)
Assert ((Get-DeployInputFrameProblem $sample.FindName('Bare')) -like '*exactly one*(found 0)') 'Self-check: an input without a RoundedClip wrapper fails'
Assert ((Get-DeployInputFrameProblem $sample.FindName('Nested')) -like '*direct child*') 'Self-check: an input nested below its RoundedClip wrapper fails'
Assert ((Get-DeployInputFrameProblem $sample.FindName('Double')) -like '*exactly one*(found 2)') 'Self-check: an input inside two RoundedClip wrappers fails'
Assert ((Get-DeployInputFrameProblem $sample.FindName('Short')) -like '*height must be*') 'Self-check: an input frame of the wrong height fails'
Assert (-not (Get-DeployInputFrameProblem $sample.FindName('Good'))) 'Self-check: a correctly framed input passes'
Assert ((Get-DeployInputFrameProblem $sample.FindName('DeepDouble')) -like '*exactly one*(found 2)') 'Self-check: a second RoundedClip far above the input still fails'
$sample.Measure([Windows.Size]::new(600,2000));$sample.Arrange([Windows.Rect]::new(0,0,600,2000));$sample.UpdateLayout()
Assert (-not (Test-DeployInputActualHeight $sample.FindName('Squeezed'))) "Self-check: a frame held below 40 DIP by MaxHeight fails the actual height check ($($sample.FindName('Squeezed').ActualHeight))"
Assert (Test-DeployInputActualHeight $sample.FindName('FullHeight')) 'Self-check: a laid-out 40 DIP frame passes the actual height check'
Initialize-DeployRoundedBorder $sample.FindName('Clipped');Initialize-DeployRoundedBorder $sample.FindName('ClippedNested')
Assert (-not (Get-DeployInputFrameProblem $sample.FindName('Rounded'))) 'Self-check: a correctly framed input passes after runtime rounding'
Assert ((Get-DeployInputFrameProblem $sample.FindName('RoundedNested')) -like '*direct child*') 'Self-check: a nested input still fails after runtime rounding'
Assert (-not (Test-DeploySingleLineInput $sample.FindName('Notes'))) 'Self-check: a multiline TextBox is not a single-line input'
function Get-DeployButtonRowProblems($panel,$root) {
    # Buttons laid out on one line of a horizontal StackPanel / WrapPanel share their height and top edge.
    # A line is identified by the layout slot the panel gives each child: every child on one line gets the
    # same slot top, whatever its margin or VerticalAlignment, so a misaligned button is still compared.
    $lines=@{}
    foreach($button in @($panel.Children | Where-Object {$_ -is [Windows.Controls.Button] -and $_.ActualHeight -gt 0})){
        $top=$button.TranslatePoint([Windows.Point]::new(0,0),$root).Y
        $line=[Windows.Controls.Primitives.LayoutInformation]::GetLayoutSlot($button).Y.ToString('R',[Globalization.CultureInfo]::InvariantCulture)
        if(-not $lines.ContainsKey($line)){$lines[$line]=New-Object Collections.ArrayList}
        [void]$lines[$line].Add([pscustomobject]@{Name=if($button.Name){$button.Name}else{[string]$button.Content};Top=$top;Height=$button.ActualHeight})
    }
    foreach($line in $lines.Values){
        if($line.Count -lt 2){continue}
        $tops=@($line | ForEach-Object {$_.Top});$heights=@($line | ForEach-Object {$_.Height})
        $spread=([double]($tops | Measure-Object -Maximum).Maximum)-([double]($tops | Measure-Object -Minimum).Minimum)
        $heightSpread=([double]($heights | Measure-Object -Maximum).Maximum)-([double]($heights | Measure-Object -Minimum).Minimum)
        if($spread -ge 0.6 -or $heightSpread -ge 0.6){'buttons '+(($line | ForEach-Object {"'$($_.Name)' $([Math]::Round($_.Height,1)) @ $([Math]::Round($_.Top,1))"}) -join ', ')}
    }
}
$buttonSample=[Windows.Markup.XamlReader]::Parse(@'
<StackPanel xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation">
 <StackPanel Orientation="Horizontal"><Button Content="A" Padding="16,10" Margin="0,0,10,0"/><Button Content="B" Padding="16,10" Margin="0,0,10,8"/></StackPanel>
 <StackPanel Orientation="Horizontal"><Button Content="C" Padding="16,10" Margin="0,0,10,0"/><Button Content="D" Padding="16,10" Margin="0"/></StackPanel>
 <StackPanel Orientation="Horizontal"><Button Content="E" Height="40" Margin="0,0,0,1.2" VerticalAlignment="Top"/><Button Content="F" Height="40" Margin="0" VerticalAlignment="Center"/></StackPanel>
 <StackPanel Orientation="Horizontal"><Button Content="G" Height="40" Margin="0,0,0,1" VerticalAlignment="Top"/><Button Content="H" Height="40" Margin="0" VerticalAlignment="Center"/></StackPanel>
</StackPanel>
'@)
$buttonSample.Measure([Windows.Size]::new(600,400));$buttonSample.Arrange([Windows.Rect]::new(0,0,600,400));$buttonSample.UpdateLayout()
Assert (@(Get-DeployButtonRowProblems $buttonSample.Children[0] $buttonSample).Count -eq 1) 'Self-check: buttons on one row with different bottom margins fail'
Assert (@(Get-DeployButtonRowProblems $buttonSample.Children[1] $buttonSample).Count -eq 0) 'Self-check: buttons on one row with matching margins pass'
Assert (@(Get-DeployButtonRowProblems $buttonSample.Children[2] $buttonSample).Count -eq 1) 'Self-check: buttons on one row whose tops differ by exactly 0.6 DIP fail, whatever their alignment'
Assert (@(Get-DeployButtonRowProblems $buttonSample.Children[3] $buttonSample).Count -eq 0) 'Self-check: buttons on one row whose tops differ by 0.5 DIP pass'
function Get-DeployVisualItems($start) {
    $queue=New-Object Collections.Queue;$queue.Enqueue($start)
    while($queue.Count){
        $item=$queue.Dequeue();$item
        for($i=0;$i -lt [Windows.Media.VisualTreeHelper]::GetChildrenCount($item);$i++){$queue.Enqueue([Windows.Media.VisualTreeHelper]::GetChild($item,$i))}
    }
}
function Get-DeployScrollBarProblem($bar) {
    # Empty when a laid-out ScrollBar has the standard thickness, a rounded thumb and no line arrow buttons.
    $thickness=if($bar.Orientation -eq 'Vertical'){$bar.ActualWidth}else{$bar.ActualHeight}
    if([Math]::Abs($thickness-$script:DeployScrollBarThickness) -ge 0.6){return "thickness must be $($script:DeployScrollBarThickness) DIP (found $thickness)"}
    $items=@(Get-DeployVisualItems $bar)
    $lines=@([Windows.Controls.Primitives.ScrollBar]::LineUpCommand,[Windows.Controls.Primitives.ScrollBar]::LineDownCommand,[Windows.Controls.Primitives.ScrollBar]::LineLeftCommand,[Windows.Controls.Primitives.ScrollBar]::LineRightCommand)
    if(@($items | Where-Object {$_ -is [Windows.Controls.Primitives.RepeatButton] -and $lines -contains $_.Command}).Count){return 'must not show line arrow buttons'}
    $thumb=@($items | Where-Object {$_ -is [Windows.Controls.Primitives.Thumb]})[0]
    if(-not $thumb){return 'must have a thumb'}
    [void]$thumb.ApplyTemplate()
    $pill=$thumb.Template.FindName('Pill',$thumb)
    if($pill -isnot [Windows.Controls.Border] -or $pill.CornerRadius.TopLeft -le 0){return 'thumb must be rounded'}
    return ''
}
function New-DeployScrollSample([bool]$styled) {
    $sample=[Windows.Markup.XamlReader]::Parse(@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" Width="300" Height="200">
 <ScrollViewer VerticalScrollBarVisibility="Visible" HorizontalScrollBarVisibility="Visible"><Rectangle Width="900" Height="900" Fill="#E7EEF8"/></ScrollViewer>
</Window>
'@)
    if($styled){Initialize-DeployScrollBars $sample}
    $size=[Windows.Size]::new(300,200);$sample.Content.Measure($size);$sample.Content.Arrange([Windows.Rect]::new($size));$sample.UpdateLayout()
    return $sample
}
# Self-check: the rule rejects the default arrow-button scroll bars and accepts the runtime style on both orientations.
$plainBars=@(Get-DeployVisualItems (New-DeployScrollSample $false).Content | Where-Object {$_ -is [Windows.Controls.Primitives.ScrollBar]})
$styledBars=@(Get-DeployVisualItems (New-DeployScrollSample $true).Content | Where-Object {$_ -is [Windows.Controls.Primitives.ScrollBar]})
Assert ($plainBars.Count -eq 2 -and $styledBars.Count -eq 2) 'Self-check: the scroll sample shows a vertical and a horizontal ScrollBar'
foreach($bar in $plainBars){Assert (Get-DeployScrollBarProblem $bar) "Self-check: a default $($bar.Orientation) ScrollBar fails"}
foreach($bar in $styledBars){Assert (-not (Get-DeployScrollBarProblem $bar)) "Self-check: a styled $($bar.Orientation) ScrollBar passes ($(Get-DeployScrollBarProblem $bar))"}
$scrollBarsChecked=0
# Windows whose ScrollBar keeps its own style on purpose, named as 'file:nearest named ancestor of the bar'.
# The dark sidebar list of MainWindow has a light-on-dark thumb that the standard (light) style would not suit.
$ownScrollBarStyles=@('MainWindow.xml:Navigation')
function Get-DeployNamedOwner($element) {
    $node=$element
    while($node=[Windows.Media.VisualTreeHelper]::GetParent($node)){if($node -is [Windows.FrameworkElement] -and $node.Name){return $node.Name}}
    return ''
}
function Get-DeployRowKey($element) {
    # The Grid cell that holds the element: 'grid:row' plus its column. Fields stacked inside one cell are
    # separate rows and are not compared with each other; one field per cell in different columns is one row.
    $node=$element
    while($node){
        $parent=[Windows.LogicalTreeHelper]::GetParent($node)
        if($parent -is [Windows.Controls.Grid] -and $parent.ColumnDefinitions.Count -gt 1){return [pscustomobject]@{Row=([Runtime.CompilerServices.RuntimeHelpers]::GetHashCode($parent)).ToString()+':'+[Windows.Controls.Grid]::GetRow($node);Column=[Windows.Controls.Grid]::GetColumn($node)}}
        if($parent -isnot [Windows.Controls.StackPanel] -and $parent -isnot [Windows.Controls.Border]){return $null}
        $node=$parent
    }
    return $null
}
foreach($file in $files){
    $window=Import-DeployWindow $file.FullName
    try{
        $items=@(Get-DeployLogicalItems $window)
        foreach($box in @($items | Where-Object {$_ -is [Windows.Controls.CheckBox]})){
            [void]$box.ApplyTemplate()
            $frame=$box.Template.FindName('Box',$box)
            Assert ($frame -is [Windows.Controls.Border] -and $frame.CornerRadius.TopLeft -gt 0) "$($file.Name): CheckBox '$($box.Name)' has a rounded box"
        }
        $inputs=@($items | Where-Object {($_ -is [Windows.Controls.TextBox] -or $_ -is [Windows.Controls.PasswordBox] -or $_ -is [Windows.Controls.ComboBox]) -and (Test-DeploySingleLineInput $_)})
        $frames=New-Object Collections.ArrayList;$frameNames=@{}
        foreach($field in $inputs){
            $problem=Get-DeployInputFrameProblem $field
            Assert (-not $problem) "$($file.Name): single-line input '$($field.Name)' $problem"
            $frame=@(Get-DeployInputFrames $field)[0];[void]$frames.Add($frame);$frameNames[$frame]=$field.Name
        }
        $buttonRows=@($items | Where-Object {($_ -is [Windows.Controls.WrapPanel] -and $_.Orientation -eq 'Horizontal') -or ($_ -is [Windows.Controls.StackPanel] -and $_.Orientation -eq 'Horizontal')})
        $tabs=@($items | Where-Object {$_ -is [Windows.Controls.TabControl]})
        $pages=if($tabs.Count){@(0..($tabs[0].Items.Count-1))}else{@(0)}
        foreach($page in $pages){
            if($tabs.Count){$tabs[0].SelectedIndex=$page}
            foreach($scale in 1.0,1.5){
                $size=[Windows.Size]::new((1366/$scale),(900/$scale))
                $window.Content.Measure($size);$window.Content.Arrange([Windows.Rect]::new($size));$window.UpdateLayout()
                $shown=@($frames | Where-Object {$_.ActualHeight -gt 0})
                $rows=@{}
                foreach($frame in $shown){
                    Assert (Test-DeployInputActualHeight $frame) "$($file.Name): input '$($frameNames[$frame])' frame actual height must be $($script:DeployInputHeight) DIP at $scale (found $($frame.ActualHeight))"
                    $top=$frame.TranslatePoint([Windows.Point]::new(0,0),$window.Content).Y
                    $cell=Get-DeployRowKey $frame
                    if($cell){
                        if(-not $rows.ContainsKey($cell.Row)){$rows[$cell.Row]=@{}}
                        if(-not $rows[$cell.Row].ContainsKey($cell.Column)){$rows[$cell.Row][$cell.Column]=New-Object Collections.ArrayList}
                        [void]$rows[$cell.Row][$cell.Column].Add([pscustomobject]@{Top=$top;Height=$frame.ActualHeight})
                    }
                    $parent=[Windows.LogicalTreeHelper]::GetParent($frame)
                    if($parent -is [Windows.Controls.Grid]){
                        foreach($button in @($parent.Children | Where-Object {$_ -is [Windows.Controls.Button] -and $_.ActualHeight -gt 0 -and [Windows.Controls.Grid]::GetRow($_) -eq [Windows.Controls.Grid]::GetRow($frame)})){
                            $buttonTop=$button.TranslatePoint([Windows.Point]::new(0,0),$window.Content).Y
                            Assert ([Math]::Abs($button.ActualHeight-$frame.ActualHeight) -lt 0.6 -and [Math]::Abs($buttonTop-$top) -lt 0.6) "$($file.Name): button '$($button.Content)' matches the height and top of the input on its row at $scale (button $($button.ActualHeight) @ $buttonTop, input $($frame.ActualHeight) @ $top)"
                        }
                    }
                }
                foreach($bar in @(Get-DeployVisualItems $window.Content | Where-Object {$_ -is [Windows.Controls.Primitives.ScrollBar] -and $_.ActualWidth+$_.ActualHeight -gt 0})){
                    if(-not [object]::ReferenceEquals($bar.Style,$window.Resources[[Windows.Controls.Primitives.ScrollBar]])){
                        $owner="$($file.Name):$(Get-DeployNamedOwner $bar)"
                        Assert ($ownScrollBarStyles -contains $owner) "$($file.Name): ScrollBar under '$(Get-DeployNamedOwner $bar)' must use the standard style (or be listed in ownScrollBarStyles with a reason)"
                        continue
                    }
                    $problem=Get-DeployScrollBarProblem $bar
                    Assert (-not $problem) "$($file.Name): displayed $($bar.Orientation) ScrollBar $problem at $scale"
                    $scrollBarsChecked++
                }
                foreach($panel in $buttonRows){
                    foreach($problem in @(Get-DeployButtonRowProblems $panel $window.Content)){Assert $false "$($file.Name): $problem on one row must share height and top at $scale"}
                    $script:checks++
                }
                foreach($key in $rows.Keys){
                    $row=@($rows[$key].Values | Where-Object {$_.Count -eq 1} | ForEach-Object {$_[0]})
                    if($row.Count -lt 2){continue}
                    $tops=@($row | ForEach-Object {$_.Top});$heights=@($row | ForEach-Object {$_.Height})
                    $spread=([double]($tops | Measure-Object -Maximum).Maximum)-([double]($tops | Measure-Object -Minimum).Minimum)
                    $heightSpread=([double]($heights | Measure-Object -Maximum).Maximum)-([double]($heights | Measure-Object -Minimum).Minimum)
                    Assert ($spread -lt 0.6 -and $heightSpread -lt 0.6) "$($file.Name): inputs on one row share top and height at $scale (tops $($tops -join ', '); heights $($heights -join ', '))"
                }
            }
        }
    }finally{$window.Close()}
}
Assert ($scrollBarsChecked -gt 0) 'At least one displayed ScrollBar was checked in the app windows'
Write-Host "PASS: $checks design rule assertions on $($files.Count) windows; rounded check boxes, input height, same-row alignment of inputs and buttons, button rows, scroll bars ($scrollBarsChecked checked)."
