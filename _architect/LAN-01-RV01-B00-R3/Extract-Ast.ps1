param([Parameter(Mandatory)][string]$Root)

$ErrorActionPreference = 'Stop'
$records = foreach ($file in Get-ChildItem -LiteralPath $Root -Recurse -Filter '*.ps1' -File) {
    $tokens = $null
    $errors = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile(
        $file.FullName, [ref]$tokens, [ref]$errors)
    if ($errors.Count) {
        throw ('{0}: {1}' -f $file.FullName, ($errors.Message -join ', '))
    }
    $units = @([pscustomobject]@{ Ast = $ast; Offset = 0; Caller = '<script>'; Context = '' })
    foreach ($command in $ast.FindAll({
        param($node)
        $node -is [System.Management.Automation.Language.CommandAst] -and
        $node.GetCommandName() -in @('Start-DeployWork','Start-UiWork')
    }, $true)) {
        $code = $command.CommandElements[1]
        if ($code -isnot [System.Management.Automation.Language.StringConstantExpressionAst]) { continue }
        $embeddedErrors = $null
        $embeddedTokens = $null
        $embedded = [System.Management.Automation.Language.Parser]::ParseInput(
            $code.Value, [ref]$embeddedTokens, [ref]$embeddedErrors)
        if ($embeddedErrors.Count) {
            throw ('{0}:{1}: {2}' -f $file.FullName, $code.Extent.StartLineNumber,
                ($embeddedErrors.Message -join ', '))
        }
        $offset = $code.Extent.StartLineNumber - 1
        if ($code.StringConstantType -eq 'SingleQuotedHereString') { $offset++ }
        $owner = $command.Parent
        while ($owner -and $owner -isnot [System.Management.Automation.Language.FunctionDefinitionAst]) {
            $owner = $owner.Parent
        }
        $units += [pscustomobject]@{
            Ast = $embedded
            Offset = $offset
            Caller = if ($owner) { $owner.Name } else { '<script>' }
            Context = "worker:$($command.Extent.StartLineNumber)"
        }
    }
    foreach ($unit in $units) {
        $nodes = $unit.Ast.FindAll({
            param($node)
            $node -is [System.Management.Automation.Language.CommandAst] -or
            $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -or
            $node -is [System.Management.Automation.Language.InvokeMemberExpressionAst] -or
            $node -is [System.Management.Automation.Language.CatchClauseAst] -or
            $node -is [System.Management.Automation.Language.UsingStatementAst]
        }, $true)
        foreach ($node in $nodes) {
            $caller = $unit.Caller
            $contexts = [Collections.Generic.List[string]]::new()
            if ($unit.Context) { $contexts.Add($unit.Context) }
            for ($parent = $node.Parent; $parent; $parent = $parent.Parent) {
                if ($parent -is [System.Management.Automation.Language.CatchClauseAst]) {
                    $contexts.Add("catch:$($parent.Extent.StartLineNumber + $unit.Offset)")
                }
                if ($parent -is [System.Management.Automation.Language.ScriptBlockExpressionAst]) {
                    $contexts.Add("scriptblock:$($parent.Extent.StartLineNumber + $unit.Offset)")
                }
                if ($caller -eq '<script>' -and
                    $parent -is [System.Management.Automation.Language.FunctionDefinitionAst]) {
                    $caller = $parent.Name
                }
            }
            $receiver = ''
            $operand = ''
            $target = ''
            switch ($node.GetType().Name) {
                'FunctionDefinitionAst' { $kind = 'definition'; $target = $node.Name }
                'CatchClauseAst' { $kind = 'catch'; $target = $node.CatchTypes.Extent.Text -join ', ' }
                'UsingStatementAst' { $kind = 'using'; $target = $node.Extent.Text }
                'InvokeMemberExpressionAst' {
                    $kind = 'member'
                    $target = $node.Member.Extent.Text
                    $receiver = $node.Expression.Extent.Text
                }
                'CommandAst' {
                    $kind = 'command'
                    $target = $node.GetCommandName()
                    $operand = $node.CommandElements[0].Extent.Text
                    if ($node.InvocationOperator -eq 'Dot') { $kind = 'dot-source' }
                    if ($node.InvocationOperator -eq 'Ampersand') { $kind = 'invoke' }
                    if ($target -in @('Import-Module','Add-Type')) { $kind = 'import' }
                }
            }
            [pscustomobject]@{
                file = [IO.Path]::GetRelativePath($Root, $file.FullName)
                line = $node.Extent.StartLineNumber + $unit.Offset
                column = $node.Extent.StartColumnNumber
                end = $node.Extent.EndLineNumber + $unit.Offset
                caller = $caller
                context = $contexts -join ';'
                kind = $kind
                target = $target
                receiver = $receiver
                operand = $operand
                source = if ($kind -notin @('definition','catch')) { $node.Extent.Text }
            }
        }
    }
}
ConvertTo-Json -InputObject @($records) -Depth 4 -Compress
