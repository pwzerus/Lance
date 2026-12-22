param([Parameter(Mandatory)][string]$OutputDirectory)
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$dir = [IO.Path]::GetFullPath($OutputDirectory)
if ((Test-Path -LiteralPath $dir) -or !$dir.StartsWith((Join-Path $repo 'logs\mem141-'), [StringComparison]::OrdinalIgnoreCase)) { throw 'Use a new logs/mem141-* directory.' }
[void][IO.Directory]::CreateDirectory($dir)
$src = [IO.File]::ReadAllText((Join-Path $repo 'Start-MemoryBound.ps1'))
$body = [regex]::Match($src, "(?ms)^Add-Type -TypeDefinition @'\r?\n(.*?)\r?\n'@")
if (!$body.Success) { throw 'Missing production guard.' }
$utf8 = [Text.UTF8Encoding]::new($false)
[IO.File]::WriteAllText("$dir\Guard.cs",$body.Groups[1].Value,$utf8)
# Same class as the retail launcher. These tests pass numeric samples; no
# memory pressure, intentional exhaustion, or player-facing dialogs.
$checks = @'
using System;
class Policy141 {
    static int count;
    static void Expect(bool ok) {
        count++;
        if (!ok) throw new Exception("Failed case "+count);
    }
    static void Main() {
        const ulong m = MemoryBound.MiB;
        const ulong start=MemoryBound.PlayerStartMiB, commit=MemoryBound.CommitStartMiB;
        Expect(start==1300 && commit==1280);
        foreach (ulong free in new ulong[]{0,464,771,990,1116,1299,1300,1368,1733,1783,2318}) {
            foreach (ulong credit in new ulong[]{0,512,1279,1280,4729}) {
                string reason=MemoryBound.LaunchShortfall(free*m,credit*m,start*m,commit*m);
                Expect(reason==(free<1300 ? (credit<1280 ? "ram+commit":"ram") : (credit<1280 ? "commit":null)));
                if(reason!=null) {
                    string msg=Launcher.BudgetMessage(new MemoryBound.BudgetException(free,credit,start,commit));
                    Expect(msg.Contains("可用内存")== (free<1300));
                    Expect(msg.Contains("提交余量")== (credit<1280));
                    if(free<1300) Expect(msg.Contains("尚差 "+(1300-free)+" MiB"));
                }
            }
        }
        Expect(MemoryBound.StopReason(500*m,512*m,900*m,900*m)==null);
        Expect(MemoryBound.StopReason(500*m-1,512*m,900*m,900*m)=="ram");
        Expect(MemoryBound.StopReason(500*m,512*m-1,900*m,900*m)=="commit");
        Expect(MemoryBound.StopReason(500*m,512*m,900*m+1,900*m)=="process");
        // Only the explicit short QA job uses 200 MiB. The next ordinary
        // check must retain the default 500 MiB even in this process.
        Expect(MemoryBound.StopReason(200*m,512*m,580*m,580*m,200)==null);
        Expect(MemoryBound.StopReason(200*m-1,512*m,580*m,580*m,200)=="ram");
        Expect(MemoryBound.StopReason(200*m,512*m-1,580*m,580*m,200)=="commit");
        Expect(MemoryBound.StopReason(200*m,512*m,580*m+1,580*m,200)=="process");
        Expect(MemoryBound.StopReason(200*m,512*m,580*m,580*m)=="ram");
        Console.WriteLine("PASS numeric checks "+count);
    }
}
'@
[IO.File]::WriteAllText("$dir\Policy.cs",$checks,$utf8)
& "$env:WINDIR/Microsoft.NET/Framework64/v4.0.30319/csc.exe" /nologo /target:exe /main:Policy141 /platform:x64 /warnaserror+ /reference:System.Windows.Forms.dll "/out:$dir\Policy.exe" "$dir\Policy.cs" "$dir\Guard.cs" "$PSScriptRoot\Launcher.cs"
if ($LASTEXITCODE) {throw 'Policy compile failed.'}
& "$dir\Policy.exe"
if ($LASTEXITCODE) {throw 'Policy test failed.'}
