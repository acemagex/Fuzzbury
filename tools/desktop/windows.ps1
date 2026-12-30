# Gives a program for Windows our icon and our name. tools/desktop.js calls it for its copy of love.exe,
# before the game is put behind it: Windows would drop whatever follows the program itself.
#
#   powershell -ExecutionPolicy Bypass -File tools/desktop/windows.ps1 -Exe <file> -Icon <ico> -Name Fuzzbury -Version "test 1a2b3c4"
#
# Both lie inside the program as "resources", and Windows itself has the functions that change them.
param([Parameter(Mandatory)] [string] $Exe, [Parameter(Mandatory)] [string] $Icon, [Parameter(Mandatory)] [string] $Name,
  [Parameter(Mandatory)] [string] $Version, [string] $About = "Made with L$([char]0xD6)VE. All licences: licences.txt")
$ErrorActionPreference = 'Stop'

Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
public static class Resources {
  delegate bool EachName(IntPtr module, IntPtr type, IntPtr name, IntPtr extra);
  delegate bool EachLanguage(IntPtr module, IntPtr type, IntPtr name, ushort language, IntPtr extra);
  [DllImport("kernel32", CharSet = CharSet.Unicode, SetLastError = true)] static extern IntPtr LoadLibraryEx(string file, IntPtr zero, uint how);
  [DllImport("kernel32")] static extern bool FreeLibrary(IntPtr module);
  [DllImport("kernel32", CharSet = CharSet.Unicode)] static extern bool EnumResourceNames(IntPtr module, IntPtr type, EachName each, IntPtr extra);
  [DllImport("kernel32", CharSet = CharSet.Unicode)] static extern bool EnumResourceLanguages(IntPtr module, IntPtr type, IntPtr name, EachLanguage each, IntPtr extra);
  [DllImport("kernel32", CharSet = CharSet.Unicode, SetLastError = true)] static extern IntPtr BeginUpdateResource(string file, bool empty);
  [DllImport("kernel32", CharSet = CharSet.Unicode, SetLastError = true)] static extern bool UpdateResource(IntPtr update, IntPtr type, IntPtr name, ushort language, byte[] data, int size);
  [DllImport("kernel32", CharSet = CharSet.Unicode, SetLastError = true)] static extern bool EndUpdateResource(IntPtr update, bool discard);

  const int ICON = 3, ICONS = 14, VERSION = 16;
  const ushort ENGLISH = 1033;

  // A name is a number or a text; Windows takes both as an address.
  static void Put(IntPtr update, int type, object name, ushort language, byte[] data) {
    var called = name is string ? Marshal.StringToHGlobalUni((string)name) : (IntPtr)(int)name;
    if (!UpdateResource(update, (IntPtr)type, called, language, data, data == null ? 0 : data.Length)) throw new Win32Exception();
  }

  public static int Change(string exe, string icon, string name, string version, string about) {
    // What the program has now has to go: Windows shows the first icon that it finds.
    var old = new List<Tuple<int, object, ushort>>();
    var module = LoadLibraryEx(exe, IntPtr.Zero, 2); // only to look inside
    if (module == IntPtr.Zero) throw new Win32Exception();
    foreach (var type in new[] { ICON, ICONS, VERSION })
      EnumResourceNames(module, (IntPtr)type, (m, t, n, e) => {
        var called = (long)n < 65536 ? (object)(int)n : Marshal.PtrToStringUni(n);
        return EnumResourceLanguages(m, t, n, (m2, t2, n2, language, e2) => { old.Add(Tuple.Create(type, called, language)); return true; }, IntPtr.Zero);
      }, IntPtr.Zero);
    FreeLibrary(module);
    if (old.Count == 0) throw new Exception("found no icon in " + exe + ", so this isn't the program we know");

    var update = BeginUpdateResource(exe, false);
    if (update == IntPtr.Zero) throw new Win32Exception();
    foreach (var o in old) Put(update, o.Item1, o.Item2, o.Item3, null);

    // An .ico file is a list and pictures. Inside a program the list names each picture's number, not its place.
    var ico = File.ReadAllBytes(icon);
    int count = BitConverter.ToUInt16(ico, 4);
    var list = new MemoryStream();
    list.Write(ico, 0, 6);
    for (int i = 0; i < count; i++) {
      int line = 6 + 16 * i, size = BitConverter.ToInt32(ico, line + 8);
      var picture = new byte[size];
      Array.Copy(ico, BitConverter.ToInt32(ico, line + 12), picture, 0, size);
      Put(update, ICON, i + 1, ENGLISH, picture);
      list.Write(ico, line, 12);
      list.Write(BitConverter.GetBytes((ushort)(i + 1)), 0, 2);
    }
    Put(update, ICONS, 1, ENGLISH, list.ToArray());
    Put(update, VERSION, 1, ENGLISH, About(name, version, about));
    if (!EndUpdateResource(update, false)) throw new Win32Exception();
    return old.Count;
  }

  // One block: its length, the length of its value, 1 for text, its name, the value, the blocks inside.
  static byte[] Block(string name, byte[] value, bool text, params byte[][] inside) {
    var b = new MemoryStream();
    b.Write(new byte[2], 0, 2);
    b.Write(BitConverter.GetBytes((ushort)(text ? value.Length / 2 : value.Length)), 0, 2);
    b.Write(BitConverter.GetBytes((ushort)(text ? 1 : 0)), 0, 2);
    var title = Encoding.Unicode.GetBytes(name + "\0");
    b.Write(title, 0, title.Length);
    while (b.Length % 4 != 0) b.WriteByte(0);
    b.Write(value, 0, value.Length);
    foreach (var one in inside) { while (b.Length % 4 != 0) b.WriteByte(0); b.Write(one, 0, one.Length); }
    var bytes = b.ToArray();
    BitConverter.GetBytes((ushort)bytes.Length).CopyTo(bytes, 0);
    return bytes;
  }
  static byte[] Text(string name, string value) { return Block(name, Encoding.Unicode.GetBytes(value + "\0"), true); }

  static byte[] About(string name, string version, string about) {
    var about2 = new MemoryStream();
    // The mark, its form, four numbers of a version, which flags count, none set, Windows, a program.
    foreach (var n in new uint[] { 0xFEEF04BD, 0x10000, 0, 0, 0, 0, 0x3F, 0, 0x40004, 1, 0, 0, 0 }) about2.Write(BitConverter.GetBytes(n), 0, 4);
    return Block("VS_VERSION_INFO", about2.ToArray(), false,
      Block("StringFileInfo", new byte[0], true, Block("040904B0", new byte[0], true,
        Text("FileDescription", name), Text("ProductName", name), Text("InternalName", name), Text("OriginalFilename", name + ".exe"),
        Text("FileVersion", version), Text("ProductVersion", version), Text("LegalCopyright", about))),
      Block("VarFileInfo", new byte[0], true, Block("Translation", new byte[] { 0x09, 0x04, 0xB0, 0x04 }, false)));
  }
}
'@

$full = (Resolve-Path $Exe).Path
[void][Resources]::Change($full, (Resolve-Path $Icon).Path, $Name, $Version, $About)

# Ask Windows what it sees now.
$seen = (Get-Item $full).VersionInfo
if ($seen.FileDescription -ne $Name -or $seen.ProductVersion -ne $Version) { throw "Windows reads another name or version: $($seen.FileDescription), $($seen.ProductVersion)" }
