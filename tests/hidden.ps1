# Runs a program on a Windows desktop of its own, which is never shown, and ends with its exit code. For hidden.js,
# which gives the command line and its own process id:
#
#   $env:FUZZBURY_HIDDEN        what to run
#   $env:FUZZBURY_HIDDEN_FOR    when this process ends, everything here ends as well
#
# Everything that is started lies in one job. Windows ends all of it with this script, however that ends, and the
# desktop goes with the last program on it.
$ErrorActionPreference = 'Stop'

Add-Type -TypeDefinition @'
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
using System.Text;
public static class Apart {
  [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)] struct Startup {
    public int cb; public string reserved, desktop, title; public int x, y, w, h, cx, cy, fill, flags;
    public short show, reserved2; public IntPtr more, stdin, stdout, stderr; }
  [StructLayout(LayoutKind.Sequential)] struct Started { public IntPtr process, thread; public int pid, tid; }
  [DllImport("user32", CharSet = CharSet.Unicode, SetLastError = true)] static extern IntPtr CreateDesktop(string name, IntPtr a, IntPtr b, int flags, uint access, IntPtr c);
  [DllImport("kernel32", CharSet = CharSet.Unicode, SetLastError = true)] static extern bool CreateProcess(string app, StringBuilder line, IntPtr a, IntPtr b, bool inherit, int flags, IntPtr env, string folder, ref Startup startup, out Started started);
  [DllImport("kernel32", SetLastError = true)] static extern IntPtr CreateJobObject(IntPtr security, string name);
  [DllImport("kernel32", SetLastError = true)] static extern bool SetInformationJobObject(IntPtr job, int what, byte[] limits, int size);
  [DllImport("kernel32", SetLastError = true)] static extern bool AssignProcessToJobObject(IntPtr job, IntPtr process);
  [DllImport("kernel32")] static extern bool TerminateProcess(IntPtr process, uint code);
  [DllImport("kernel32")] static extern uint ResumeThread(IntPtr thread);
  [DllImport("kernel32", SetLastError = true)] static extern IntPtr OpenProcess(uint access, bool inherit, int pid);
  [DllImport("kernel32")] static extern IntPtr GetStdHandle(int which);
  [DllImport("kernel32")] static extern bool SetHandleInformation(IntPtr handle, int mask, int flags);
  [DllImport("kernel32", SetLastError = true)] static extern int WaitForMultipleObjects(int count, IntPtr[] handles, bool all, int ms);
  [DllImport("kernel32", SetLastError = true)] static extern bool GetExitCodeProcess(IntPtr process, out int code);

  static IntPtr Handle(int which) { var handle = GetStdHandle(which); SetHandleInformation(handle, 1, 1); return handle; } // to be inherited
  static void Must(bool fine) { if (!fine) throw new Win32Exception(); }

  public static int Run(string line, string name, int pid) {
    var caller = OpenProcess(0x100000, false, pid); // only to wait for it
    Must(caller != IntPtr.Zero);
    Must(CreateDesktop(name, IntPtr.Zero, IntPtr.Zero, 0, 0x10000000, IntPtr.Zero) != IntPtr.Zero);
    var job = CreateJobObject(IntPtr.Zero, null);
    Must(job != IntPtr.Zero);
    var limits = new byte[IntPtr.Size == 8 ? 144 : 112]; // JOBOBJECT_EXTENDED_LIMIT_INFORMATION
    BitConverter.GetBytes(0x2000).CopyTo(limits, 16); // end everything in it when its last handle goes
    Must(SetInformationJobObject(job, 9, limits, limits.Length));
    var s = new Startup(); s.cb = Marshal.SizeOf(typeof(Startup)); s.desktop = name;
    s.flags = 0x100; s.stdin = Handle(-10); s.stdout = Handle(-11); s.stderr = Handle(-12);
    Started p;
    Must(CreateProcess(null, new StringBuilder(line), IntPtr.Zero, IntPtr.Zero, true, 4, IntPtr.Zero, null, ref s, out p)); // waits until it is in the job
    if (!AssignProcessToJobObject(job, p.process)) { var why = new Win32Exception(); TerminateProcess(p.process, 1); throw why; }
    ResumeThread(p.thread);
    if (WaitForMultipleObjects(2, new[] { p.process, caller }, false, -1) != 0) return 1;
    int code;
    Must(GetExitCodeProcess(p.process, out code));
    return code;
  }
}
'@
exit [Apart]::Run($env:FUZZBURY_HIDDEN, "FuzzburyTest$PID", $env:FUZZBURY_HIDDEN_FOR) # each run has a desktop of its own
