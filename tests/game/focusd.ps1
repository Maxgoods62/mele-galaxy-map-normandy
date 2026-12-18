# Focus helper for the Galaxy Map Normandy in-game tests (README.md, "The focus helper"). The scenario runner cannot
# take the focus from the game window, so this script, started beside e2e.py, does it when a test asks.
#
# It reads every progress.log the scenario runner writes under -Root after this helper started (one line per finished
# step: "HH:MM:SS <file>/<check> i/n <kind> <name> <status> (...)"). On a step named focus-away it takes the focus from
# LE1's game window (class LaunchUnrealUWindowsClient of MassEffect1.exe): when that window is not the foreground one it
# first brings it to the front, since a window that never had the focus can read focused while minimized; then it
# minimizes it (SW_MINIMIZE, which activates the next window, as an Alt+Tab out of a full-screen game does). On a step
# named focus-back it restores the window (SW_RESTORE) and makes it the foreground window: AttachThreadInput to the
# foreground thread + SetForegroundWindow, then SwitchToThisWindow, then an Alt key tap + SetForegroundWindow as a last
# resort (Windows' foreground lock), each tried in turn until GetForegroundWindow is the game window and it is not
# iconic. Every 20 ms it also reads GetForegroundWindow and IsIconic and logs each change.
#
# Every line of its log starts with the Windows local time HH:mm:ss.fff, the clock DebugLogger writes, so its lines can
# be matched with the game's log. Touches no file but its own log. Stops when -StopFile exists or after -MaxMinutes.
param(
    [Parameter(Mandatory = $true)][string]$Root,
    [Parameter(Mandatory = $true)][string]$Log,
    [string]$StopFile = "",
    [int]$MaxMinutes = 120
)
$ErrorActionPreference = "Stop"

Add-Type -TypeDefinition @"
using System;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
public static class GmnFocus {
    public delegate bool EnumProc(IntPtr h, IntPtr l);
    [StructLayout(LayoutKind.Sequential)] public struct MSG { public IntPtr hwnd; public uint message; public UIntPtr wParam; public IntPtr lParam; public uint time; public int x; public int y; public uint lPrivate; }
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L; public int T; public int R; public int B; }
    [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc f, IntPtr l);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] public static extern bool IsWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr h);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern bool ShowWindowAsync(IntPtr h, int cmd);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
    [DllImport("user32.dll")] public static extern void SwitchToThisWindow(IntPtr h, bool alt);
    [DllImport("user32.dll")] public static extern bool AttachThreadInput(uint a, uint b, bool attach);
    [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte scan, uint flags, UIntPtr extra);
    [DllImport("user32.dll")] public static extern bool PeekMessage(out MSG m, IntPtr h, uint min, uint max, uint remove);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetClassNameW(IntPtr h, StringBuilder s, int n);
    [DllImport("kernel32.dll")] public static extern uint GetCurrentThreadId();

    public static string Now() { return DateTime.Now.ToString("HH:mm:ss.fff"); }

    // AttachThreadInput needs a message queue on this thread.
    public static void EnsureQueue() { MSG m; PeekMessage(out m, IntPtr.Zero, 0, 0, 0); }

    public static IntPtr Find(uint pid, string cls) {
        IntPtr found = IntPtr.Zero;
        EnumWindows(delegate(IntPtr h, IntPtr l) {
            uint p; GetWindowThreadProcessId(h, out p);
            if (p != pid || !IsWindowVisible(h)) return true;
            StringBuilder s = new StringBuilder(256); GetClassNameW(h, s, 256);
            if (s.ToString() == cls) { found = h; return false; }
            return true;
        }, IntPtr.Zero);
        return found;
    }

    public static string ClassOf(IntPtr h) {
        if (h == IntPtr.Zero) return "";
        StringBuilder s = new StringBuilder(256); GetClassNameW(h, s, 256); return s.ToString();
    }

    // One line: the foreground window, its process and class, and the game window's state.
    public static string State(IntPtr game) {
        IntPtr fg = GetForegroundWindow();
        uint fpid = 0;
        if (fg != IntPtr.Zero) GetWindowThreadProcessId(fg, out fpid);
        RECT r; GetWindowRect(game, out r);
        return "game_fg=" + (fg == game) + " iconic=" + IsIconic(game) + " fg=0x" + fg.ToInt64().ToString("x") +
            " fg_pid=" + fpid + " fg_class=" + ClassOf(fg) + " game=0x" + game.ToInt64().ToString("x") +
            " rect=" + r.L + "," + r.T + "," + r.R + "," + r.B;
    }

    static bool Front(IntPtr h) { return GetForegroundWindow() == h && !IsIconic(h); }

    // Polls up to ms for the window in front and not iconic; returns the time it was first seen, or null.
    static string WaitFront(IntPtr h, int ms) {
        Stopwatch sw = Stopwatch.StartNew();
        while (sw.ElapsedMilliseconds < ms) {
            if (Front(h)) return Now();
            Thread.Sleep(5);
        }
        return null;
    }

    // Restores the window and makes it the foreground window. Returns "ok at <time> after <n> ms: <tries>" or
    // "FAILED after <n> ms: <tries>".
    public static string Activate(IntPtr h, int budgetMs) {
        EnsureQueue();
        Stopwatch sw = Stopwatch.StartNew();
        string tried = "";
        if (Front(h)) return "ok at " + Now() + " after 0 ms: already in front";
        if (IsIconic(h)) { ShowWindowAsync(h, 9); tried += "SW_RESTORE; "; }
        string at = WaitFront(h, 150);
        int round = 0;
        while (at == null && sw.ElapsedMilliseconds < budgetMs) {
            IntPtr fg = GetForegroundWindow();
            uint p;
            uint fgT = fg == IntPtr.Zero ? 0 : GetWindowThreadProcessId(fg, out p);
            uint me = GetCurrentThreadId();
            int method = round % 3;
            round++;
            if (IsIconic(h)) { ShowWindowAsync(h, 9); tried += "SW_RESTORE; "; }
            if (method == 0) {
                bool a = fgT != 0 && fgT != me && AttachThreadInput(me, fgT, true);
                BringWindowToTop(h);
                bool ok = SetForegroundWindow(h);
                if (a) AttachThreadInput(me, fgT, false);
                tried += "attach=" + a + " SetForegroundWindow=" + ok + "; ";
            } else if (method == 1) {
                SwitchToThisWindow(h, true);
                tried += "SwitchToThisWindow; ";
            } else {
                keybd_event(0x12, 0, 0, UIntPtr.Zero);
                keybd_event(0x12, 0, 2, UIntPtr.Zero);
                bool ok = SetForegroundWindow(h);
                tried += "alt tap + SetForegroundWindow=" + ok + "; ";
            }
            at = WaitFront(h, 250);
        }
        if (at != null) return "ok at " + at + " after " + sw.ElapsedMilliseconds + " ms: " + tried;
        return "FAILED after " + sw.ElapsedMilliseconds + " ms: " + tried;
    }

    // Minimizes the window, which hands the foreground to the next window. Returns "ok at <time> ..." once the window
    // is iconic and no longer the foreground one, or "FAILED ...".
    public static string Minimize(IntPtr h, int budgetMs) {
        Stopwatch sw = Stopwatch.StartNew();
        ShowWindowAsync(h, 6);
        bool again = false;
        while (sw.ElapsedMilliseconds < budgetMs) {
            if (IsIconic(h) && GetForegroundWindow() != h) return "ok at " + Now() + " after " + sw.ElapsedMilliseconds + " ms";
            if (!again && sw.ElapsedMilliseconds > 1000) { ShowWindowAsync(h, 6); again = true; }
            Thread.Sleep(5);
        }
        return "FAILED after " + sw.ElapsedMilliseconds + " ms";
    }
}
"@

function Write-Log([string]$msg) {
    $line = "$([GmnFocus]::Now()) $msg"
    [System.IO.File]::AppendAllText($Log, $line + "`r`n", [System.Text.Encoding]::UTF8)
}

$script:gpid = 0
$script:hwnd = [IntPtr]::Zero
$script:lastFind = [DateTime]::MinValue
function Get-GameWindow {
    if ($script:hwnd -ne [IntPtr]::Zero -and [GmnFocus]::IsWindow($script:hwnd)) {
        $p = [uint32]0
        [void][GmnFocus]::GetWindowThreadProcessId($script:hwnd, [ref]$p)
        if ($p -eq $script:gpid) { return $script:hwnd }
    }
    $script:hwnd = [IntPtr]::Zero
    # No game window: look again at most every 500 ms.
    if (((Get-Date) - $script:lastFind).TotalMilliseconds -lt 500) { return [IntPtr]::Zero }
    $script:lastFind = Get-Date
    $procs = @(Get-Process -Name MassEffect1 -ErrorAction SilentlyContinue)
    if ($procs.Count -eq 0) { return [IntPtr]::Zero }
    $script:gpid = [uint32]$procs[0].Id
    $script:hwnd = [GmnFocus]::Find($script:gpid, "LaunchUnrealUWindowsClient")
    if ($script:hwnd -ne [IntPtr]::Zero) {
        Write-Log ("WINDOW game process " + $script:gpid + " window 0x" + $script:hwnd.ToInt64().ToString("x") + "; " + [GmnFocus]::State($script:hwnd))
    }
    return $script:hwnd
}

function Do-Away([string]$why) {
    $script:lastFind = [DateTime]::MinValue
    $h = Get-GameWindow
    if ($h -eq [IntPtr]::Zero) { Write-Log "AWAY FAILED: no game window ($why)"; return }
    Write-Log ("AWAY asked by: $why; before: " + [GmnFocus]::State($h))
    if (-not ([GmnFocus]::GetForegroundWindow() -eq $h -and -not [GmnFocus]::IsIconic($h))) {
        $r = [GmnFocus]::Activate($h, 4000)
        Write-Log ("AWAY first brings the game to the front (it was not): $r; " + [GmnFocus]::State($h))
        Start-Sleep -Milliseconds 300
    }
    $r = [GmnFocus]::Minimize($h, 4000)
    Write-Log ("AWAY minimize: $r; after: " + [GmnFocus]::State($h))
}

function Do-Back([string]$why) {
    $script:lastFind = [DateTime]::MinValue
    $h = Get-GameWindow
    if ($h -eq [IntPtr]::Zero) { Write-Log "BACK FAILED: no game window ($why)"; return }
    Write-Log ("BACK asked by: $why; before: " + [GmnFocus]::State($h))
    $r = [GmnFocus]::Activate($h, 6000)
    Write-Log ("BACK restore + front: $r; after: " + [GmnFocus]::State($h))
}

$start = Get-Date
Write-Log "START helper pid $PID, root $Root, stop file '$StopFile', max $MaxMinutes min"
$offsets = @{}
$partial = @{}
$lastScan = [DateTime]::MinValue
$lastState = ""
$stepRx = [regex]' \d+/\d+ (\w+) focus-(away|back) (\w+) \('
try {
    while ($true) {
        if ($StopFile -ne "" -and (Test-Path -LiteralPath $StopFile)) { Write-Log "STOP: stop file found"; break }
        if (((Get-Date) - $start).TotalMinutes -gt $MaxMinutes) { Write-Log "STOP: $MaxMinutes minutes passed"; break }

        # New progress.log files of runs started after this helper.
        if (((Get-Date) - $lastScan).TotalMilliseconds -ge 500) {
            $lastScan = Get-Date
            $dirs = @(Get-ChildItem -LiteralPath $Root -Directory -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime -gt $start.AddMinutes(-1) })
            foreach ($d in $dirs) {
                $files = @(Get-ChildItem -Path (Join-Path $d.FullName "scenario\*\*\*\progress.log") -ErrorAction SilentlyContinue)
                foreach ($f in $files) {
                    if (-not $offsets.ContainsKey($f.FullName) -and $f.CreationTime -gt $start.AddSeconds(-30)) {
                        $offsets[$f.FullName] = [int64]0
                        $partial[$f.FullName] = ""
                        Write-Log ("FOLLOW " + $f.FullName)
                    }
                }
            }
        }

        foreach ($path in @($offsets.Keys)) {
            try {
                $fs = [System.IO.File]::Open($path, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite -bor [System.IO.FileShare]::Delete)
                try {
                    if ($fs.Length -gt $offsets[$path]) {
                        [void]$fs.Seek($offsets[$path], [System.IO.SeekOrigin]::Begin)
                        $buf = New-Object byte[] ($fs.Length - $offsets[$path])
                        $n = $fs.Read($buf, 0, $buf.Length)
                        $offsets[$path] = $offsets[$path] + $n
                        $text = $partial[$path] + [System.Text.Encoding]::UTF8.GetString($buf, 0, $n)
                        $lines = $text -split "`n"
                        $partial[$path] = $lines[-1]
                        for ($i = 0; $i -lt $lines.Count - 1; $i++) {
                            $line = $lines[$i].TrimEnd("`r")
                            $m = $stepRx.Match($line)
                            if ($m.Success) {
                                if ($m.Groups[2].Value -eq "away") { Do-Away $line } else { Do-Back $line }
                                $lastState = ""
                            }
                        }
                    }
                } finally { $fs.Dispose() }
            } catch {
                Write-Log ("READ error on " + $path + ": " + $_.Exception.Message)
            }
        }

        $h = Get-GameWindow
        if ($h -ne [IntPtr]::Zero) {
            $s = [GmnFocus]::State($h)
            # The rect changes on every minimize and restore; the state line is logged when anything in it changes.
            if ($s -ne $lastState) { Write-Log "STATE $s"; $lastState = $s }
        } elseif ($lastState -ne "no game") {
            Write-Log "STATE no game window"
            $lastState = "no game"
        }
        Start-Sleep -Milliseconds 20
    }
} finally {
    Write-Log "END"
}
