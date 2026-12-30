# Plays the game on Windows without anybody seeing or hearing it:
#
#   node tools/game.js build
#   powershell -ExecutionPolicy Bypass -File tests/game/windows.ps1 -Out <folder> [-Seconds 12] [-Program <Fuzzbury.exe>]
#
# With -Program it plays a finished program of tools/desktop.js instead of build/game/.
#
# LÖVE runs twice on a desktop of its own, which is never shown and can't take the focus. Real window
# messages press the mouse.
#   first run    adopts, feeds, strokes, turns the radio on; the sound goes into sound.wav, not to the speakers
#   second run   12 hours later, on the real sound device with LÖVE's volume at zero; the pet has to be there
# <Out> gets what each run printed, the save folder, a picture of each run and the sound.
param([Parameter(Mandatory)] [string] $Out, [int] $Seconds = 12, [string] $Program)
$ErrorActionPreference = 'Stop'

$root = Split-Path (Split-Path $PSScriptRoot)
if ($Program) { $start = '"' + (Resolve-Path -LiteralPath $Program).Path + '"' }
else {
  $game = Join-Path $root 'build/game'
  if (-not (Test-Path "$game/main.lua")) { throw 'build it first: node tools/game.js build' }
  $common = git -C $root rev-parse --path-format=absolute --git-common-dir
  $love = Join-Path (Split-Path $common) 'local/tools/love-11.5/love-11.5-win64/lovec.exe'
  if (-not (Test-Path $love)) { throw "lovec.exe is not there: $love" }
  $start = "`"$love`" `"$game`""
}
$Out = (New-Item -ItemType Directory -Force $Out).FullName
$hidden = "FuzzburyTest$PID" # each run has a desktop of its own, so two at the same time don't press each other's mouse

Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using System.Text;
public static class Hidden {
  [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)] struct Startup {
    public int cb; public string reserved, desktop, title; public int x, y, w, h, cx, cy, fill, flags;
    public short show, reserved2; public IntPtr more, stdin, stdout, stderr; }
  [StructLayout(LayoutKind.Sequential)] struct Started { public IntPtr process, thread; public int pid, tid; }
  delegate bool Each(IntPtr window, IntPtr extra);
  [DllImport("user32", CharSet = CharSet.Unicode, SetLastError = true)] static extern IntPtr CreateDesktop(string name, IntPtr a, IntPtr b, int flags, uint access, IntPtr c);
  [DllImport("user32")] static extern bool CloseDesktop(IntPtr desktop);
  [DllImport("user32")] static extern bool EnumDesktopWindows(IntPtr desktop, Each each, IntPtr extra);
  [DllImport("user32", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr window, StringBuilder text, int max);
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

# Where things are in a window of 960x640, which shows 240x160 art pixels at 4 times their size (game/layout.lua).
$places = @{
  adopt = @(880, 552); feed = @(880, 84); pet = @(480, 500); radio = @(612, 160)
}

# What the runs would keep in the user's own folders lands in $Out instead.
$env:APPDATA = $Out
$config = Join-Path $Out 'to-file.ini'
[IO.File]::WriteAllText($config, "[general]`r`ndrivers = wave`r`n[wave]`r`nfile = $(Join-Path $Out 'sound.wav')`r`n")

function Invoke-Run([string] $name, [string[]] $taps, [string] $extra) {
  $log = Join-Path $Out "$name.txt"
  $clock = [Diagnostics.Stopwatch]::StartNew()
  # A program without a console is one that cmd doesn't wait for by itself.
  $line = "cmd /s /c `"start `"`" /b /wait $start --seconds $Seconds --picture $extra > `"$log`" 2>&1`""
  $id = [Hidden]::Run($line, $hidden)
  try {
    while (-not ((Test-Path $log) -and (Select-String -Path $log -Pattern '^\[ready\]' -Quiet))) {
      if ($clock.Elapsed.TotalSeconds -gt 20) { Get-Content $log; throw "$name never got ready" }
      Start-Sleep -Milliseconds 20
    }
    "$name ready after {0:N2} s" -f $clock.Elapsed.TotalSeconds
    $window = [Hidden]::Find('Fuzzbury')
    if ($window -eq [IntPtr]::Zero) { throw 'its window is not on the hidden desktop' }
    foreach ($tap in $taps) {
      $at = [IntPtr](($places[$tap][1] -shl 16) -bor $places[$tap][0])
      Start-Sleep -Milliseconds 1100
      [void][Hidden]::PostMessage($window, 0x200, [IntPtr]0, $at) # move
      [void][Hidden]::PostMessage($window, 0x201, [IntPtr]1, $at) # press
      Start-Sleep -Milliseconds 80
      # Windows notices that the real pointer is elsewhere and moves it there, so put it back before letting go.
      [void][Hidden]::PostMessage($window, 0x200, [IntPtr]1, $at)
      [void][Hidden]::PostMessage($window, 0x202, [IntPtr]0, $at) # let go
    }
    $p = Get-Process -Id $id -ErrorAction SilentlyContinue
    if ($p -and -not $p.WaitForExit(($Seconds + 10) * 1000)) { throw "$name did not end by itself" }
  } finally {
    # Only the process started here, with what it started.
    if (Get-Process -Id $id -ErrorAction SilentlyContinue) { taskkill /T /F /PID $id | Out-Null }
  }
  Get-Content $log
  $picture = Get-ChildItem $Out -Recurse -Filter 'picture.png' | Select-Object -First 1
  if ($picture) { Move-Item -Force $picture.FullName (Join-Path $Out "$name.png") }
}

[Hidden]::Open($hidden)
try {
  $env:ALSOFT_CONF = $config
  Invoke-Run 'first' @('adopt', 'pet', 'feed', 'radio', 'pet') ''
  Remove-Item Env:ALSOFT_CONF
  Invoke-Run 'second' @('feed', 'pet') '--mute --later 12'
  # The count of deeds goes on where the first run stopped, so it was the same home.
  $deeds = @('first', 'second' | ForEach-Object { ,@(Select-String -Path (Join-Path $Out "$_.txt") -Pattern '^\[save\] (\d+)' | ForEach-Object { [int]$_.Matches[0].Groups[1].Value }) })
  if (-not $deeds[0] -or $deeds[1][0] -ne $deeds[0][-1] + 1) { throw "the second run did not go on where the first one stopped: $($deeds[0]) and $($deeds[1])" }
  "deeds: $($deeds[0]), then $($deeds[1])"
  "saved in: " + (Get-ChildItem $Out -Recurse -Filter 'home-a.txt').DirectoryName.Substring($Out.Length)
} finally { [Hidden]::Close() }
