param(
    [ValidateRange(1,64)][int]$FirstTask=1,
    [ValidateRange(1,64)][int]$LastTask=64
)
$ErrorActionPreference='Stop'
$repo=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../..'))
$planPath=Join-Path $repo 'docs/development/logs/experience122-formal-plan.json'
$plan=Get-Content -LiteralPath $planPath -Raw | ConvertFrom-Json
$planHash=(Get-FileHash -LiteralPath $planPath -Algorithm SHA256).Hash
$ledger=Join-Path $repo ('docs/development/logs/experience122-formal-execution-{0:D2}-{1:D2}.jsonl' -f $FirstTask,$LastTask)
if($LastTask -lt $FirstTask -or $plan.tasks.Count -ne 64 -or (Test-Path -LiteralPath $ledger)){throw 'Invalid range or existing evidence ledger.'}
function Assert-Hash122([string]$Relative,[string]$Hash) {
    $path=[IO.Path]::GetFullPath((Join-Path $repo $Relative))
    if(!$path.StartsWith($repo+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)){throw 'Manifest path escapes workspace.'}
    if((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ine $Hash){throw "Frozen input changed: $Relative"}
}
function Write-Ledger122($Entry) {
    Add-Content -LiteralPath $ledger -Encoding utf8 -Value ($Entry | ConvertTo-Json -Depth 6 -Compress)
}
Write-Ledger122 ([ordered]@{event='begin';utc=[DateTime]::UtcNow.ToString('o');plan_sha256=$planHash;first=$FirstTask;last=$LastTask})
for($index=$FirstTask-1;$index -lt $LastTask;$index++) {
    $task=$plan.tasks[$index]
    if($task.name -notmatch '^phys115-experience122-formal-(throttle|counter)-a0-[0-9]{2}$' -or $task.script -notin @('test_strategy122.gd','test_counterplay122.gd') -or $task.target -cne 'source' -or $task.budget -cne 'small' -or $task.timeout_seconds -ne 600 -or $task.report_only -ne $true -or $task.expected_row_count -lt 1 -or $task.expected_row_count -gt 16){throw 'Unexpected formal task contract.'}
    if((Get-FileHash -LiteralPath $planPath -Algorithm SHA256).Hash -cne $planHash){throw 'Manifest changed during execution.'}
    foreach($entry in $plan.source_fingerprints){Assert-Hash122 $entry.path $entry.sha256}
    foreach($entry in $plan.driver_sha256.PSObject.Properties){Assert-Hash122 $entry.Name $entry.Value}
    Assert-Hash122 'game/project.godot' $plan.project_settings_sha256
    $run=Join-Path $repo ('docs/development/logs/'+$task.name)
    if(Test-Path -LiteralPath $run){throw "Preserve existing formal run: $run"}
    Write-Ledger122 ([ordered]@{event='start';utc=[DateTime]::UtcNow.ToString('o');index=$index+1;name=$task.name})
    Write-Output ('START {0}/64 {1}' -f ($index+1),$task.name)
    & "$PSScriptRoot/run_phys115.ps1" -Name $task.name -Script $task.script -Target source -Budget small -ReportOnly -Extra $task.extra -TimeoutSeconds 600 | Out-Null
    if($LASTEXITCODE -ne 0){throw "Protected formal run failed: $($task.name)"}
    $receipt=Get-Content -LiteralPath "$run/receipt.json" -Raw | ConvertFrom-Json
    $report=Get-Content -LiteralPath "$run/report.json" -Raw | ConvertFrom-Json
    if($receipt.guardian_exit_zero -ne $true -or $receipt.unexpected_engine_error -ne $false -or $report.passed -isnot [bool] -or !$report.passed -or $report.complete -isnot [bool] -or !$report.complete -or $report.failures.Count -ne 0 -or $report.rows.Count -ne $task.expected_row_count -or $report.same_policy_checks.Count -ne $task.expected_identity_checks){throw "Incomplete formal evidence: $($task.name)"}
    $remaining=[Collections.Generic.List[object]]::new()
    foreach($row in $report.rows){$remaining.Add($row)}
    foreach($expected in $task.expected_rows) {
        $match=-1
        for($r=0;$r -lt $remaining.Count;$r++) {
            $equal=$true
            foreach($field in $expected.PSObject.Properties){
                $actual=$remaining[$r].PSObject.Properties[$field.Name]
                if($null -eq $actual -or $actual.Value -cne $field.Value){$equal=$false;break}
            }
            if($equal){$match=$r;break}
        }
        if($match -lt 0){throw "Missing expected paired row in $($task.name)"}
        $remaining.RemoveAt($match)
    }
    if($remaining.Count){throw 'Unplanned formal rows.'}
    Write-Ledger122 ([ordered]@{event='complete';utc=[DateTime]::UtcNow.ToString('o');index=$index+1;name=$task.name;rows=$report.rows.Count;wall_seconds=$report.wall_seconds;report_sha256=(Get-FileHash -LiteralPath "$run/report.json" -Algorithm SHA256).Hash})
    Write-Output ('DONE {0}/64 {1}: {2} rows, {3:N1}s' -f ($index+1),$task.name,$report.rows.Count,$report.wall_seconds)
}
Write-Ledger122 ([ordered]@{event='range_complete';utc=[DateTime]::UtcNow.ToString('o');first=$FirstTask;last=$LastTask})
