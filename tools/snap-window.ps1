# Saves one window as PNG, even when part of it is off the screen (PrintWindow). Test branch only.
param([long]$hwnd, [int]$w, [int]$h, [string]$out)
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
using System.Drawing;
public class WinCap {
    [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr hwnd, IntPtr hdc, uint flags);
    public static void Grab(IntPtr hwnd, int w, int h, string path) {
        Bitmap b = new Bitmap(w, h);
        using (Graphics g = Graphics.FromImage(b)) {
            IntPtr hdc = g.GetHdc();
            PrintWindow(hwnd, hdc, 2);        // 2 = PW_RENDERFULLCONTENT
            g.ReleaseHdc(hdc);
        }
        b.Save(path, System.Drawing.Imaging.ImageFormat.Png);
        b.Dispose();
    }
}
"@
[WinCap]::Grab([IntPtr]$hwnd, $w, $h, $out)
