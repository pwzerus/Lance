param(
    [Parameter(Mandatory)][string]$Executable,
    [string]$Arguments = '',
    [ValidateRange(0,2100)][int]$TimeoutSeconds = 60,
    [string]$MemoryLog = '',
    [switch]$InspectOnly,
    [switch]$CompactWindowsExport134,
    [switch]$LeanHeadlessStartup123,
    [switch]$LeanRenderStartup123,
    [switch]$MemoryMap,
    [switch]$HeadlessDiagnostics,
    [switch]$GeometryDiagnostics,
    [switch]$RenderDiagnostics,
    [switch]$IsolatedDesktop,
    [switch]$LongQa122,
    [switch]$Reserve200QA
)
$ErrorActionPreference = 'Stop'
function Assert-LongQa122Arguments {
    param([string]$CommandArguments,[string]$ExpectedScript)
    if (!('QaCommandLine122' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
public static class QaCommandLine122 {
    [DllImport("shell32.dll", SetLastError=true, CharSet=CharSet.Unicode)]
    static extern IntPtr CommandLineToArgvW(string command, out int count);
    [DllImport("kernel32.dll")] static extern IntPtr LocalFree(IntPtr memory);
    public static string[] Parse(string arguments) {
        int count;
        IntPtr argv = CommandLineToArgvW("qa.exe " + arguments, out count);
        if (argv == IntPtr.Zero) throw new Win32Exception(Marshal.GetLastWin32Error());
        try {
            string[] tokens = new string[Math.Max(0, count-1)];
            for (int i=1; i<count; i++) tokens[i-1] = Marshal.PtrToStringUni(Marshal.ReadIntPtr(argv, i*IntPtr.Size));
            return tokens;
        } finally { LocalFree(argv); }
    }
}
'@
    }
    # Parse values only; never execute an argument as PowerShell source.
    $tokens = [QaCommandLine122]::Parse($CommandArguments)
    $separator = [Array]::IndexOf($tokens,'--')
    if ($separator -lt 2) { throw 'Long QA requires distinct engine and user argument sections.' }
    $engineTokens = @($tokens[0..($separator-1)])
    $userTokens = @($tokens | Select-Object -Skip ($separator+1))
    $scriptPositions = @(for ($i=0; $i -lt $engineTokens.Count; $i++) {
        if ($engineTokens[$i] -ceq '--script' -or $engineTokens[$i] -ceq '-s' -or $engineTokens[$i].StartsWith('--script=')) { $i }
    })
    if ($scriptPositions.Count -ne 1 -or $engineTokens[$scriptPositions[0]] -cne '--script' -or $scriptPositions[0]+1 -ge $separator) {
        throw 'Long QA requires exactly one engine --script argument.'
    }
    $actualScript = [IO.Path]::GetFullPath($engineTokens[$scriptPositions[0]+1]).Replace('\','/')
    if ($actualScript -ine [IO.Path]::GetFullPath($ExpectedScript).Replace('\','/')) { throw 'Long QA driver must be test_play087.gd in this workspace.' }
    foreach ($token in $engineTokens) {
        if ($token -cin @('--headless','--editor','-e','--project-manager','-p') -or $token -cmatch '^--(?:headless|editor|export|disable-render-loop|fixed-fps|write-movie|time-scale)(?:$|[=-])') {
            throw 'Long QA requires ordinary real-time rendering, without headless, editor, export, movie or clock overrides.'
        }
    }
    foreach ($marker in @('--test-profile','--long-qa122')) {
        if (@($userTokens | Where-Object { $_ -ceq $marker }).Count -ne 1) { throw "Long QA requires one user argument $marker." }
    }
    $durationTokens = @($userTokens | Where-Object { $_ -cmatch '^--seconds(?:=|$)' })
    if ($durationTokens.Count -ne 1 -or $durationTokens[0] -cne '--seconds=1800') { throw 'Long QA requires exactly --seconds=1800.' }
}
if ($LongQa122 -or $TimeoutSeconds -gt 600) {
    # 60 seconds of bounded startup/report headroom; runtime guards are unchanged.
    if (!$LongQa122 -or !$IsolatedDesktop -or $HeadlessDiagnostics -or $GeometryDiagnostics -or $RenderDiagnostics -or $TimeoutSeconds -lt 1860) {
        throw 'Long QA requires isolated rendering and a 1860-2100s timeout; ordinary timeout remains <=600s.'
    }
    Assert-LongQa122Arguments $Arguments (Join-Path $PSScriptRoot 'game/tests/test_play087.gd')
}
$target = (Resolve-Path -LiteralPath $Executable).Path
if (!$InspectOnly -and [string]::IsNullOrEmpty($MemoryLog)) {
    $diagnosticFolder = Join-Path $PSScriptRoot 'logs/runtime'
    New-Item -ItemType Directory -Path $diagnosticFolder -Force | Out-Null
    $MemoryLog = Join-Path $diagnosticFolder ('memory-' + [DateTime]::UtcNow.ToString('yyyyMMdd-HHmmss-fff') + '.log')
}
Add-Type -TypeDefinition @'
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
using System.Text;

public static class MemoryBound {
    [StructLayout(LayoutKind.Sequential)]
    struct Region {
        public IntPtr Address, AllocationBase;
        public uint AllocationProtect;
        public UIntPtr Size;
        public uint State, Protect, Type;
    }
    [DllImport("kernel32", SetLastError=true)] static extern UIntPtr VirtualQueryEx(IntPtr process, IntPtr address, out Region region, UIntPtr length);
    static string Map(IntPtr process) {
        ulong address = 0, privateBytes = 0, mappedBytes = 0, imageBytes = 0, largest = 0;
        int regions = 0;
        for (int i=0; i<100000; i++) {
            Region region;
            if (VirtualQueryEx(process, new IntPtr((long)address), out region, new UIntPtr((uint)Marshal.SizeOf(typeof(Region)))) == UIntPtr.Zero) break;
            ulong size = region.Size.ToUInt64();
            if (size==0 || address+size<=address) break;
            if (region.State==0x1000) {
                regions++;
                if (region.Type==0x20000) { privateBytes+=size; largest=Math.Max(largest,size); }
                else if (region.Type==0x40000) mappedBytes+=size;
                else if (region.Type==0x1000000) imageBytes+=size;
            }
            address=(ulong)region.Address.ToInt64()+size;
            if (address>0x7fffffffffffUL) break;
        }
        return String.Format("MAP privateCommittedMiB={0:F1} mappedCommittedMiB={1:F1} imageCommittedMiB={2:F1} largestPrivateRegionMiB={3:F1} regions={4}", privateBytes/1048576.0,mappedBytes/1048576.0,imageBytes/1048576.0,largest/1048576.0,regions);
    }
    [StructLayout(LayoutKind.Sequential)]
    struct MemoryStatus {
        public uint Length, Load;
        public ulong TotalPhysical, AvailablePhysical, TotalPageFile, AvailablePageFile, TotalVirtual, AvailableVirtual, AvailableExtended;
    }
    [DllImport("kernel32", SetLastError=true)] static extern bool GlobalMemoryStatusEx(ref MemoryStatus status);
    [StructLayout(LayoutKind.Sequential)]
    struct CpuLimit { public uint Flags, Rate; }
    [StructLayout(LayoutKind.Sequential)]
    struct Basic {
        public long ProcessTime, JobTime;
        public uint Flags;
        public UIntPtr MinWorkingSet, MaxWorkingSet;
        public uint ActiveProcesses;
        public UIntPtr Affinity;
        public uint Priority, Scheduling;
    }
    [StructLayout(LayoutKind.Sequential)]
    struct Limits {
        public Basic Basic;
        public ulong ReadOps, WriteOps, OtherOps, ReadBytes, WriteBytes, OtherBytes;
        public UIntPtr ProcessMemory, JobMemory, PeakProcess, PeakJob;
    }
    [StructLayout(LayoutKind.Sequential)]
    struct Startup {
        public int Size;
        public IntPtr Reserved, Desktop, Title;
        public int X, Y, Width, Height, XChars, YChars, Fill, Flags;
        public short Show, ReservedSize;
        public IntPtr ReservedBytes, Input, Output, Error;
    }
    [StructLayout(LayoutKind.Sequential)]
    struct Child {
        public IntPtr Process, Thread;
        public uint ProcessId, ThreadId;
    }
    [DllImport("kernel32", SetLastError=true)] static extern IntPtr CreateJobObject(IntPtr attr, IntPtr name);
    [DllImport("kernel32", SetLastError=true)] static extern bool SetInformationJobObject(IntPtr job, int kind, ref Limits limits, int length);
    [DllImport("kernel32", SetLastError=true)] static extern bool SetInformationJobObject(IntPtr job, int kind, ref CpuLimit limits, int length);
    [DllImport("kernel32", SetLastError=true, CharSet=CharSet.Unicode)] static extern bool CreateProcess(string app, StringBuilder command, IntPtr processAttr, IntPtr threadAttr, bool inherit, uint flags, IntPtr environment, string directory, ref Startup startup, out Child child);
    [DllImport("kernel32", SetLastError=true)] static extern bool AssignProcessToJobObject(IntPtr job, IntPtr process);
    [DllImport("kernel32", SetLastError=true)] static extern uint ResumeThread(IntPtr thread);
    [DllImport("kernel32", SetLastError=true)] static extern uint WaitForSingleObject(IntPtr handle, uint timeout);
    [DllImport("kernel32", SetLastError=true)] static extern bool GetExitCodeProcess(IntPtr process, out uint code);
    [DllImport("kernel32")] static extern bool TerminateProcess(IntPtr process, uint code);
    [DllImport("kernel32")] static extern bool CloseHandle(IntPtr handle);
    [DllImport("user32", SetLastError=true, CharSet=CharSet.Unicode)] static extern IntPtr CreateDesktop(string name, IntPtr device, IntPtr mode, uint flags, uint access, IntPtr attributes);
    [DllImport("user32", SetLastError=true)] static extern bool CloseDesktop(IntPtr desktop);

    static void Check(bool success) {
        if (!success) throw new Win32Exception(Marshal.GetLastWin32Error());
    }
    static void Log(string path, string line) {
        if (String.IsNullOrEmpty(path)) return;
        // Bound automatic session diagnostics; never retain samples in RAM.
        if (System.IO.File.Exists(path) && new System.IO.FileInfo(path).Length > 2*1024*1024) {
            string previous = path + ".previous";
            if (System.IO.File.Exists(previous)) System.IO.File.Delete(previous);
            System.IO.File.Move(path, previous);
        }
        System.IO.File.AppendAllText(path, line + Environment.NewLine);
    }
    public static string Inspect() {
        MemoryStatus status = new MemoryStatus();
        status.Length = (uint)Marshal.SizeOf(typeof(MemoryStatus));
        Check(GlobalMemoryStatusEx(ref status));
        return String.Format("RAM totalMiB={0:F0} availableMiB={1:F0} commitLimitMiB={2:F0} availableCommitMiB={3:F0}", status.TotalPhysical/1048576.0, status.AvailablePhysical/1048576.0, status.TotalPageFile/1048576.0, status.AvailablePageFile/1048576.0);
    }
    public static string InspectSelfMap() {
        using (var current = System.Diagnostics.Process.GetCurrentProcess()) { return Map(current.Handle); }
    }
    // MEM-141. Measured retail working sets (up to 786 MiB on the reference
    // machine) and the hard job ceiling describe different things.
    [ThreadStatic] internal static string LastStop141;
    internal const ulong PlayerStartMiB = 1300;
    internal const ulong CommitStartMiB = 1280;
    const ulong ReserveMiB = 500;
    internal const ulong MiB = 1048576;
    internal static string LaunchShortfall(ulong ram, ulong commit, ulong requiredRam, ulong requiredCommit) {
        if (ram < requiredRam && commit < requiredCommit) return "ram+commit";
        if (commit < requiredCommit) return "commit";
        return ram < requiredRam ? "ram" : null;
    }
    internal static string StopReason(ulong ram, ulong commit, ulong owned, ulong limit, ulong reserve = ReserveMiB) {
        if (commit < 512*MiB) return "commit";
        if (ram < reserve*MiB) return "ram";
        if (owned > limit) return "process";
        return null;
    }
    internal sealed class BudgetException : InvalidOperationException {
        internal readonly ulong Ram, Commit, RequiredRam, RequiredCommit;
        internal BudgetException(ulong ram, ulong commit, ulong requiredRam, ulong requiredCommit)
            : base(String.Format("Insufficient launch budget: need {0} MiB available RAM and {1} MiB available commit. Actual RAM={2} MiB commit={3} MiB.",
                requiredRam, requiredCommit, ram, commit)) {
            Ram=ram; Commit=commit; RequiredRam=requiredRam; RequiredCommit=requiredCommit;
        }
    }
    static void Preflight(ref MemoryStatus memory, ulong startup, ulong commit, string log, bool player) {
        // A single transient reading should neither launch the engine nor
        // make the player close programs. Never start a child while waiting.
        int stable=0;
        for (int i=0; ; i++) {
            Check(GlobalMemoryStatusEx(ref memory));
            string missing=LaunchShortfall(memory.AvailablePhysical,memory.AvailablePageFile,startup,commit);
            stable=missing==null ? stable+1 : 0;
            if (stable >= (player ? 3 : 1)) return;
            if (!player || (i>=15 && missing!=null)) {
                Log(log,String.Format("BLOCK cause={0} ramMiB={1} commitMiB={2} childStarted=false",missing,memory.AvailablePhysical/MiB,memory.AvailablePageFile/MiB));
                throw new BudgetException(memory.AvailablePhysical/MiB,memory.AvailablePageFile/MiB,startup/MiB,commit/MiB);
            }
            System.Threading.Thread.Sleep(100);
        }
    }
    [StructLayout(LayoutKind.Sequential)]
    struct Counters141 {
        public uint Size, Faults;
        public UIntPtr PeakWorkingSet, WorkingSet, PeakPaged, Paged, PeakNonPaged, NonPaged, Pagefile, PeakPagefile, PrivateUsage;
    }
    [DllImport("psapi.dll", SetLastError=true)]
    static extern bool GetProcessMemoryInfo(IntPtr process, out Counters141 counters, uint size);
    public static int Run(string app, string arguments, int seconds, string log, bool memoryMap, bool headlessDiagnostics, bool isolatedDesktop, bool geometryDiagnostics, bool renderDiagnostics, bool longQa122, bool leanHeadlessStartup123, bool leanRenderStartup123, bool compactExport134 = false, bool playerLaunch141 = false, bool reserve200QA = false) {
        LastStop141 = null;
        // Only the measured, finite, headless Windows release job may opt in.
        // Never combine it with diagnostic or lean-startup allowances.
        if (compactExport134 && (seconds < 1 || seconds > 600 || headlessDiagnostics || geometryDiagnostics ||
            renderDiagnostics || isolatedDesktop || longQa122 || leanHeadlessStartup123 || leanRenderStartup123 ||
            !System.Text.RegularExpressions.Regex.IsMatch(arguments, @"\A--headless --path [^\s""]+ --log-file [^\s""]+ --export-release ""Windows Desktop"" [^\s""]+\.exe -- --test-profile\z")))
            throw new ArgumentException("Compact export requires only the bounded headless Windows release command.");
        if ((headlessDiagnostics ? 1 : 0) + (geometryDiagnostics ? 1 : 0) + (renderDiagnostics ? 1 : 0) > 1)
            throw new ArgumentException("Choose only one diagnostic memory profile.");
        // The long path already validated exact Windows tokens, including
        // quoted markers; preserve the ordinary caller's existing check.
        if (isolatedDesktop && (seconds <= 0 || (!longQa122 && !System.Text.RegularExpressions.Regex.IsMatch(arguments, @"(^|\s)--test-profile(\s|$)"))))
            throw new ArgumentException("Isolated desktop is for finite QA runs with --test-profile only.");
        if (renderDiagnostics && (!isolatedDesktop || seconds <= 0 || !arguments.Contains("--script ") || arguments.Contains("--editor") || arguments.Contains("--export")))
            throw new ArgumentException("512 MiB render diagnostics require finite isolated-desktop script QA, not import/export or gameplay.");
        if (geometryDiagnostics) {
            if (seconds <= 0 || !System.Text.RegularExpressions.Regex.IsMatch(arguments, @"(^|\s)--headless(\s|$)") ||
                !System.Text.RegularExpressions.Regex.IsMatch(arguments, @"(^|\s)--script\s") ||
                !arguments.Contains("--test-profile") || arguments.Contains("--editor") || arguments.Contains("--export"))
                throw new ArgumentException("256 MiB geometry diagnostics require finite headless script QA; never use for import/export or gameplay.");
            headlessDiagnostics = true;
        }
        if (System.IO.Path.GetFileName(app).EndsWith("_console.exe", StringComparison.OrdinalIgnoreCase))
            throw new ArgumentException("Use the main Godot .exe, not its _console.exe launcher, so process memory telemetry observes the engine itself.");
        if (headlessDiagnostics && !System.Text.RegularExpressions.Regex.IsMatch(arguments, @"(^|\s)--headless(\s|$)"))
            throw new ArgumentException("The 512 MiB diagnostic profile requires --headless.");
        MemoryStatus memory = new MemoryStatus();
        memory.Length = (uint)Marshal.SizeOf(typeof(MemoryStatus));
        Check(GlobalMemoryStatusEx(ref memory));
        // User-authorized 500 MiB system reserve plus bounded child and 256 MiB
        // launch overhead. The old flat 4 GiB gate blocked even measured
        // 0.6-0.75 GiB runs; this does NOT increase the child's Job limit.
        const ulong mib = 1024UL*1024UL;
        // Recent Windows export peaks: 623-625 MiB. Tighten the OS job cap
        // and early-stop threshold, retaining both reserves and commit check.
        ulong childMiB = compactExport134 ? 736UL : geometryDiagnostics ? 256UL : ((headlessDiagnostics || renderDiagnostics) ? 512UL : 1024UL);
        // Explicit, bounded QA only. The player launcher never opts in.
        ulong systemReserveMiB = reserve200QA ? 200UL : ReserveMiB;
        ulong startupReserve = (systemReserveMiB+childMiB+256UL)*mib;
        if (leanHeadlessStartup123) {
            if (seconds < 1 || seconds > 600) throw new ArgumentException("Lean QA must have a finite timeout of at most 600 seconds.");
            if (!headlessDiagnostics || geometryDiagnostics || renderDiagnostics || isolatedDesktop || longQa122 || !arguments.Contains("--test-profile") || !arguments.Contains("--script") || arguments.Contains("--editor") || arguments.Contains("--export"))
                throw new ArgumentException("Lean startup is explicit finite headless QA only; runtime protections remain unchanged.");
            startupReserve = (childMiB+256UL)*mib;
        }
        if (leanRenderStartup123) {
            if (seconds < 1 || seconds > 600) throw new ArgumentException("Lean QA must have a finite timeout of at most 600 seconds.");
            if (!isolatedDesktop || headlessDiagnostics || geometryDiagnostics || renderDiagnostics || longQa122 || !arguments.Contains("--test-profile") || !arguments.Contains("--script") || arguments.Contains("--editor") || arguments.Contains("--export"))
                throw new ArgumentException("Lean render startup is explicit isolated finite QA only.");
            startupReserve = (childMiB+256UL)*mib;
        }
        ulong commitMiB = compactExport134 ? 1280UL : childMiB+256UL;
        ulong softMiB = compactExport134 ? 680UL : geometryDiagnostics ? 224UL : ((headlessDiagnostics || renderDiagnostics) ? 448UL : 900UL);
        if (reserve200QA) {
            if (playerLaunch141 || longQa122 || seconds < 1 || seconds > 600 ||
                !(compactExport134 || leanHeadlessStartup123 || leanRenderStartup123 || renderDiagnostics) ||
                !System.Text.RegularExpressions.Regex.IsMatch(arguments, @"(^|\s)--test-profile(\s|$)"))
                throw new ArgumentException("Reserve200QA requires finite headless or isolated script QA or compact export.");
            // Tighten the job as well. Charge its entire cap at startup,
            // preserve the independent commit preflight and runtime floor.
            if (leanHeadlessStartup123) { childMiB = 256UL; softMiB = 224UL; }
            if (leanRenderStartup123) { childMiB = 640UL; softMiB = 580UL; }
            startupReserve = (childMiB + systemReserveMiB)*mib;
        }
        if (playerLaunch141) {
            startupReserve = PlayerStartMiB*mib;
            commitMiB = CommitStartMiB;
        }
        using (var single = new System.Threading.Mutex(false, @"Local\GALUMU.MemoryBound")) {
        if (!single.WaitOne(0)) throw new InvalidOperationException("Another GALUMU game/test is running. Close it before starting another.");
        try {
        Preflight(ref memory,startupReserve,commitMiB*mib,log,playerLaunch141);
        IntPtr job = CreateJobObject(IntPtr.Zero, IntPtr.Zero);
        Check(job != IntPtr.Zero);
        Child child = new Child();
        bool assigned = false;
        IntPtr desktop = IntPtr.Zero, desktopName = IntPtr.Zero;
        try {
            Limits limits = new Limits();
            // JOB_OBJECT_LIMIT_JOB_MEMORY | JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE
            limits.Basic.Flags = 0x2200;
            limits.JobMemory = new UIntPtr(childMiB*mib);
            Check(SetInformationJobObject(job, 9, ref limits, Marshal.SizeOf(typeof(Limits))));
            CpuLimit cpu = new CpuLimit { Flags = 5, Rate = 2500 };
            Check(SetInformationJobObject(job, 15, ref cpu, Marshal.SizeOf(typeof(CpuLimit))));
            Startup startup = new Startup();
            startup.Size = Marshal.SizeOf(typeof(Startup));
            if (isolatedDesktop) {
                // Own non-input desktop: never call SwitchDesktop or move the user's focus.
                string name = "GALUMU_QA_" + Guid.NewGuid().ToString("N");
                desktop = CreateDesktop(name, IntPtr.Zero, IntPtr.Zero, 0, 0x01FF, IntPtr.Zero);
                Check(desktop != IntPtr.Zero);
                desktopName = Marshal.StringToHGlobalUni(name);
                startup.Desktop = desktopName;
                Log(log, "QA_DESKTOP " + name + " (not switched to input desktop)");
            }
            string previous = Environment.GetEnvironmentVariable("GALUMU_MEMORY_BOUND");
            string previousLongQa122 = Environment.GetEnvironmentVariable("GALUMU_LONG_QA122");
            try {
                Environment.SetEnvironmentVariable("GALUMU_MEMORY_BOUND", compactExport134 ? "736" : "1024");
                Environment.SetEnvironmentVariable("GALUMU_LONG_QA122", longQa122 ? "1" : null);
                Check(CreateProcess(app, new StringBuilder("\"" + app + "\" " + arguments),
                    IntPtr.Zero, IntPtr.Zero, false, 0x08004004, IntPtr.Zero,
                    System.IO.Path.GetDirectoryName(app), ref startup, out child));
            } finally {
                Environment.SetEnvironmentVariable("GALUMU_MEMORY_BOUND", previous);
                Environment.SetEnvironmentVariable("GALUMU_LONG_QA122", previousLongQa122);
            }
            Check(AssignProcessToJobObject(job, child.Process));
            assigned = true;
            Check(ResumeThread(child.Thread) != uint.MaxValue);
            Log(log, String.Format("START utc={0:o} pid={1} jobMiB={2} executable={3} reserveMiB={4} startupMiB={5} timeoutSeconds={6} longQa122={7} requestedRunSeconds={8}", DateTime.UtcNow, child.ProcessId, childMiB, app, systemReserveMiB, startupReserve/mib, seconds, longQa122, longQa122 ? 1800 : 0));
            uint wait = 258;
            var clock = System.Diagnostics.Stopwatch.StartNew();
            double nextMap = 5;
            double nextLog = 1;
            ulong peakPrivate = 0, peakWorking = 0;
            uint size141 = (uint)Marshal.SizeOf(typeof(Counters141));
            ulong softLimit = softMiB*mib;
            while (seconds == 0 || clock.Elapsed.TotalSeconds < seconds) {
                wait = WaitForSingleObject(child.Process, 100);
                if (wait != 258) break;
                Counters141 counters;
                if (!GetProcessMemoryInfo(child.Process, out counters, size141)) {
                    int error = Marshal.GetLastWin32Error();
                    wait = WaitForSingleObject(child.Process, 0);
                    if (wait == 0) break;
                    throw new System.ComponentModel.Win32Exception(error);
                }
                ulong privateBytes = counters.PrivateUsage.ToUInt64();
                ulong workingBytes = counters.WorkingSet.ToUInt64();
                peakPrivate = Math.Max(peakPrivate,privateBytes);
                peakWorking = Math.Max(peakWorking,workingBytes);
                Check(GlobalMemoryStatusEx(ref memory));
                string reason = StopReason(memory.AvailablePhysical,memory.AvailablePageFile,privateBytes,softLimit,systemReserveMiB);
                double elapsed = clock.Elapsed.TotalSeconds;
                if (reason!=null) {
                    // Close only our child job before performing potentially slow log I/O.
                    LastStop141 = reason;
                    CloseHandle(job);
                    job = IntPtr.Zero;
                    Log(log,String.Format("STOP cause={0} seconds={1:F2} privateMiB={2} availableRamMiB={3} availableCommitMiB={4}",
                        reason,elapsed,privateBytes/mib,memory.AvailablePhysical/mib,memory.AvailablePageFile/mib));
                    return 125;
                }
                if (elapsed < nextLog) continue;
                nextLog = Math.Floor(elapsed)+1;
                string line = String.Format("MEM seconds={0:F0} privateMiB={1:F1} workingMiB={2:F1} availableRamMiB={3:F0} availableCommitMiB={4:F0}",elapsed,privateBytes/1048576.0,workingBytes/1048576.0,memory.AvailablePhysical/(double)mib,memory.AvailablePageFile/(double)mib);
                Console.WriteLine(line);
                Log(log,line);
                if (memoryMap && (elapsed>=nextMap || privateBytes>850UL*mib)) {
                    string map = Map(child.Process);
                    Console.WriteLine(map);
                    Log(log,map);
                    nextMap=elapsed+30;
                }
            }
            Log(log,String.Format("PEAK sampledPrivateMiB={0:F1} sampledWorkingMiB={1:F1}",peakPrivate/1048576.0,peakWorking/1048576.0));
            if (wait == 258) { Log(log, "TIMEOUT: terminating job"); return 124; }
            Check(wait == 0);
            uint code;
            Check(GetExitCodeProcess(child.Process, out code));
            Log(log, String.Format("EXIT code={0} seconds={1:F1}", code, clock.Elapsed.TotalSeconds));
            return unchecked((int)code);
        } finally {
            if (!assigned && child.Process != IntPtr.Zero) TerminateProcess(child.Process, 1);
            if (job != IntPtr.Zero) CloseHandle(job);
            if (child.Process != IntPtr.Zero) WaitForSingleObject(child.Process, 5000);
            if (child.Thread != IntPtr.Zero) CloseHandle(child.Thread);
            if (child.Process != IntPtr.Zero) CloseHandle(child.Process);
            if (desktopName != IntPtr.Zero) Marshal.FreeHGlobal(desktopName);
            if (desktop != IntPtr.Zero) Log(log, "QA_DESKTOP_CLOSED=" + CloseDesktop(desktop));
        }
        } finally { single.ReleaseMutex(); }
        }
    }
}
'@
if ($InspectOnly) {
    [MemoryBound]::Inspect()
    if ($MemoryMap) { [MemoryBound]::InspectSelfMap() }
    exit 0
}
exit [MemoryBound]::Run($target, $Arguments, $TimeoutSeconds, $MemoryLog, $MemoryMap, $HeadlessDiagnostics, $IsolatedDesktop, $GeometryDiagnostics, $RenderDiagnostics, $LongQa122, $LeanHeadlessStartup123, $LeanRenderStartup123, $CompactWindowsExport134, $false, $Reserve200QA)
