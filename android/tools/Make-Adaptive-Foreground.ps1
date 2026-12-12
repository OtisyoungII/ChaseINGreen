# Reproducibly separates the original metallic artwork from its near-black exterior.
# RGB values of retained artwork pixels are unchanged. The source is never modified.
$ErrorActionPreference = 'Stop'
$source = Join-Path $PSScriptRoot '..\app\src\main\res\drawable-nodpi\chase_launcher.png'
$target = Join-Path $PSScriptRoot '..\app\src\main\res\drawable-nodpi\chase_adaptive_foreground.png'
Add-Type -ReferencedAssemblies @([System.Drawing.Bitmap].Assembly.Location, (Join-Path $PSHOME 'System.Private.Windows.GdiPlus.dll'), (Join-Path $PSHOME 'System.Private.Windows.Core.dll'), [System.Drawing.Rectangle].Assembly.Location, [System.Collections.Generic.Queue[int]].Assembly.Location) -TypeDefinition @'
using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
public static class ChaseForeground {
    public static void Build(string source, string target) {
        using (var original = new Bitmap(source))
        using (var result = new Bitmap(original.Width, original.Height, PixelFormat.Format32bppArgb)) {
            int w = original.Width, h = original.Height;
            var rect = new Rectangle(0, 0, w, h);
            var input = original.LockBits(rect, ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
            var output = result.LockBits(rect, ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
            try {
                var pixels = new byte[input.Stride * h];
                Marshal.Copy(input.Scan0, pixels, 0, pixels.Length);
                var exterior = new bool[w * h];
                var queue = new int[w * h];
                int head = 0, tail = 0;
                Action<int> offer = index => {
                    if (exterior[index]) return;
                    int x = index % w, y = index / w, offset = y * input.Stride + x * 4;
                    int brightest = Math.Max(pixels[offset], Math.Max(pixels[offset + 1], pixels[offset + 2]));
                    if (brightest > 52) return;
                    exterior[index] = true;
                    queue[tail++] = index;
                };
                for (int x = 0; x < w; x++) { offer(x); offer((h - 1) * w + x); }
                for (int y = 0; y < h; y++) { offer(y * w); offer(y * w + w - 1); }
                while (head < tail) {
                    int index = queue[head++], x = index % w, y = index / w;
                    if (x > 0) offer(index - 1);
                    if (x + 1 < w) offer(index + 1);
                    if (y > 0) offer(index - w);
                    if (y + 1 < h) offer(index + w);
                }
                for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) {
                    int offset = y * input.Stride + x * 4;
                    if (exterior[y * w + x]) pixels[offset + 3] = 0;
                }
                Marshal.Copy(pixels, 0, output.Scan0, pixels.Length);
            } finally {
                original.UnlockBits(input);
                result.UnlockBits(output);
            }
            using (var padded = new Bitmap(w, h, PixelFormat.Format32bppArgb))
            using (var graphics = Graphics.FromImage(padded)) {
                graphics.Clear(Color.Transparent);
                graphics.InterpolationMode = System.Drawing.Drawing2D.InterpolationMode.HighQualityBicubic;
                int art = (int)(w * 0.70);
                graphics.DrawImage(result, new Rectangle((w - art) / 2, (h - art) / 2, art, art));
                padded.Save(target, ImageFormat.Png);
            }
        }
    }
}
'@
[ChaseForeground]::Build((Resolve-Path $source).Path, $target)
Write-Output $target
