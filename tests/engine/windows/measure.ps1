# Tries the engine test on Windows without anybody seeing or hearing it:
#
#   powershell -ExecutionPolicy Bypass -File tests/engine/windows/measure.ps1 -Out <folder> [-Seconds 14]
#
# LÖVE runs twice on a desktop of its own, which is never shown and can't take the focus. Real window
# messages press the mouse on the pet, three times in the first run and once in the second.
#   first run    LÖVE's sound goes into sound.wav instead of the speakers
#   second run   the real sound device, with LÖVE's volume at zero; the count has to go on from three
# <Out> gets what each run printed, the save folder, a picture and the sound.
param([Parameter(Mandatory)] [string] $Out, [int] $Seconds = 14)
$ErrorActionPreference = 'Stop'

$here = Split-Path $PSScriptRoot
$common = git -C $here rev-parse --path-format=absolute --git-common-dir
$love = Join-Path (Split-Path $common) 'local/tools/love-11.5/love-11.5-win64/lovec.exe'
if (-not (Test-Path $love)) { throw "lovec.exe is not there: $love" }
$Out = (New-Item -ItemType Directory -Force $Out).FullName

Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;
public static class Hidden {
  [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)] struct Startup {
    public int cb; public string reserved, desktop, title; public int x, y, w, h, cx, cy, fill, flags;
    public short show, reserved2; public IntPtr more, stdin, stdout, stderr; }
  [StructLayout(LayoutKind.Sequential)] struct Started { public IntPtr process, thread; public int pid, tid; }
  [StructLayout(LayoutKind.Sequential)] public struct Rect { public int left, top, right, bottom; }
  delegate bool Each(IntPtr window, IntPtr extra);
  [DllImport("user32", CharSet = CharSet.Unicode, SetLastError = true)] static extern IntPtr CreateDesktop(string name, IntPtr a, IntPtr b, int flags, uint access, IntPtr c);
  [DllImport("user32")] static extern bool CloseDesktop(IntPtr desktop);
  [DllImport("user32")] static extern bool EnumDesktopWindows(IntPtr desktop, Each each, IntPtr extra);
  [DllImport("user32", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr window, StringBuilder text, int max);
  [DllImport("user32")] public static extern bool GetClientRect(IntPtr window, out Rect rect);
  [DllImport("user32")] public static extern bool PostMessage(IntPtr window, uint message, IntPtr w, IntPtr l);
  [DllImport("kernel32", CharSet = CharSet.Unicode, SetLastError = true)] static extern bool CreateProcess(string app, StringBuilder line, IntPtr a, IntPtr b, bool inherit, int flags, IntPtr env, string folder, ref Startup startup, out Started started);
  [DllImport("kernel32")] static extern bool CloseHandle(IntPtr handle);
  static IntPtr desktop;
  public static void Open(string name) {
    desktop = CreateDesktop(name, IntPtr.Zero, IntPtr.Zero, 0, 0x10000000, IntPtr.Zero);
    if (desktop == IntPtr.Zero) throw new System.ComponentModel.Win32Exception();
  }
  public static void Close() { CloseDesktop(desktop); }
  public static int Run(string line, string name) {
    var s = new Startup(); s.cb = Marshal.SizeOf(typeof(Startup)); s.desktop = name;
    Started p;
    if (!CreateProcess(null, new StringBuilder(line), IntPtr.Zero, IntPtr.Zero, false, 0x08000000, IntPtr.Zero, null, ref s, out p)) throw new System.ComponentModel.Win32Exception();
    CloseHandle(p.process); CloseHandle(p.thread);
    return p.pid;
  }
  public static IntPtr Find(string title) {
    var found = IntPtr.Zero;
    EnumDesktopWindows(desktop, (w, e) => { var t = new StringBuilder(200); GetWindowText(w, t, 200); if (t.ToString() == title) found = w; return true; }, IntPtr.Zero);
    return found;
  }
}
'@

# What the runs would keep in the user's own folders lands in $Out instead.
$env:APPDATA = $Out
$sound = Join-Path $Out 'sound.wav'
$config = Join-Path $Out 'to-file.ini'
[IO.File]::WriteAllText($config, "[general]`r`ndrivers = wave`r`n[wave]`r`nfile = $sound`r`n")

function Invoke-Run([string] $name, [int] $taps, [string] $extra) {
  $log = Join-Path $Out "$name.txt"
  $clock = [Diagnostics.Stopwatch]::StartNew()
  $line = "cmd /s /c `"`"$love`" `"$here`" --seconds $Seconds $extra > `"$log`" 2>&1`""
  $id = [Hidden]::Run($line, 'FuzzburyTest')
  $window = [IntPtr]::Zero
  try {
    while (-not ((Test-Path $log) -and (Select-String -Path $log -Pattern '^\[ready\]' -Quiet))) {
      if ($clock.Elapsed.TotalSeconds -gt 20) { throw "$name never got ready" }
      Start-Sleep -Milliseconds 20
    }
    "$name ready after {0:N2} s" -f $clock.Elapsed.TotalSeconds
    $window = [Hidden]::Find('Fuzzbury engine test')
    if ($window -eq [IntPtr]::Zero) { throw 'its window is not on the hidden desktop' }
    $r = New-Object Hidden+Rect
    [void][Hidden]::GetClientRect($window, [ref] $r)
    $at = [IntPtr](([int]($r.bottom * 0.62) -shl 16) -bor [int]($r.right / 2)) # where the pet sits
    for ($i = 0; $i -lt $taps; $i++) {
      Start-Sleep -Milliseconds 1500
      [void][Hidden]::PostMessage($window, 0x200, [IntPtr]0, $at) # move
      [void][Hidden]::PostMessage($window, 0x201, [IntPtr]1, $at) # press
      Start-Sleep -Milliseconds 80
      [void][Hidden]::PostMessage($window, 0x202, [IntPtr]0, $at) # let go
    }
    $p = Get-Process -Id $id -ErrorAction SilentlyContinue
    if ($p -and -not $p.WaitForExit(($Seconds + 10) * 1000)) { throw "$name did not end by itself" }
  } finally {
    # Only the process started here, with what it started.
    if (Get-Process -Id $id -ErrorAction SilentlyContinue) { taskkill /T /F /PID $id | Out-Null }
  }
  Get-Content $log
}

[Hidden]::Open('FuzzburyTest')
try {
  $env:ALSOFT_CONF = $config
  Invoke-Run 'first' 3 ''
  Remove-Item Env:ALSOFT_CONF
  $env:ALSOFT_LOGLEVEL = '3'
  $env:ALSOFT_LOGFILE = Join-Path $Out 'sound-device.txt'
  Invoke-Run 'second' 1 '--mute --picture'
} finally { [Hidden]::Close() }
