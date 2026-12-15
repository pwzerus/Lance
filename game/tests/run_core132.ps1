param(
    [Parameter(Mandatory)][ValidatePattern('^[a-z0-9-]+$')][string]$Label,
    [Parameter(Mandatory)][ValidateSet('inputs','journey','perf','controls','soak','posture','balance','gait','impacts','tactics','ladder','campaign','stride','trace','seat','reference','crossed','tracking','slots')][string]$Suite,
    [ValidatePattern('^c[0-9]+$')][string]$Candidate,
    [ValidateRange(1,12)][int]$Cycles=1,
    [ValidateRange(0,64)][int]$StartIndex=0,
    [ValidateRange(60,480)][int]$Seconds=150,
    [ValidateRange(0,60)][int]$WaitMinutes=6
)
# Each test gets a new process, QA profile, report and memory log. Do not
# retry a stopped test over its own evidence or count it as successful.
$ErrorActionPreference='Stop'
$repo=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../..'))
$root="$repo/logs/core132-$Label"
if(Test-Path -LiteralPath $root){throw "Evidence already exists: $root"}
New-Item -ItemType Directory -Path $root | Out-Null
$exe="$repo/tools/godot-4.5.1/Godot_v4.5.1-stable_win64.exe"
$mount="--path `"$repo/game`""
if($Candidate){
    $bundle="$repo/builds/LanceAndLaurel-v0.6.0-$Candidate"
    & "$repo/launcher/Verify-Package.ps1" -Directory $bundle
    $exe="$bundle/runtime/LanceAndLaurel.exe"
    $mount="--main-pack `"$bundle/runtime/LanceAndLaurel.pck`""
}
function Invoke-CoreTrial {
    param([string]$Name,[string]$Driver,[bool]$Render,[string]$Options='', [int]$Budget=180)
    $dir="$root/$Name"
    $flags=@{IsolatedDesktop=$true;LeanRenderStartup123=$true}
    $parameters="$mount --audio-driver Dummy --script `"$PSScriptRoot/test_$Driver.gd`" --log-file `"$dir.log`" -- --test-profile --folder=`"$dir`" --report=`"$dir-report.json`" $Options"
    if(!$Render){
        $parameters='--headless '+$parameters
        $flags=@{HeadlessDiagnostics=$true;LeanHeadlessStartup123=$true}
        if($Driver -eq 'impact117'){$parameters=$parameters.Replace("--folder=`"$dir`" ",'')}
    }
    $limit=[DateTime]::UtcNow.AddMinutes($WaitMinutes)
    while($true){
        try {
            & "$repo/Start-MemoryBound.ps1" @flags -Executable $exe -Arguments $parameters -MemoryLog "$dir-memory.log" -TimeoutSeconds $Budget | Out-Null
            break
        } catch {
            if($_.Exception.Message -notlike '*Insufficient launch budget*' -or [DateTime]::UtcNow -ge $limit){throw}
            Start-Sleep -Seconds 20
        }
    }
    $status=$LASTEXITCODE
    $memory=Get-Content "$dir-memory.log" -Raw
    if($status -ne 0 -or $memory -match 'STOP ' -or ($Render -and $memory -notmatch 'QA_DESKTOP_CLOSED=True')){throw "Check $Name, code $status"}
    $log=Get-Content "$dir.log" -Raw -Encoding utf8
    if($log -match 'SCRIPT ERROR|ERROR:|ObjectDB instances leaked|RID allocations'){throw "Engine errors in $Name"}
    $reports=@("$dir/report.json","$dir-report.json","$dir/input127.json") | Where-Object {Test-Path -LiteralPath $_}
    if(!$reports){throw "No report for $Name"}
    foreach($file in $reports){
        $result=Get-Content -LiteralPath $file -Raw -Encoding utf8 | ConvertFrom-Json
        if($null -eq $result -or $result.passed -eq $false -or $result.failures.Count -gt 0 -or $result.complete -eq $false){throw "Inspect $file"}
    }
    $receipt="$(Get-Date -Format o) $Name OK"
    Add-Content -LiteralPath "$root/verified.txt" -Value $receipt
    Write-Output $receipt
}
for($i=$StartIndex;$i -lt $StartIndex+$Cycles;$i++){
    switch($Suite){
        inputs {
            Invoke-CoreTrial "$i-touch" touch132 $false
            Invoke-CoreTrial "$i-progress" progress132 $false
            Invoke-CoreTrial "$i-layout" expedition_layout131 $false
            Invoke-CoreTrial "$i-exit" expedition_exit131 $false
        }
        journey {
            Invoke-CoreTrial "$i-store" expedition_ui131 $true
            Invoke-CoreTrial "$i-touch" touch132 $true
            Invoke-CoreTrial "$i-live" expedition_live131 $true "--seconds=$Seconds --batch=$($i+24)" ($Seconds+70)
        }
        controls {
            Invoke-CoreTrial "$i-touch" touch132 $true
            Invoke-CoreTrial "$i-mouse" input127 $true "--seconds=$Seconds --free-tier=1" ($Seconds+70)
        }
        gait {
            Invoke-CoreTrial "$i-gait" gait127 $false
            Invoke-CoreTrial "$i-ride" ride128 $false '' 500
        }
        posture {
            Invoke-CoreTrial "$i-pose" posture132 $false "--first=$($i*32) --count=32" 560
        }
        stride {
            Invoke-CoreTrial "$i-step" stride132 $true "--full --offset=$i --limit=1" 480
        }
        seat {
            Invoke-CoreTrial "$i-seat" seat132 $false "--first=$($i*60) --count=60" 500
        }
        ladder {
            $mode=@('arena','war')[$i%2]
            $first=2*[int][Math]::Floor($i/2)
            Invoke-CoreTrial "$i-$mode" ladder132 $false "--mode=$mode --first=$first --count=2" 580
        }
        campaign {
            $levels=@('1,2,3,4','9,10,11','22,23,24,25')[$i%3]
            $first=2*[int][Math]::Floor($i/3)
            Invoke-CoreTrial "$i-level" ladder132 $false "--levels=$levels --first=$first --count=2" 580
        }
        reference {
            $gear=@('light','heavy')[$i%2]
            $first=2*[int][Math]::Floor($i/2)
            Invoke-CoreTrial "$i-$gear" ladder132 $false "--levels=23,24,25,26 --gear=$gear --first=$first --count=2" 580
        }
        tracking {
            $kit=@('starter','french_light')[$i%2]
            $first=6*[int][Math]::Floor($i/2)
            Invoke-CoreTrial "$i-$kit" ladder132 $false "--mode=arena --kit=$kit --tiers=2 --first=$first --count=6" 490
        }
        slots {
            $slot=@('full','shield','horse','lance','armor','helmet','caparison')[$i%7]
            $first=12*[int][Math]::Floor($i/7)
            $options="--mode=arena --kit=french_light --tiers=2 --first=$first --count=12"
            if($slot -ne 'full'){$options+=" --revert-slot=$slot"}
            Invoke-CoreTrial "$i-$slot" ladder132 $false $options 490
        }
        crossed {
            $mode=@('arena','war')[$i%2]
            $first=132900+3*[int][Math]::Floor($i/2)
            Invoke-CoreTrial "$i-$mode" strategy122 $false "--strategies=sustained --mode=$mode --phase-pairs=both --cases=3 --first-seed=$first" 580
        }
        trace {
            $mode=@('arena','war')[$i%2]
            Invoke-CoreTrial "$i-$mode" timeline132 $true "--kit=heavy --mode=$mode --seconds=$Seconds --free-tier=2 --trace099 --capture-render" ($Seconds+75)
        }
        impacts {
            Invoke-CoreTrial "$i-impact" impact117 $false "--first=$($i*12) --count=12" 500
        }
        balance {
            $mode=@('arena','war')[$i%2]
            $first=122000+6*[int][Math]::Floor($i/2)
            Invoke-CoreTrial "$i-$mode" strategy122 $false "--strategies=sustained --mode=$mode --phase-pairs=alternating --cases=6 --first-seed=$first" 580
        }
        tactics {
            $mode=@('arena','war')[$i%2]
            # 3 seeds x 3 policies x both sides per bounded process. Four
            # batches cover each mode with both equipment weight strata.
            $first=123000+3*[int][Math]::Floor($i/2)
            Invoke-CoreTrial "$i-$mode" strategy122 $false "--strategies=cruise,late,early_release --mode=$mode --phase-pairs=alternating --cases=3 --first-seed=$first" 580
        }
        perf {
            foreach($kit in @('starter','heavy','steady','french_light','italian_plate','english_late')){
                Invoke-CoreTrial "$i-$kit" play087 $true "--kit=$kit --free-tier=$($i%4) --seconds=$Seconds --capture-render" ($Seconds+70)
            }
        }
        soak {
            $mode=@('arena','war')[$i%2]
            $kit=@('starter','heavy','steady','french_light','italian_plate','english_late')[$i%6]
            $tier=[int][Math]::Floor($i/2)%4
            Invoke-CoreTrial "$i-$mode-$kit" play087 $true "--mode=$mode --kit=$kit --free-tier=$tier --seconds=$Seconds --capture-render --ride-probe127" ($Seconds+70)
        }
    }
}
