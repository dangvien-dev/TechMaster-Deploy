# Calibrates the private-field indicators used by Harness-G03.ps1 (Windows PowerShell 5.1).
$ProgressPreference='SilentlyContinue'
$flags=[Reflection.BindingFlags]'Instance,NonPublic'
function Read-Indicators($pipeline) {
    $parts=foreach($name in 'commandInvokedSynchronously','<EndInvokeAsyncResult>k__BackingField','isDisposed'){
        $value=[PowerShell].GetField($name,$flags).GetValue($pipeline)
        $name+'='+$(if($null -eq $value){'null'}elseif($value -is [bool]){[string]$value}else{'set'})
    }
    $parts -join ' | '
}
foreach($case in 'no-EndInvoke','with-EndInvoke'){
    $space=[RunspaceFactory]::CreateRunspace();$space.Open()
    $pipeline=[PowerShell]::Create();$pipeline.Runspace=$space;$null=$pipeline.AddScript('Start-Sleep -Milliseconds 100; 42')
    $async=$pipeline.BeginInvoke()
    while(-not $async.IsCompleted){Start-Sleep -Milliseconds 20}
    Start-Sleep -Milliseconds 200
    "$case completed: $(Read-Indicators $pipeline)"
    if($case -eq 'with-EndInvoke'){$output=@($pipeline.EndInvoke($async));"$case after EndInvoke (output=$output): $(Read-Indicators $pipeline)"}
    $pipeline.Dispose();$space.Dispose()
    "$case after Dispose: $(Read-Indicators $pipeline)"
}
