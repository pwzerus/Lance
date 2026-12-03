param([string]$Report = '')
$ErrorActionPreference = 'Stop'
# Parse and invoke only the argument validator, never launch the guardian or engine.
$repo = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../..'))
$tokens = $null; $parseErrors = $null
$ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repo 'Start-MemoryBound.ps1'), [ref]$tokens, [ref]$parseErrors)
if ($parseErrors.Count) { throw 'Guardian PowerShell parse failed.' }
$definition = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Assert-LongQa122Arguments' }, $true)
if ($null -eq $definition) { throw 'Missing bounded QA validator.' }
. ([scriptblock]::Create($definition.Extent.Text))
$driver = Join-Path $repo 'game/tests/test_play087.gd'
$base = '--path "' + (Join-Path $repo 'game') + '" --script "' + $driver + '"'
$tail = ' -- --test-profile --long-qa122 --seconds=1800'
$cases = @(
    @{name='ordinary real rendering'; arguments=$base+$tail; accept=$true},
    @{name='quoted markers'; arguments=$base+' -- "--test-profile" "--long-qa122" "--seconds=1800"'; accept=$true},
    @{name='missing separator'; arguments=$base+' --test-profile --long-qa122 --seconds=1800'; accept=$false},
    @{name='wrong actual driver'; arguments='--script other.gd'+$tail+' --script "'+$driver+'"'; accept=$false},
    @{name='duplicate driver'; arguments=$base+' --script "'+$driver+'"'+$tail; accept=$false},
    @{name='short script alias'; arguments='-s "'+$driver+'"'+$tail; accept=$false},
    @{name='missing QA marker'; arguments=$base+' -- --long-qa122 --seconds=1800'; accept=$false},
    @{name='duplicate QA marker'; arguments=$base+$tail+' --test-profile'; accept=$false},
    @{name='duplicate duration'; arguments=$base+$tail+' --seconds=1800'; accept=$false},
    @{name='unbounded duration'; arguments=$base+' -- --test-profile --long-qa122 --seconds=0'; accept=$false},
    @{name='short substitute'; arguments=$base+' -- --test-profile --long-qa122 --seconds=60'; accept=$false}
)
foreach ($flag in @('--headless','--editor','--export-release Windows','--disable-render-loop','--fixed-fps 60','--fixed-fps=60','--write-movie out.avi','--time-scale 2')) {
    $cases += @{name=$flag; arguments=$base+' '+$flag+$tail; accept=$false}
}
$rows = foreach ($case in $cases) {
    $accepted = $true; $reason = ''
    try { Assert-LongQa122Arguments $case.arguments $driver } catch { $accepted=$false; $reason=$_.Exception.Message }
    [ordered]@{name=$case.name; expected=$case.accept; accepted=$accepted; passed=($accepted -eq $case.accept); rejection=$reason}
}
$failures = @($rows | Where-Object { !$_.passed })
$output = [ordered]@{passed=($failures.Count -eq 0); rows=$rows; scope='Argument parsing only. No engine, real-time render or memory-runtime claim.'}
if ($Report) {
    if (Test-Path -LiteralPath $Report) { throw 'Preserve prior argument-validation evidence.' }
    [IO.File]::WriteAllText($Report, ($output | ConvertTo-Json -Depth 5), [Text.UTF8Encoding]::new($false))
}
Write-Output ('Long QA argument cases: {0}; failures: {1}' -f $rows.Count,$failures.Count)
if ($failures.Count) { throw ($failures | ConvertTo-Json -Compress) }
