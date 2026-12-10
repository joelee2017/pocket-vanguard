param(
    [Parameter(Mandatory=$true)][string]$InputImage,
    [Parameter(Mandatory=$true)][string]$Prefix,
    [string]$OutDir = "D:\project\mecha-game\art\placeholder",
    [string]$PreviewPath = "",
    [int]$Cols = 2,
    [int]$Rows = 2,
    [int]$TargetSize = 44,
    [ValidateSet("auto","amber","green","red","cyan","none")][string]$EmissiveMode = "auto",
    [double]$DarkThreshold = 0.24,
    [double]$DarkRatioMin = 0.26
)

$code = @'
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;

public static class SheetToFourShade {
    static bool IsWhite(Color c) {
        return c.R > 219 && c.G > 219 && c.B > 219 && Math.Abs((int)c.R - (int)c.B) < 22;
    }

    static bool IsEmissive(Color c, string mode) {
        if (mode == "none") return false;
        if (mode == "amber") return c.R > 195 && c.G > 110 && c.B < 85;
        if (mode == "green") return c.G > 175 && c.R < 110 && c.B < 130;
        if (mode == "red") return c.R > 185 && c.G < 80 && c.B < 80;
        if (mode == "cyan") return c.B > 185 && c.G > 150 && c.R < 110;
        // auto: 任意高飽和亮色發光點（護目鏡、雷射眼、噴射火光）
        int max = Math.Max(c.R, Math.Max(c.G, c.B));
        int min = Math.Min(c.R, Math.Min(c.G, c.B));
        return max > 175 && (max - min) > 85;
    }

    public static void Run(
        string srcPath, string outDir, string prefix, string previewPath,
        int cols, int rows, int targetSize, string emissiveMode,
        double darkThreshold, double darkRatioMin
    ) {
        Directory.CreateDirectory(outDir);
        string[] defaultNames = { "idle_0", "idle_1", "dash_0", "fire_0" };
        var imgs = new List<Bitmap>();

        using (var src = new Bitmap(srcPath)) {
            int cw = src.Width / cols;
            int ch = src.Height / rows;
            int idx = 0;
            for (int r = 0; r < rows; r++) {
                for (int c = 0; c < cols; c++) {
                    string suffix = (cols == 2 && rows == 2 && idx < 4) ? defaultNames[idx] : idx.ToString();
                    string outFile = Path.Combine(outDir, prefix + "_" + suffix + ".png");
                    imgs.Add(ConvertCell(src, cw, ch, c, r, targetSize, emissiveMode, darkThreshold, darkRatioMin, outFile));
                    idx++;
                }
            }
        }

        if (!string.IsNullOrEmpty(previewPath)) {
            Directory.CreateDirectory(Path.GetDirectoryName(previewPath));
            SavePreview(imgs.ToArray(), targetSize, previewPath);
        }
        foreach (var im in imgs) im.Dispose();
    }

    static Bitmap ConvertCell(
        Bitmap src, int cw, int ch, int col, int row, int targetSize,
        string emissiveMode, double darkThreshold, double darkRatioMin, string outPath
    ) {
        int ox0 = col * cw, oy0 = row * ch;
        var bg = new bool[cw, ch];
        var q = new Queue<Point>();
        for (int x = 0; x < cw; x++) { q.Enqueue(new Point(x, 0)); q.Enqueue(new Point(x, ch - 1)); }
        for (int y = 0; y < ch; y++) { q.Enqueue(new Point(0, y)); q.Enqueue(new Point(cw - 1, y)); }
        while (q.Count > 0) {
            var p = q.Dequeue();
            if (p.X < 0 || p.Y < 0 || p.X >= cw || p.Y >= ch || bg[p.X, p.Y]) continue;
            if (!IsWhite(src.GetPixel(ox0 + p.X, oy0 + p.Y))) continue;
            bg[p.X, p.Y] = true;
            q.Enqueue(new Point(p.X + 1, p.Y)); q.Enqueue(new Point(p.X - 1, p.Y));
            q.Enqueue(new Point(p.X, p.Y + 1)); q.Enqueue(new Point(p.X, p.Y - 1));
        }

        int minX = cw, maxX = -1, minY = ch, maxY = -1;
        for (int y = 0; y < ch; y++) for (int x = 0; x < cw; x++) {
            if (!bg[x, y]) {
                if (x < minX) minX = x; if (x > maxX) maxX = x;
                if (y < minY) minY = y; if (y > maxY) maxY = y;
            }
        }
        if (maxX < minX) throw new Exception("Empty cell (" + col + "," + row + ")");

        int bw = maxX - minX + 1, bh = maxY - minY + 1;
        int innerMax = targetSize - 4; // 保留 2px 安全邊距給 1px 外框
        double scale = Math.Min((double)innerMax / bw, (double)innerMax / bh);
        int nw = Math.Max(1, (int)Math.Round(bw * scale));
        int nh = Math.Max(1, (int)Math.Round(bh * scale));

        var grid = new int[targetSize, targetSize];
        for (int y = 0; y < targetSize; y++) for (int x = 0; x < targetSize; x++) grid[x, y] = -1;
        int offX = (targetSize - nw) / 2;
        int offY = (targetSize - 2) - nh;

        for (int y = 0; y < nh; y++) {
            int sy0 = Math.Max(0, (int)Math.Floor(y / scale));
            int sy1 = Math.Min(bh - 1, (int)Math.Floor((y + 1) / scale));
            for (int x = 0; x < nw; x++) {
                int sx0 = Math.Max(0, (int)Math.Floor(x / scale));
                int sx1 = Math.Min(bw - 1, (int)Math.Floor((x + 1) / scale));

                int total = 0, fg = 0, darkCount = 0, emissiveCount = 0;
                double lumSum = 0.0;
                for (int py = sy0; py <= sy1; py++) for (int px = sx0; px <= sx1; px++) {
                    total++;
                    if (bg[minX + px, minY + py]) continue;
                    fg++;
                    var c = src.GetPixel(ox0 + minX + px, oy0 + minY + py);
                    double lum = (0.299 * c.R + 0.587 * c.G + 0.114 * c.B) / 255.0;
                    lumSum += lum;
                    if (lum < darkThreshold) darkCount++;
                    if (IsEmissive(c, emissiveMode)) emissiveCount++;
                }

                if (fg * 2 < total) continue;
                double avgLum = lumSum / fg;
                double darkRatio = (double)darkCount / fg;
                double emisRatio = (double)emissiveCount / fg;

                int lvl;
                if (emisRatio >= 0.30) lvl = 0;
                else if (darkRatio >= darkRatioMin || avgLum < darkThreshold) lvl = 3;
                else if (avgLum > 0.55) lvl = 0;
                else if (avgLum > 0.38) lvl = 1;
                else lvl = 2;

                grid[offX + x, offY + y] = lvl;
            }
        }

        Color[] cols = {
            Color.FromArgb(255, 255, 255, 255),
            Color.FromArgb(255, 168, 168, 168),
            Color.FromArgb(255, 84, 84, 84),
            Color.FromArgb(255, 0, 0, 0)
        };
        Color transp = Color.FromArgb(0, 0, 0, 0);
        int[] dx = {1, -1, 0, 0}, dy = {0, 0, 1, -1};

        var outBmp = new Bitmap(targetSize, targetSize, PixelFormat.Format32bppArgb);
        for (int y = 0; y < targetSize; y++) for (int x = 0; x < targetSize; x++) {
            int v = grid[x, y];
            if (v >= 0) {
                outBmp.SetPixel(x, y, cols[v]);
            } else {
                bool border = false;
                for (int d = 0; d < 4; d++) {
                    int nx = x + dx[d], ny = y + dy[d];
                    if (nx >= 0 && ny >= 0 && nx < targetSize && ny < targetSize && grid[nx, ny] >= 0) { border = true; break; }
                }
                outBmp.SetPixel(x, y, border ? cols[3] : transp);
            }
        }
        outBmp.Save(outPath, ImageFormat.Png);
        Console.WriteLine("Saved " + outPath + " (" + bw + "x" + bh + " -> " + nw + "x" + nh + ")");
        return outBmp;
    }

    static void SavePreview(Bitmap[] imgs, int sz, string previewPath) {
        Color[][] pals = {
            new[] { ColorTranslator.FromHtml("#9BBC0F"), ColorTranslator.FromHtml("#8BAC0F"), ColorTranslator.FromHtml("#306230"), ColorTranslator.FromHtml("#0F380F") },
            new[] { ColorTranslator.FromHtml("#E0F8D0"), ColorTranslator.FromHtml("#88C070"), ColorTranslator.FromHtml("#346856"), ColorTranslator.FromHtml("#081820") },
            new[] { ColorTranslator.FromHtml("#F8D878"), ColorTranslator.FromHtml("#D08828"), ColorTranslator.FromHtml("#783810"), ColorTranslator.FromHtml("#280800") },
        };
        int sc = Math.Max(4, 240 / sz), pad = 4;
        int w = (sz + pad) * imgs.Length * sc + pad * sc;
        int h = (sz + pad) * pals.Length * sc + pad * sc;
        using (var sheet = new Bitmap(w, h))
        using (var g = Graphics.FromImage(sheet)) {
            for (int r = 0; r < pals.Length; r++) {
                var P = pals[r];
                using (var br = new SolidBrush(P[1])) g.FillRectangle(br, 0, r * (sz + pad) * sc, w, (sz + pad + 4) * sc);
                for (int i = 0; i < imgs.Length; i++) {
                    int bx = pad + i * (sz + pad);
                    int by = r * (sz + pad) + pad / 2;
                    for (int y = 0; y < sz; y++) for (int x = 0; x < sz; x++) {
                        var c = imgs[i].GetPixel(x, y);
                        if (c.A < 128) continue;
                        int lvl = c.R > 210 ? 0 : (c.R > 125 ? 1 : (c.R > 40 ? 2 : 3));
                        using (var br = new SolidBrush(P[lvl])) g.FillRectangle(br, (bx + x) * sc, (by + y) * sc, sc, sc);
                    }
                }
            }
            sheet.Save(previewPath, ImageFormat.Png);
        }
    }
}
'@

Add-Type -TypeDefinition $code -ReferencedAssemblies System.Drawing
[SheetToFourShade]::Run($InputImage, $OutDir, $Prefix, $PreviewPath, $Cols, $Rows, $TargetSize, $EmissiveMode, $DarkThreshold, $DarkRatioMin)
