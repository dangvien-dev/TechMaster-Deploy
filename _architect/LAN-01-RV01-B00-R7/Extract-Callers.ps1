param(
    [Parameter(Mandatory)][string]$Root,
    # Comma-separated helper names (pwsh -File passes every argument as one string).
    [Parameter(Mandatory)][string]$Helper
)
# R5/R6 F-02: caller inventory from the PowerShell AST and token stream (no execution of product code).
# Records definitions, literal invocations, dynamic invocation/loading, alias creation,
# runspace AddCommand/AddScript, string literals and comments that mention a helper name.
# Embedded worker code passed as a string constant to Start-DeployWork / Start-UiWork is parsed
# as its own unit (same rule as R3 Extract-Ast.ps1) so calls inside it are commands, not strings.

$ErrorActionPreference = 'Stop'
$helperNames = @($Helper -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
$names = @($helperNames | ForEach-Object { $_.ToLowerInvariant() })
$pattern = '(?<![\w-])(' + (($helperNames | ForEach-Object { [regex]::Escape($_) }) -join '|') + ')(?![\w-])'
$dynamicCommands = @('invoke-expression', 'iex', 'invoke-command', 'icm')
$aliasCommands = @('new-alias', 'nal', 'set-alias', 'sal')
$dynamicMembers = @('create', 'invoke', 'invokereturnasis', 'invokescript', 'newscriptblock', 'addcommand', 'addscript')

function Get-Mention([string]$Text) {
    @([regex]::Matches($Text, $pattern, 'IgnoreCase') | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique)
}
function Get-OneLine([string]$Text) {
    $flat = ($Text -replace '\s+', ' ').Trim()
    if ($flat.Length -gt 160) { $flat.Substring(0, 160) + '…' } else { $flat }
}

$records = foreach ($file in Get-ChildItem -LiteralPath $Root -Recurse -Filter '*.ps1' -File) {
    $relative = [IO.Path]::GetRelativePath($Root, $file.FullName).Replace('\', '/')
    $tokens = $null
    $errors = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$tokens, [ref]$errors)
    if ($errors.Count) {
        [pscustomobject]@{ file = $relative; line = 0; column = 0; caller = '<script>'; context = ''
            kind = 'parse-error'; helper = ''; operand = ''; text = Get-OneLine ($errors.Message -join ', ') }
        continue
    }
    $units = [Collections.Generic.List[object]]::new()
    $units.Add([pscustomobject]@{ Ast = $ast; Tokens = $tokens; Offset = 0; Caller = '<script>'; Context = ''; Root = $true })
    $embeddedStrings = [Collections.Generic.HashSet[int]]::new()
    foreach ($command in $ast.FindAll({
        param($node)
        $node -is [System.Management.Automation.Language.CommandAst] -and
        $node.GetCommandName() -in @('Start-DeployWork', 'Start-UiWork')
    }, $true)) {
        $code = if ($command.CommandElements.Count -gt 1) { $command.CommandElements[1] } else { $null }
        if ($code -isnot [System.Management.Automation.Language.StringConstantExpressionAst]) {
            # R6 (Architect review 6144982851, F-02 blocker 1): worker code that is not a string literal
            # cannot be parsed here. Record it so the classifier marks it UNVERIFIED; never skip it.
            $owner = $command.Parent
            while ($owner -and $owner -isnot [System.Management.Automation.Language.FunctionDefinitionAst]) { $owner = $owner.Parent }
            [pscustomobject]@{ file = $relative; line = $command.Extent.StartLineNumber; column = $command.Extent.StartColumnNumber
                caller = if ($owner) { $owner.Name } else { '<script>' }; context = ''; kind = 'worker-dynamic'
                helper = ''; operand = if ($code) { $code.Extent.Text } else { '<missing>' }; text = Get-OneLine $command.Extent.Text }
            continue
        }
        $embeddedTokens = $null
        $embeddedErrors = $null
        $embedded = [System.Management.Automation.Language.Parser]::ParseInput($code.Value, [ref]$embeddedTokens, [ref]$embeddedErrors)
        if ($embeddedErrors.Count) {
            # Unparsed worker code is reported (UNVERIFIED for production files), never silently skipped.
            [pscustomobject]@{ file = $relative; line = $code.Extent.StartLineNumber; column = $code.Extent.StartColumnNumber
                caller = '<script>'; context = ''; kind = 'parse-error'; helper = ''; operand = ''
                text = Get-OneLine ($embeddedErrors.Message -join ', ') }
            continue
        }
        [void]$embeddedStrings.Add($code.Extent.StartOffset)
        $offset = $code.Extent.StartLineNumber - 1
        if ($code.StringConstantType -eq 'SingleQuotedHereString') { $offset++ }
        $owner = $command.Parent
        while ($owner -and $owner -isnot [System.Management.Automation.Language.FunctionDefinitionAst]) { $owner = $owner.Parent }
        $units.Add([pscustomobject]@{
            Ast = $embedded; Tokens = $embeddedTokens; Offset = $offset
            Caller = if ($owner) { $owner.Name } else { '<script>' }
            Context = "worker:$($command.Extent.StartLineNumber)"; Root = $false
        })
    }
    foreach ($unit in $units) {
        $position = {
            param($node)
            $caller = $unit.Caller
            $contexts = [Collections.Generic.List[string]]::new()
            if ($unit.Context) { $contexts.Add($unit.Context) }
            for ($parent = $node.Parent; $parent; $parent = $parent.Parent) {
                if ($parent -is [System.Management.Automation.Language.ScriptBlockExpressionAst]) {
                    $contexts.Add("scriptblock:$($parent.Extent.StartLineNumber + $unit.Offset)")
                }
                if ($caller -eq '<script>' -and $parent -is [System.Management.Automation.Language.FunctionDefinitionAst]) {
                    $caller = $parent.Name
                }
            }
            @{ file = $relative; line = $node.Extent.StartLineNumber + $unit.Offset; column = $node.Extent.StartColumnNumber
               caller = $caller; context = ($contexts -join ';') }
        }
        $emit = {
            param($node, [string]$Kind, [string]$Name, [string]$Operand)
            $at = & $position $node
            [pscustomobject]@{ file = $at.file; line = $at.line; column = $at.column; caller = $at.caller; context = $at.context
                kind = $Kind; helper = $Name; operand = $Operand; text = Get-OneLine $node.Extent.Text }
        }
        $commandNames = [Collections.Generic.HashSet[int]]::new()
        foreach ($node in $unit.Ast.FindAll({ $true }, $true)) {
            if ($node -is [System.Management.Automation.Language.FunctionDefinitionAst]) {
                if ($node.Name.ToLowerInvariant() -in $names) { & $emit $node 'definition' $node.Name $node.Name }
            } elseif ($node -is [System.Management.Automation.Language.CommandAst]) {
                $first = $node.CommandElements[0]
                $command = $node.GetCommandName()
                $literal = $first -is [System.Management.Automation.Language.StringConstantExpressionAst]
                if ($literal) { [void]$commandNames.Add($first.Extent.StartOffset) }
                $operator = [string]$node.InvocationOperator
                if (-not $literal -and $operator -in @('Ampersand', 'Dot')) {
                    $syntax = if ($operator -eq 'Dot') { 'dynamic-load' } else { 'dynamic-invocation' }
                    & $emit $node $syntax '' $first.Extent.Text
                } elseif ($command) {
                    $lower = $command.ToLowerInvariant()
                    if ($lower -in $names) {
                        $syntax = if ($operator -eq 'Ampersand') { 'invoke-literal' } elseif ($operator -eq 'Dot') { 'dot-literal' } else { 'command' }
                        & $emit $node $syntax $command $first.Extent.Text
                    } elseif ($operator -ne 'Dot' -and $lower.EndsWith('.ps1')) {
                        # R6 (F-02 blocker 2): a script run by name/path inherits the caller's functions.
                        & $emit $node 'script-invoke' '' $first.Extent.Text
                    } elseif ($operator -eq 'Dot') {
                        & $emit $node 'load' '' $first.Extent.Text
                    } elseif ($lower -eq 'import-module') {
                        & $emit $node 'load' '' $node.Extent.Text
                    } elseif ($lower -in $dynamicCommands) {
                        & $emit $node 'dynamic-command' '' $command
                    } elseif ($lower -in $aliasCommands) {
                        & $emit $node 'alias' '' $command
                    }
                }
            } elseif ($node -is [System.Management.Automation.Language.InvokeMemberExpressionAst]) {
                $member = $node.Member.Extent.Text.Trim("'", '"')
                if ($member.ToLowerInvariant() -in $dynamicMembers) {
                    & $emit $node 'dynamic-member' '' ($node.Expression.Extent.Text + '.' + $member)
                }
            }
        }
        foreach ($node in $unit.Ast.FindAll({
            param($item)
            $item -is [System.Management.Automation.Language.StringConstantExpressionAst] -or
            $item -is [System.Management.Automation.Language.ExpandableStringExpressionAst] -or
            $item -is [System.Management.Automation.Language.VariableExpressionAst]
        }, $true)) {
            if ($node -is [System.Management.Automation.Language.VariableExpressionAst]) {
                # $function:Name / ${function:Name} reads the function object without a command token.
                foreach ($name in Get-Mention $node.VariablePath.UserPath) { & $emit $node 'variable-reference' $name $node.VariablePath.UserPath }
                continue
            }
            if ($commandNames.Contains($node.Extent.StartOffset)) { continue }
            if ($unit.Root -and $embeddedStrings.Contains($node.Extent.StartOffset)) { continue }
            foreach ($name in Get-Mention $node.Value) { & $emit $node 'string-reference' $name $node.Value }
        }
        foreach ($token in $unit.Tokens) {
            if ($token.Kind -ne 'Comment') { continue }
            foreach ($name in Get-Mention $token.Text) {
                [pscustomobject]@{ file = $relative; line = $token.Extent.StartLineNumber + $unit.Offset
                    column = $token.Extent.StartColumnNumber; caller = ''; context = $unit.Context
                    kind = 'comment'; helper = $name; operand = ''; text = Get-OneLine $token.Text }
            }
        }
    }
}
ConvertTo-Json -InputObject @($records) -Depth 3 -Compress
