param(
    [Parameter(Mandatory)][ValidatePattern('^phys115-experience122-video[0-9a-z-]+$')][string]$Name,
    [Parameter(Mandatory)][ValidateRange(0,99)][int]$Index,
    [ValidateRange(0,3)][int]$Tier=0,
    [ValidateSet('head','body','opening')][string]$Target='opening',
    [ValidateSet('held','cruise','late','release')][string]$Pace='held',
    [ValidateSet('starter','heavy','fast','balanced')][string]$Kit='starter',
    [switch]$Brace
)
$ErrorActionPreference='Stop'
$repo=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../..'))
$run=Join-Path $repo ('docs/development/logs/'+$Name)
$results=Join-Path $run 'results'
$python='C:/Program Files/WindowsApps/OpenAI.CodexPrimaryRuntime.v26-1130-1169-0_26.1130.1169.0_x64__3k8sg7r9htsxt/dependencies/python/python.exe'
$ffmpeg=Join-Path $repo 'tools/media-qa/imageio_ffmpeg/binaries/ffmpeg-win-x86_64-v9.0.2.exe'
$audit=Join-Path $PSScriptRoot 'prepare_experience122_video.py'
foreach($tool in @($python,$ffmpeg,$audit)){if(!(Test-Path -LiteralPath $tool -PathType Leaf)){throw "Missing verified media tool: $tool"}}
if(Test-Path -LiteralPath $run){throw 'Preserve earlier evidence: video run already exists.'}
$extra="--first=$Index --count=1 --tier=$Tier --strategy=$Target --pace=$Pace --kit=$Kit"
if($Brace){$extra+=' --brace'}
& "$PSScriptRoot/run_phys115.ps1" -Name $Name -Script test_experience122_video.gd -Budget gpu -Extra $extra -TimeoutSeconds 180
if($LASTEXITCODE -ne 0){throw 'Protected capture failed; retain all frames.'}
$receipt=Get-Content -LiteralPath "$run/receipt.json" -Raw | ConvertFrom-Json
$report=Get-Content -LiteralPath "$results/report.json" -Raw | ConvertFrom-Json
if(!$receipt.guardian_exit_zero -or !$receipt.isolated_desktop_closed -or $receipt.unexpected_engine_error -or $report.passed -ne $true){throw 'Capture evidence failed; retain all frames.'}
& $python -B $audit prepare $results --prefix frames_encode | Out-Null
if($LASTEXITCODE -ne 0){throw 'Frame preparation failed; retain all frames.'}
$journal=@(Get-Content -LiteralPath "$results/frames.jsonl" | ForEach-Object {$_ | ConvertFrom-Json})
if($journal.Count -lt 2 -or $journal.Count -gt 840){throw 'Invalid bounded capture size.'}
$hitIndex=-1
$events=@($report.games[0].exchange)
for($i=0;$i -lt $events.Count;$i++){if($events[$i].type -eq 'hit'){$hitIndex=$i;break}}
$sample=$null
if($hitIndex -ge 0){$sample=$journal | Where-Object {$_.event_last_index -ge $hitIndex} | Select-Object -First 1}
$sampleKind='first_recorded_hit'
if($null -eq $sample){$sample=$journal[[int][Math]::Floor($journal.Count/2)];$sampleKind='middle_no_hit_in_capture'}
$sampleIndex=[int]$sample.index
$nativeResults=$results.Replace('\','/')
function Invoke-ProtectedMedia122 {
    param([string]$Label,[string]$MediaArguments,[int]$Seconds=120)
    $previousReport=$env:FFREPORT
    try {
        $env:FFREPORT='file='+($nativeResults+'/'+$Label+'.log').Replace(':','\:')+':level=32'
        & "$repo/Start-MemoryBound.ps1" -Executable $ffmpeg -Arguments ("-report "+$MediaArguments) -TimeoutSeconds $Seconds -MemoryLog "$run/$Label-memory.log" | Out-Null
        if($LASTEXITCODE -ne 0){throw "Protected $Label failed; retain all frames."}
        $guardian=Get-Content -LiteralPath "$run/$Label-memory.log" -Raw
        if($guardian -notmatch '(?m)^EXIT code=0 seconds='){throw "No normal exit from $Label; retain all frames."}
    } finally {$env:FFREPORT=$previousReport}
}
Invoke-ProtectedMedia122 'encode' ("-hide_banner -f concat -safe 0 -i `"$nativeResults/frames_encode.ffconcat`" -map 0:v -c:v ffv1 -level 3 -threads 2 -pix_fmt bgra -fps_mode vfr -enc_time_base 1:1000 -n `"$nativeResults/sequence_lossless.mkv`" -map 0:v -c:v libx264 -preset veryfast -crf 18 -pix_fmt yuv420p -bf 0 -threads 2 -fps_mode vfr -enc_time_base 1:1000 -video_track_timescale 1000 -movflags +faststart -n `"$nativeResults/review.mp4`"") 180
Invoke-ProtectedMedia122 'video_showinfo' ("-hide_banner -i `"$nativeResults/sequence_lossless.mkv`" -an -vf showinfo -f null -") 90
Invoke-ProtectedMedia122 'decode_first' ("-hide_banner -loglevel error -i `"$nativeResults/sequence_lossless.mkv`" -vf `"select=eq(n\,0)`" -frames:v 1 -n `"$nativeResults/decoded_first.png`"") 60
Invoke-ProtectedMedia122 'decode_sample' ("-hide_banner -loglevel error -i `"$nativeResults/sequence_lossless.mkv`" -vf `"select=eq(n\,$sampleIndex)`" -frames:v 1 -n `"$nativeResults/decoded_sample.png`"") 60
& $python -B $audit verify $results --prefix frames_encode --png '0=decoded_first.png' --png "$sampleIndex=decoded_sample.png" --showinfo "$results/video_showinfo.log" | Out-Null
if($LASTEXITCODE -ne 0){throw 'Lossless pixel/time verification failed; retain all frames.'}
$verified=Get-Content -LiteralPath "$results/frames_encode.verify.json" -Raw | ConvertFrom-Json
$journalHash=(Get-FileHash -LiteralPath "$results/frames.jsonl" -Algorithm SHA256).Hash
if($verified.passed -isnot [bool] -or $verified.passed -ne $true -or $verified.png_checks.Count -ne 2 -or $verified.pts_check.passed -isnot [bool] -or $verified.pts_check.passed -ne $true -or $verified.pts_check.decoded_frames -ne $journal.Count -or $verified.frame_index_sha256 -ine $journalHash){throw 'Missing complete successful pixel/time verification; retain all frames.'}
# Check the actual sharing copy as well; lossy colour is never compared as
# exact RGBA, but every preview frame must retain its sampled presentation time.
& $python -B $audit prepare $results --prefix preview_timing | Out-Null
if($LASTEXITCODE -ne 0){throw 'Preview timing preparation failed; retain all frames.'}
Invoke-ProtectedMedia122 'preview_showinfo' ("-hide_banner -i `"$nativeResults/review.mp4`" -an -vf showinfo -f null -") 90
& $python -B $audit verify $results --prefix preview_timing --showinfo "$results/preview_showinfo.log" | Out-Null
if($LASTEXITCODE -ne 0){throw 'Preview timestamp verification failed; retain all frames.'}
$previewCheck=Get-Content -LiteralPath "$results/preview_timing.verify.json" -Raw | ConvertFrom-Json
if($previewCheck.passed -isnot [bool] -or $previewCheck.passed -ne $true -or $previewCheck.pts_check.passed -ne $true -or $previewCheck.pts_check.decoded_frames -ne $journal.Count -or $previewCheck.frame_index_sha256 -ine $journalHash){throw 'Preview timing evidence incomplete; retain all frames.'}
# Resolve the complete temporary set before deleting any file. Never recurse,
# cross a shell, or remove an item not named in this run's verified journal.
$frameRoot=[IO.Path]::GetFullPath((Join-Path $results 'frames'))
$expectedRoot=[IO.Path]::GetFullPath((Join-Path $repo ('docs/development/logs/'+$Name+'/results/frames')))
if($frameRoot -ine $expectedRoot -or !(Test-Path -LiteralPath $frameRoot -PathType Container)){throw 'Unexpected temporary frame root.'}
if(((Get-Item -LiteralPath $frameRoot).Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0){throw 'Temporary frame directory must not be a link.'}
$temporary=@()
$names=@{}
[long]$totalBytes=0
foreach($row in $journal){
    if($row.file -cnotmatch '^frames/frame_[0-9]{4}\.bmp$'){throw 'Unexpected temporary filename.'}
    $path=[IO.Path]::GetFullPath((Join-Path $results $row.file))
    if([IO.Path]::GetDirectoryName($path) -ine $frameRoot -or $names.ContainsKey($path)){throw 'Out-of-root or duplicate temporary path.'}
    $item=Get-Item -LiteralPath $path
    if($item.PSIsContainer -or (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) -or $item.Length -ne $row.bytes){throw 'Temporary file changed since verification.'}
    $names[$path]=$true;$temporary+=,$path;$totalBytes+=[long]$item.Length
}
$diskFrames=@(Get-ChildItem -LiteralPath $frameRoot -Force)
if($diskFrames.Count -ne $temporary.Count -or ($diskFrames | Where-Object {!$names.ContainsKey($_.FullName)})){throw 'Unlisted files in temporary directory; retain all frames.'}
$cleanup=[ordered]@{verified=$true;frame_count=$temporary.Count;frame_bytes=$totalBytes;sample_index=$sampleIndex;sample_kind=$sampleKind;journal_sha256=(Get-FileHash -LiteralPath "$results/frames.jsonl").Hash;lossless_sha256=(Get-FileHash -LiteralPath "$results/sequence_lossless.mkv").Hash;preview_sha256=(Get-FileHash -LiteralPath "$results/review.mp4").Hash;scope='Only this run journal BMP files removed after exact decoded pixel and all-frame timestamp checks. No video, logs or prior evidence removed.'}
[IO.File]::WriteAllText("$results/frame-cleanup-plan.json",(@{completed=$false;receipt=$cleanup;absolute_temporary_files=$temporary}|ConvertTo-Json -Depth 5),[Text.UTF8Encoding]::new($false))
foreach($path in $temporary){Remove-Item -LiteralPath $path -ErrorAction Stop}
$cleanup.completed=$true
[IO.File]::WriteAllText("$results/frame-cleanup.json",($cleanup | ConvertTo-Json -Depth 4),[Text.UTF8Encoding]::new($false))
Write-Output "Verified lossless capture and bounded cleanup: $Name ($($journal.Count) frames)."
