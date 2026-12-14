param(
    [Parameter(Mandatory)][ValidatePattern('^[a-z0-9-]+$')][string]$Label,
    [ValidateRange(1,96)][int]$Batches = 1,
    [ValidateRange(0,200)][int]$Offset = 0,
    [ValidateRange(60,540)][int]$Seconds = 540,
    [switch]$Rules,
    [string]$Bundle = ''
)
$ErrorActionPreference='Stop'
$repo = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../..'))
$engine = "$repo/tools/godot-4.5.1/Godot_v4.5.1-stable_win64.exe"
$mount = "--path `"$repo/game`""
if ($Bundle) {
    & "$repo/launcher/Verify-Package.ps1" -Directory $Bundle
    $engine = "$Bundle/runtime/LanceAndLaurel.exe"
    $mount = "--main-pack `"$Bundle/runtime/LanceAndLaurel.pck`""
}
$base = "$repo/logs/exp131-$Label"
if (Test-Path -LiteralPath $base) {throw 'Use a fresh evidence folder.'}
New-Item -ItemType Directory -Path $base | Out-Null
$sleepRetries = 0
$elapsed = 0.0
$matches = 0
for ($i=0; $i -lt $Batches; $i++) {
    $number = $Offset+$i
    $folder = "$base/$number"
    $arguments = "$mount --audio-driver Dummy --script `"$PSScriptRoot/test_expedition_live131.gd`" --log-file `"$folder.log`" -- --test-profile --folder=`"$folder`" --seconds=$Seconds --batch=$number"
    $flags = @{ IsolatedDesktop=$true; LeanRenderStartup123=$true }
    if ($Rules) {
        $flags = @{ HeadlessDiagnostics=$true; LeanHeadlessStartup123=$true }
        $arguments = '--headless ' + $arguments.Replace('test_expedition_live131.gd','test_expedition_rules131.gd')
    }
    $attempt = 0
    do {
        try {
            & "$repo/Start-MemoryBound.ps1" @flags -Executable $engine -Arguments $arguments -MemoryLog "$folder-memory.log" -TimeoutSeconds ($Seconds+50) | Out-Null
            break
        } catch {
            if ($_.Exception.Message -notlike '*Insufficient launch budget*' -or $attempt -ge 16) {throw}
            $attempt++
            Start-Sleep -Seconds 15
        }
    } while ($true)
    if ($LASTEXITCODE -in @(124,125) -and $sleepRetries -lt 16) {
        # Suspended Windows timers can jump by hours. Never bill a suspended
        # batch as active play; preserve it separately and redo its seed.
        $sleepRetries++
        $base = "$repo/logs/exp131-$Label-resume$sleepRetries"
        New-Item -ItemType Directory -Path $base | Out-Null
        if ($LASTEXITCODE -eq 125) {Start-Sleep -Seconds 25}
        $i--
        continue
    }
    if ($LASTEXITCODE -ne 0) {throw "Engine stopped in batch $number ($LASTEXITCODE)"}
    $log = Get-Content "$folder.log" -Raw -Encoding utf8
    $memory = Get-Content "$folder-memory.log" -Raw
    $report = Get-Content "$folder/report.json" -Raw -Encoding utf8 | ConvertFrom-Json
    if ($log -match 'SCRIPT ERROR|ERROR:' -or (!$Rules -and $memory -notmatch 'QA_DESKTOP_CLOSED=True') -or !$report.passed -or $report.wall_seconds -lt $Seconds -or $report.matches -lt 1) {throw "Review batch $number"}
    $elapsed += $report.wall_seconds
    $matches += $report.matches
    Write-Output "Batch $number verified. Total $elapsed seconds, $matches matches."
}
