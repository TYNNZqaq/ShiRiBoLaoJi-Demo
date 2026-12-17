param(
    [string]$ProjectRoot = (Split-Path -Parent $PSScriptRoot),
    [string]$ReportPath = ''
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
if (-not ('HeyigangSheetCleaner' -as [type])) {
    Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

public static class HeyigangSheetCleaner {
    public const int CellWidth = 240;
    public const int CellHeight = 450;
    public const int Columns = 12;
    public const int Rows = 2;
    public const int OutWidth = CellWidth * Columns;
    public const int OutHeight = CellHeight * Rows;

    static double Luma(byte b, byte g, byte r) {
        return 0.299 * r + 0.587 * g + 0.114 * b;
    }

    static byte ClampByte(double v) {
        if (v < 0.0) return 0;
        if (v > 255.0) return 255;
        return (byte)Math.Round(v);
    }

    // Mitchell-Netravali (B=1/3, C=1/3) avoids negative-lobe ringing halos on high-contrast character edges.
    static double Mitchell(double x) {
        x = Math.Abs(x);
        const double B = 1.0 / 3.0, C = 1.0 / 3.0;
        if (x < 1.0)
            return ((12 - 9*B - 6*C)*x*x*x + (-18 + 12*B + 6*C)*x*x + (6 - 2*B)) / 6.0;
        if (x < 2.0)
            return ((-B - 6*C)*x*x*x + (6*B + 30*C)*x*x + (-12*B - 48*C)*x + (8*B + 24*C)) / 6.0;
        return 0.0;
    }

    public static double[] Measure(byte[] pixels) {
        long edges = 0, bright = 0, bright601 = 0, dirtyClear = 0;
        for (int p = 0; p < pixels.Length; p += 4) {
            int a = pixels[p + 3];
            if (a == 0 && (pixels[p] != 0 || pixels[p+1] != 0 || pixels[p+2] != 0)) dirtyClear++;
            if (a >= 11 && a <= 229) {
                edges++;
                if ((pixels[p] + pixels[p+1] + pixels[p+2]) / 3.0 > 200.0) bright++;
                if (Luma(pixels[p], pixels[p+1], pixels[p+2]) > 200.0) bright601++;
            }
        }
        return new double[] {edges, bright, edges == 0 ? 0 : (double)bright / edges, dirtyClear, bright601, edges == 0 ? 0 : (double)bright601 / edges};
    }

    static byte[] ReadArgb(string path, out int width, out int height) {
        using (Bitmap bmp = new Bitmap(path)) {
            if (bmp.PixelFormat != PixelFormat.Format32bppArgb)
                throw new InvalidOperationException("Expected Format32bppArgb source: " + path);
            width = bmp.Width;
            height = bmp.Height;
            BitmapData data = bmp.LockBits(new Rectangle(0, 0, width, height), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
            byte[] buf = new byte[width * height * 4];
            try {
                for (int y = 0; y < height; y++)
                    Marshal.Copy(IntPtr.Add(data.Scan0, y * data.Stride), buf, y * width * 4, width * 4);
            } finally {
                bmp.UnlockBits(data);
            }
            return buf;
        }
    }

    public static double[] Run(string idleSource, string walkSource, string destination) {
        int idleW, idleH, walkW, walkH;
        byte[] idleSrc = ReadArgb(idleSource, out idleW, out idleH);
        if (idleW != 1920 || idleH != 900)
            throw new InvalidOperationException("Expected 1920x900 idle source");
        byte[] walkSrc = ReadArgb(walkSource, out walkW, out walkH);
        if (walkW < 512 || walkH < 128)
            throw new InvalidOperationException("Unexpected walk strip dimensions");

        byte[] dst = new byte[OutWidth * OutHeight * 4];
        long bled = 0, cleared = 0;

        // 1. Process Row 0 (idle Col 0..7 from 192x450 cells) into 240x450 cells shifted +22px.
        byte[] idleClean = (byte[])idleSrc.Clone();
        for (int y = 0; y < 450; y++) for (int x = 0; x < 1536; x++) {
            int p = (y * idleW + x) * 4, a = idleSrc[p + 3];
            if (a == 0) { idleClean[p] = idleClean[p+1] = idleClean[p+2] = idleClean[p+3] = 0; continue; }
            if (a >= 220) continue;
            int nearest = int.MaxValue, count = 0, b = 0, g = 0, r = 0;
            int cellX = x / 192 * 192;
            for (int radius = 1; radius <= 2 && count == 0; radius++) {
                for (int dy = -radius; dy <= radius; dy++) for (int dx = -radius; dx <= radius; dx++) {
                    int nx = x + dx, ny = y + dy, dist = dx*dx + dy*dy;
                    if (nx < cellX || nx >= cellX + 192 || ny < 0 || ny >= 450) continue;
                    int q = (ny * idleW + nx) * 4;
                    if (idleSrc[q+3] < 220 || dist > nearest) continue;
                    if (dist < nearest) { nearest = dist; count = b = g = r = 0; }
                    b += idleSrc[q]; g += idleSrc[q+1]; r += idleSrc[q+2]; count++;
                }
            }
            if (count > 0) {
                idleClean[p] = (byte)((b + count/2) / count);
                idleClean[p+1] = (byte)((g + count/2) / count);
                idleClean[p+2] = (byte)((r + count/2) / count);
                bled++;
            } else if (a <= 16 && (idleSrc[p] + idleSrc[p+1] + idleSrc[p+2]) / 3.0 > 210.0) {
                idleClean[p] = idleClean[p+1] = idleClean[p+2] = idleClean[p+3] = 0;
                cleared++;
            }
        }
        for (int col = 0; col < 8; col++) {
            for (int y = 0; y < 450; y++) for (int x = 0; x < 192; x++) {
                int sp = (y * idleW + col * 192 + x) * 4;
                int dp = (y * OutWidth + col * CellWidth + x + 22) * 4;
                dst[dp] = idleClean[sp]; dst[dp+1] = idleClean[sp+1]; dst[dp+2] = idleClean[sp+2]; dst[dp+3] = idleClean[sp+3];
            }
        }

        // 2. Segment and clean the 12-frame walk strip, then place into Row 1 Col 0..11.
        bool[] colFg = new bool[walkW];
        for (int x = 0; x < walkW; x++)
            for (int y = 0; y < walkH; y++)
                if (walkSrc[(y * walkW + x) * 4 + 3] > 0) { colFg[x] = true; break; }
        List<int[]> segs = new List<int[]>();
        bool inSeg = false; int segStart = 0;
        for (int x = 0; x <= walkW; x++) {
            bool on = (x < walkW) && colFg[x];
            if (on && !inSeg) { inSeg = true; segStart = x; }
            else if (!on && inSeg) { inSeg = false; segs.Add(new int[]{segStart, x - 1}); }
        }
        if (segs.Count != Columns)
            throw new InvalidOperationException("Expected 12 walk segments, got " + segs.Count);

        const double walkScale = 390.0 / 153.0;
        const double targetFootY = 421.0;
        const double targetCenterX = 120.0;

        for (int i = 0; i < Columns; i++) {
            int x0 = segs[i][0], x1 = segs[i][1];
            int segW = x1 - x0 + 1;
            int pad = 4;
            int bufW = segW + pad * 2, bufH = walkH + pad * 2;
            byte[] segAlpha = new byte[bufW * bufH];
            byte[] segRgb = new byte[bufW * bufH * 3];
            bool[] isPureInterior = new bool[bufW * bufH];

            for (int y = 0; y < walkH; y++) for (int x = 0; x < segW; x++) {
                int sp = (y * walkW + (x0 + x)) * 4;
                int idx = (y + pad) * bufW + (x + pad);
                segAlpha[idx] = walkSrc[sp + 3];
                segRgb[idx * 3] = walkSrc[sp];
                segRgb[idx * 3 + 1] = walkSrc[sp + 1];
                segRgb[idx * 3 + 2] = walkSrc[sp + 2];
            }

            // Clear stray faint white fringe specks around silhouette before color bleed.
            for (int y = pad; y < walkH + pad; y++) for (int x = pad; x < segW + pad; x++) {
                int idx = y * bufW + x;
                int a = segAlpha[idx];
                if (a == 0 || a > 32) continue;
                if (Luma(segRgb[idx*3], segRgb[idx*3+1], segRgb[idx*3+2]) <= 195.0) continue;
                bool adjSolid = (segAlpha[idx-1] >= 220) || (segAlpha[idx+1] >= 220) ||
                                (segAlpha[idx-bufW] >= 220) || (segAlpha[idx+bufW] >= 220);
                if (!adjSolid || a <= 12) {
                    segAlpha[idx] = 0;
                    cleared++;
                }
            }

            // Tier-1 interior: a == 255 and all 4-neighbors >= 252 so white matte cannot leak outward.
            for (int y = 1; y < bufH - 1; y++) for (int x = 1; x < bufW - 1; x++) {
                int idx = y * bufW + x;
                if (segAlpha[idx] == 255 &&
                    segAlpha[idx - 1] >= 252 && segAlpha[idx + 1] >= 252 &&
                    segAlpha[idx - bufW] >= 252 && segAlpha[idx + bufW] >= 252) {
                    isPureInterior[idx] = true;
                }
            }

            byte[] cleanRgb = (byte[])segRgb.Clone();
            bool[] hasValidColor = (bool[])isPureInterior.Clone();

            for (int y = 0; y < bufH; y++) for (int x = 0; x < bufW; x++) {
                int idx = y * bufW + x;
                int a = segAlpha[idx];
                if (isPureInterior[idx]) continue;

                bool touchesOutside = (x > 0 && segAlpha[idx - 1] < 245) || (x + 1 < bufW && segAlpha[idx + 1] < 245) ||
                                      (y > 0 && segAlpha[idx - bufW] < 245) || (y + 1 < bufH && segAlpha[idx + bufW] < 245);
                if (a == 0 || a < 254 || touchesOutside) {
                    int nearest = int.MaxValue, count = 0, b = 0, g = 0, r = 0;
                    for (int rad = 1; rad <= 4 && count == 0; rad++) {
                        for (int dy = -rad; dy <= rad; dy++) for (int dx = -rad; dx <= rad; dx++) {
                            int nx = x + dx, ny = y + dy;
                            if (nx < 0 || nx >= bufW || ny < 0 || ny >= bufH) continue;
                            int nidx = ny * bufW + nx;
                            if (!isPureInterior[nidx]) continue;
                            int dist = dx*dx + dy*dy;
                            if (dist > nearest) continue;
                            if (dist < nearest) { nearest = dist; count = b = g = r = 0; }
                            b += segRgb[nidx*3]; g += segRgb[nidx*3+1]; r += segRgb[nidx*3+2]; count++;
                        }
                    }
                    if (count == 0) {
                        for (int rad = 1; rad <= 4 && count == 0; rad++) {
                            for (int dy = -rad; dy <= rad; dy++) for (int dx = -rad; dx <= rad; dx++) {
                                int nx = x + dx, ny = y + dy;
                                if (nx < 0 || nx >= bufW || ny < 0 || ny >= bufH) continue;
                                int nidx = ny * bufW + nx;
                                if (segAlpha[nidx] < 255) continue;
                                int dist = dx*dx + dy*dy;
                                if (dist > nearest) continue;
                                if (dist < nearest) { nearest = dist; count = b = g = r = 0; }
                                b += segRgb[nidx*3]; g += segRgb[nidx*3+1]; r += segRgb[nidx*3+2]; count++;
                            }
                        }
                    }
                    if (count > 0) {
                        byte nb = (byte)((b + count/2)/count), ng = (byte)((g + count/2)/count), nr = (byte)((r + count/2)/count);
                        if (a >= 254) {
                            if (Luma(segRgb[idx*3], segRgb[idx*3+1], segRgb[idx*3+2]) > Luma(nb, ng, nr) + 22.0) {
                                cleanRgb[idx*3] = nb; cleanRgb[idx*3+1] = ng; cleanRgb[idx*3+2] = nr;
                                bled++;
                            }
                        } else {
                            cleanRgb[idx*3] = nb; cleanRgb[idx*3+1] = ng; cleanRgb[idx*3+2] = nr;
                            if (a > 0) bled++;
                        }
                        hasValidColor[idx] = true;
                    }
                } else {
                    hasValidColor[idx] = true;
                }
            }

            // Mild luminance-only unsharp mask restricted to Tier-1 interior pixels.
            byte[] sharpRgb = (byte[])cleanRgb.Clone();
            const double sharpAmt = 0.35;
            for (int y = 1; y < bufH - 1; y++) for (int x = 1; x < bufW - 1; x++) {
                int idx = y * bufW + x;
                if (!isPureInterior[idx]) continue;
                double blurL = (
                    Luma(cleanRgb[(idx-bufW-1)*3], cleanRgb[(idx-bufW-1)*3+1], cleanRgb[(idx-bufW-1)*3+2]) +
                    2.0*Luma(cleanRgb[(idx-bufW)*3], cleanRgb[(idx-bufW)*3+1], cleanRgb[(idx-bufW)*3+2]) +
                    Luma(cleanRgb[(idx-bufW+1)*3], cleanRgb[(idx-bufW+1)*3+1], cleanRgb[(idx-bufW+1)*3+2]) +
                    2.0*Luma(cleanRgb[(idx-1)*3], cleanRgb[(idx-1)*3+1], cleanRgb[(idx-1)*3+2]) +
                    4.0*Luma(cleanRgb[idx*3], cleanRgb[idx*3+1], cleanRgb[idx*3+2]) +
                    2.0*Luma(cleanRgb[(idx+1)*3], cleanRgb[(idx+1)*3+1], cleanRgb[(idx+1)*3+2]) +
                    Luma(cleanRgb[(idx+bufW-1)*3], cleanRgb[(idx+bufW-1)*3+1], cleanRgb[(idx+bufW-1)*3+2]) +
                    2.0*Luma(cleanRgb[(idx+bufW)*3], cleanRgb[(idx+bufW)*3+1], cleanRgb[(idx+bufW)*3+2]) +
                    Luma(cleanRgb[(idx+bufW+1)*3], cleanRgb[(idx+bufW+1)*3+1], cleanRgb[(idx+bufW+1)*3+2])
                ) / 16.0;
                double origL = Luma(cleanRgb[idx*3], cleanRgb[idx*3+1], cleanRgb[idx*3+2]);
                double dL = (origL - blurL) * sharpAmt;
                sharpRgb[idx*3]   = ClampByte(cleanRgb[idx*3] + dL);
                sharpRgb[idx*3+1] = ClampByte(cleanRgb[idx*3+1] + dL);
                sharpRgb[idx*3+2] = ClampByte(cleanRgb[idx*3+2] + dL);
            }

            int minY = walkH, maxY = -1;
            for (int y = 0; y < walkH; y++) for (int x = x0; x <= x1; x++) {
                if (walkSrc[(y * walkW + x) * 4 + 3] >= 128) {
                    if (y < minY) minY = y;
                    if (y > maxY) maxY = y;
                }
            }
            int charH = maxY - minY + 1;
            double sumTorsoX = 0, cntTorso = 0;
            for (int y = minY; y <= maxY; y++) for (int x = x0; x <= x1; x++) {
                if (walkSrc[(y * walkW + x) * 4 + 3] >= 128) {
                    double rel = (double)(y - minY) / charH;
                    if (rel >= 0.20 && rel <= 0.52) { sumTorsoX += (x - x0); cntTorso++; }
                }
            }
            double srcTorsoX = sumTorsoX / Math.Max(1.0, cntTorso);
            double srcFootY = (double)maxY;

            for (int dy = 0; dy < CellHeight; dy++) {
                double sy = srcFootY - (targetFootY - dy) / walkScale + pad;
                int sy0 = (int)Math.Floor(sy);
                if (sy0 < -2 || sy0 >= bufH + 2) continue;
                for (int dx = 0; dx < CellWidth; dx++) {
                    double sxp = srcTorsoX - (targetCenterX - dx) / walkScale + pad;
                    int sx0 = (int)Math.Floor(sxp);
                    if (sx0 < -2 || sx0 >= bufW + 2) continue;

                    double sumA = 0, sumW = 0;
                    double sumB = 0, sumG = 0, sumR = 0, sumColorW = 0;
                    for (int ky = -1; ky <= 2; ky++) {
                        int iy = sy0 + ky;
                        if (iy < 0 || iy >= bufH) continue;
                        double wy = Mitchell(sy - iy);
                        for (int kx = -1; kx <= 2; kx++) {
                            int ix = sx0 + kx;
                            if (ix < 0 || ix >= bufW) continue;
                            double w = wy * Mitchell(sxp - ix);
                            int nidx = iy * bufW + ix;
                            sumA += w * segAlpha[nidx];
                            sumW += w;
                            if (hasValidColor[nidx]) {
                                sumB += w * sharpRgb[nidx*3];
                                sumG += w * sharpRgb[nidx*3+1];
                                sumR += w * sharpRgb[nidx*3+2];
                                sumColorW += w;
                            }
                        }
                    }
                    if (sumW <= 0) continue;
                    int finalA = Math.Max(0, Math.Min(255, (int)Math.Round(sumA / sumW)));
                    if (finalA <= 8) continue;
                    int dp = ((CellHeight + dy) * OutWidth + (i * CellWidth + dx)) * 4;
                    if (sumColorW > 1e-5) {
                        dst[dp]   = ClampByte(sumB / sumColorW);
                        dst[dp+1] = ClampByte(sumG / sumColorW);
                        dst[dp+2] = ClampByte(sumR / sumColorW);
                    }
                    dst[dp+3] = (byte)finalA;
                }
            }
        }

        // Validation: zero transparent RGB, low bright-edge ratio, clean idle empty columns, cell fit & foot alignment.
        double[] beforeIdle = Measure(idleSrc);
        double[] beforeWalk = Measure(walkSrc);
        double[] after = Measure(dst);
        if (after[3] != 0 || after[2] >= 0.08 || after[5] >= 0.08)
            throw new InvalidOperationException("Edge/transparent RGB validation failed");
        for (int y = 0; y < CellHeight; y++) for (int x = 8 * CellWidth; x < OutWidth; x++)
            if (dst[(y * OutWidth + x) * 4 + 3] != 0)
                throw new InvalidOperationException("Idle columns 8..11 must stay transparent");
        for (int y = 0; y < CellHeight; y++) for (int x = 0; x < CellWidth; x++) {
            int p0 = (y * OutWidth + x) * 4;
            int p7 = (y * OutWidth + 7 * CellWidth + x) * 4;
            if (dst[p0] != dst[p7] || dst[p0+1] != dst[p7+1] || dst[p0+2] != dst[p7+2] || dst[p0+3] != dst[p7+3])
                throw new InvalidOperationException("Idle col 0 and col 7 must remain identical");
        }
        for (int c = 0; c < Columns; c++) {
            int minX = CellWidth, maxX = -1, minY = CellHeight, maxY = -1;
            for (int y = 0; y < CellHeight; y++) for (int x = 0; x < CellWidth; x++) {
                if (dst[((CellHeight + y) * OutWidth + c * CellWidth + x) * 4 + 3] > 0) {
                    if (x < minX) minX = x; if (x > maxX) maxX = x;
                    if (y < minY) minY = y; if (y > maxY) maxY = y;
                }
            }
            if (maxX < 0 || minX <= 0 || maxX >= CellWidth - 1)
                throw new InvalidOperationException("Walk frame border/empty violation at col " + c);
            if (Math.Abs(maxY - 423) > 1)
                throw new InvalidOperationException("Walk frame foot alignment drift at col " + c + " maxY=" + maxY);
        }

        using (Bitmap output = new Bitmap(OutWidth, OutHeight, PixelFormat.Format32bppArgb)) {
            Rectangle bounds = new Rectangle(0, 0, OutWidth, OutHeight);
            BitmapData write = output.LockBits(bounds, ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
            try {
                for (int y = 0; y < OutHeight; y++)
                    Marshal.Copy(dst, y * OutWidth * 4, IntPtr.Add(write.Scan0, y * write.Stride), OutWidth * 4);
            } finally { output.UnlockBits(write); }
            output.Save(destination, ImageFormat.Png);
        }

        return new double[] {
            beforeWalk[0], beforeWalk[1], beforeWalk[2], beforeWalk[3],
            after[0], after[1], after[2], after[3],
            bled, cleared,
            beforeWalk[4], beforeWalk[5], after[4], after[5],
            beforeIdle[2], beforeIdle[5]
        };
    }
}
'@
}
$idleSource = Join-Path $ProjectRoot '何一刚Sprite_Sheet/何一刚Sprite_Sheet/he_yigang_idle_walk_spritesheet.png'
$walkSource = Join-Path $ProjectRoot '何一刚Sprite_Sheet/何一刚Sprite_Sheet/he_yigang_walk_spritesheet.png'
$output = Join-Path $ProjectRoot 'assets/visual_polish/sprites/he_yigang_idle_walk_clean.png'
$idleHashBefore = (Get-FileHash -LiteralPath $idleSource -Algorithm SHA256).Hash
$idleTimeBefore = (Get-Item -LiteralPath $idleSource).LastWriteTimeUtc
$walkHashBefore = (Get-FileHash -LiteralPath $walkSource -Algorithm SHA256).Hash
$walkTimeBefore = (Get-Item -LiteralPath $walkSource).LastWriteTimeUtc
[IO.Directory]::CreateDirectory((Split-Path -Parent $output)) | Out-Null
$metrics = [HeyigangSheetCleaner]::Run($idleSource, $walkSource, $output)
if ((Get-FileHash -LiteralPath $idleSource -Algorithm SHA256).Hash -ne $idleHashBefore -or (Get-Item -LiteralPath $idleSource).LastWriteTimeUtc -ne $idleTimeBefore) {
    throw 'Idle source hash or modification time changed'
}
if ((Get-FileHash -LiteralPath $walkSource -Algorithm SHA256).Hash -ne $walkHashBefore -or (Get-Item -LiteralPath $walkSource).LastWriteTimeUtc -ne $walkTimeBefore) {
    throw 'Walk source hash or modification time changed'
}
$check = [Drawing.Bitmap]::new($output)
try { if ($check.Width -ne 2880 -or $check.Height -ne 900) { throw 'Output dimensions mismatch' } }
finally { $check.Dispose() }
$report = [ordered]@{
    idle_source_sha256 = $idleHashBefore.ToLowerInvariant()
    idle_source_mtime_utc = $idleTimeBefore.ToString('o')
    walk_source_sha256 = $walkHashBefore.ToLowerInvariant()
    walk_source_mtime_utc = $walkTimeBefore.ToString('o')
    sources_unchanged = $true
    output_sha256 = (Get-FileHash -LiteralPath $output -Algorithm SHA256).Hash.ToLowerInvariant()
    width = 2880; height = 900; cell_size = @(240, 450); columns = 12; rows = 2
    idle_frames = 7; walk_frames = 12
    metric = 'alpha 11..229; RGB arithmetic mean > 200'
    walk_source_before = @{ edge_pixels=$metrics[0]; bright_edge_pixels=$metrics[1]; bright_ratio=$metrics[2]; transparent_nonzero_rgb=$metrics[3] }
    after = @{ edge_pixels=$metrics[4]; bright_edge_pixels=$metrics[5]; bright_ratio=$metrics[6]; transparent_nonzero_rgb=$metrics[7] }
    bt601_luma = @{ metric='alpha 11..229; 0.299R + 0.587G + 0.114B > 200'; walk_before_bright_pixels=$metrics[10]; walk_before_ratio=$metrics[11]; after_bright_pixels=$metrics[12]; after_ratio=$metrics[13] }
    bled_pixels = $metrics[8]; cleared_faint_white_pixels = $metrics[9]
    idle_empty_columns_transparent = $true
    walk_foot_aligned = $true
}
$json = $report | ConvertTo-Json -Depth 5
if ($ReportPath) {
    $absoluteReport = [IO.Path]::GetFullPath($ReportPath)
    [IO.Directory]::CreateDirectory((Split-Path -Parent $absoluteReport)) | Out-Null
    [IO.File]::WriteAllText($absoluteReport, $json, [Text.UTF8Encoding]::new($false))
}
Write-Output $json
