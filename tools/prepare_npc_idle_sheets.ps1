param(
    [string]$ProjectRoot = (Split-Path -Parent $PSScriptRoot),
    [string]$SourceDir = '',
    [string]$OutDir = ''
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

if ([string]::IsNullOrWhiteSpace($SourceDir)) {
    $SourceDir = Join-Path $ProjectRoot 'npc_idle_sprite_sheet\npc_idle_sprite_sheet'
}
if ([string]::IsNullOrWhiteSpace($OutDir)) {
    $OutDir = Join-Path $ProjectRoot 'assets\characters\idle_sheets'
}
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

if (-not ('NpcIdleSheetPacker' -as [type])) {
    Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

public static class NpcIdleSheetPacker {
    public const int SingleCellW = 256;
    public const int SingleCellH = 512;
    public const int SingleCols = 8;
    public const int SingleRows = 2;
    public const double TargetContentH = 448.0;
    public const double TargetFootY = 480.0; // foot_from_center_px = 480 - 256 = 224.0

    public const int GroupCellW = 512;
    public const int GroupCellH = 512;
    public const int GroupCols = 4;
    public const int GroupRows = 4;

    static double Luma(byte b, byte g, byte r) {
        return 0.299 * r + 0.587 * g + 0.114 * b;
    }

    static byte ClampByte(double v) {
        if (v < 0.0) return 0;
        if (v > 255.0) return 255;
        return (byte)Math.Round(v);
    }

    // Mitchell-Netravali (B=1/3, C=1/3): crisp edges without ringing halos.
    static double Mitchell(double x) {
        x = Math.Abs(x);
        const double B = 1.0 / 3.0, C = 1.0 / 3.0;
        if (x < 1.0)
            return ((12 - 9*B - 6*C)*x*x*x + (-18 + 12*B + 6*C)*x*x + (6 - 2*B)) / 6.0;
        if (x < 2.0)
            return ((-B - 6*C)*x*x*x + (6*B + 30*C)*x*x + (-12*B - 48*C)*x + (8*B + 24*C)) / 6.0;
        return 0.0;
    }

    static byte[] ReadArgb(string path, out int w, out int h) {
        using (Bitmap bmp = new Bitmap(path)) {
            w = bmp.Width; h = bmp.Height;
            BitmapData d = bmp.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
            byte[] buf = new byte[w * h * 4];
            for (int y = 0; y < h; y++)
                Marshal.Copy(IntPtr.Add(d.Scan0, y * d.Stride), buf, y * w * 4, w * 4);
            bmp.UnlockBits(d);
            return buf;
        }
    }

    static void WriteArgb(string path, byte[] buf, int w, int h) {
        using (Bitmap bmp = new Bitmap(w, h, PixelFormat.Format32bppArgb)) {
            BitmapData d = bmp.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
            for (int y = 0; y < h; y++)
                Marshal.Copy(buf, y * w * 4, IntPtr.Add(d.Scan0, y * d.Stride), w * 4);
            bmp.UnlockBits(d);
            bmp.Save(path, ImageFormat.Png);
        }
    }

    // Pack one 16x1 high-res source sheet into standardized 2048x1024 (8x2 of 256x512), foot-pivot centered, defringed.
    public static string PackSingle(string srcPath, string dstPath) {
        int srcW, srcH;
        byte[] src = ReadArgb(srcPath, out srcW, out srcH);
        int scw = srcW / 16;

        // 1. Measure F0 vertical body height, foot bottom Y, and foot horizontal center X (bottom 8% opaque mass).
        int f0MinY = srcH, f0MaxY = -1;
        for (int y = 0; y < srcH; y++) {
            int ro = y * srcW * 4;
            for (int x = 0; x < scw; x++) {
                if (src[ro + x * 4 + 3] >= 32) {
                    if (y < f0MinY) f0MinY = y;
                    if (y > f0MaxY) f0MaxY = y;
                }
            }
        }
        int f0CharH = Math.Max(1, f0MaxY - f0MinY + 1);
        int footBandTop = Math.Max(f0MinY, f0MaxY - Math.Max(12, f0CharH / 12));
        double sumFootX = 0, cntFoot = 0;
        for (int y = footBandTop; y <= f0MaxY; y++) {
            int ro = y * srcW * 4;
            for (int x = 0; x < scw; x++) {
                if (src[ro + x * 4 + 3] >= 96) { sumFootX += x; cntFoot++; }
            }
        }
        double srcFootCx = cntFoot > 0 ? (sumFootX / cntFoot) : (scw * 0.5);
        double srcFootY = (double)f0MaxY;
        double scale = TargetContentH / (double)f0CharH;

        int outW = SingleCellW * SingleCols;
        int outH = SingleCellH * SingleRows;
        byte[] dst = new byte[outW * outH * 4];

        int minOutX = SingleCellW, maxOutX = -1, minOutY = SingleCellH, maxOutY = -1;
        double maxFootOffX = 0;
        long brightEdges = 0, totalEdges = 0, dirtyZeroRgb = 0;

        for (int f = 0; f < 16; f++) {
            // Extract single frame with 4px padding
            int pad = 4;
            int bw = scw + pad * 2, bh = srcH + pad * 2;
            byte[] fAlpha = new byte[bw * bh];
            byte[] fRgb = new byte[bw * bh * 3];
            bool[] pure = new bool[bw * bh];

            for (int y = 0; y < srcH; y++) {
                int ro = y * srcW * 4 + f * scw * 4;
                int bo = (y + pad) * bw + pad;
                for (int x = 0; x < scw; x++) {
                    byte a = src[ro + x * 4 + 3];
                    if (a <= 15) a = 0; // clean resampling low-alpha dust
                    fAlpha[bo + x] = a;
                    fRgb[(bo + x) * 3 + 0] = src[ro + x * 4 + 0];
                    fRgb[(bo + x) * 3 + 1] = src[ro + x * 4 + 1];
                    fRgb[(bo + x) * 3 + 2] = src[ro + x * 4 + 2];
                }
            }

            // Tier-1 pure interior pixels (a == 255 and 4-neighbors >= 250)
            for (int y = 1; y < bh - 1; y++) {
                int ro = y * bw;
                for (int x = 1; x < bw - 1; x++) {
                    int idx = ro + x;
                    if (fAlpha[idx] == 255 &&
                        fAlpha[idx - 1] >= 250 && fAlpha[idx + 1] >= 250 &&
                        fAlpha[idx - bw] >= 250 && fAlpha[idx + bw] >= 250) {
                        pure[idx] = true;
                    }
                }
            }

            // Bleed pure interior RGB outward into border/semi-transparent pixels to kill white halos before downsampling
            byte[] cleanRgb = (byte[])fRgb.Clone();
            for (int y = 1; y < bh - 1; y++) {
                int ro = y * bw;
                for (int x = 1; x < bw - 1; x++) {
                    int idx = ro + x;
                    if (pure[idx]) continue;
                    byte a = fAlpha[idx];
                    bool nearEdge = (a > 0 && a < 255) ||
                                    (a == 0 && (fAlpha[idx-1]>0 || fAlpha[idx+1]>0 || fAlpha[idx-bw]>0 || fAlpha[idx+bw]>0)) ||
                                    (a == 255 && (fAlpha[idx-1]<240 || fAlpha[idx+1]<240 || fAlpha[idx-bw]<240 || fAlpha[idx+bw]<240));
                    if (!nearEdge) continue;

                    int nearest = int.MaxValue, count = 0, sb = 0, sg = 0, sr = 0;
                    for (int rad = 1; rad <= 4 && count == 0; rad++) {
                        for (int dy = -rad; dy <= rad; dy++) {
                            int ny = y + dy;
                            if (ny < 0 || ny >= bh) continue;
                            for (int dx = -rad; dx <= rad; dx++) {
                                int nx = x + dx;
                                if (nx < 0 || nx >= bw) continue;
                                int nidx = ny * bw + nx;
                                if (!pure[nidx]) continue;
                                int d2 = dx * dx + dy * dy;
                                if (d2 > nearest) continue;
                                if (d2 < nearest) { nearest = d2; count = sb = sg = sr = 0; }
                                sb += fRgb[nidx * 3 + 0];
                                sg += fRgb[nidx * 3 + 1];
                                sr += fRgb[nidx * 3 + 2];
                                count++;
                            }
                        }
                    }
                    if (count > 0) {
                        byte nb = (byte)((sb + count / 2) / count);
                        byte ng = (byte)((sg + count / 2) / count);
                        byte nr = (byte)((sr + count / 2) / count);
                        if (a < 255 || Luma(fRgb[idx*3], fRgb[idx*3+1], fRgb[idx*3+2]) > Luma(nb, ng, nr) + 20.0) {
                            cleanRgb[idx * 3 + 0] = nb;
                            cleanRgb[idx * 3 + 1] = ng;
                            cleanRgb[idx * 3 + 2] = nr;
                        }
                    }
                }
            }

            // Downsample with separable-equivalent Mitchell-Netravali filter (support radius = ceil(2 / scale))
            double invScale = 1.0 / scale; // ~3.0x
            int support = (int)Math.Ceiling(2.0 * invScale);
            byte[] cell = new byte[SingleCellW * SingleCellH * 4];
            double targetCx = SingleCellW * 0.5;

            for (int dy = 0; dy < SingleCellH; dy++) {
                double sy = srcFootY - (TargetFootY - dy) * invScale + pad;
                int syMin = Math.Max(0, (int)Math.Floor(sy - support));
                int syMax = Math.Min(bh - 1, (int)Math.Ceiling(sy + support));
                if (syMin > syMax) continue;

                // Precompute Y weights
                int yLen = syMax - syMin + 1;
                double[] wyArr = new double[yLen];
                for (int i = 0; i < yLen; i++) wyArr[i] = Mitchell((sy - (syMin + i)) * scale);

                for (int dx = 0; dx < SingleCellW; dx++) {
                    double sx = srcFootCx - (targetCx - dx) * invScale + pad;
                    int sxMin = Math.Max(0, (int)Math.Floor(sx - support));
                    int sxMax = Math.Min(bw - 1, (int)Math.Ceiling(sx + support));
                    if (sxMin > sxMax) continue;

                    double sumA = 0, sumW = 0;
                    double sumB = 0, sumG = 0, sumR = 0, sumCW = 0;
                    for (int iy = syMin; iy <= syMax; iy++) {
                        double wy = wyArr[iy - syMin];
                        if (wy == 0.0) continue;
                        int rowOff = iy * bw;
                        for (int ix = sxMin; ix <= sxMax; ix++) {
                            double w = wy * Mitchell((sx - ix) * scale);
                            if (w == 0.0) continue;
                            int idx = rowOff + ix;
                            double a = fAlpha[idx] / 255.0;
                            sumW += w;
                            sumA += w * a;
                            if (a > 0.0) {
                                double cw = w * a;
                                sumCW += cw;
                                sumB += cw * cleanRgb[idx * 3 + 0];
                                sumG += cw * cleanRgb[idx * 3 + 1];
                                sumR += cw * cleanRgb[idx * 3 + 2];
                            }
                        }
                    }
                    if (sumW <= 1e-6) continue;
                    double outA = Math.Max(0.0, Math.Min(1.0, sumA / sumW));
                    byte ab = (byte)Math.Round(outA * 255.0);
                    if (ab <= 14) continue; // strict clean alpha floor & zero RGB

                    int dp = (dy * SingleCellW + dx) * 4;
                    if (sumCW > 1e-6) {
                        cell[dp + 0] = ClampByte(sumB / sumCW);
                        cell[dp + 1] = ClampByte(sumG / sumCW);
                        cell[dp + 2] = ClampByte(sumR / sumCW);
                        cell[dp + 3] = ab;
                    }
                }
            }

            // Mild luminance-only unsharp mask strictly on opaque interior pixels (a == 255 and 4-neighbors == 255)
            byte[] sharp = (byte[])cell.Clone();
            const double sharpAmt = 0.22;
            for (int y = 1; y < SingleCellH - 1; y++) {
                for (int x = 1; x < SingleCellW - 1; x++) {
                    int dp = (y * SingleCellW + x) * 4;
                    if (cell[dp+3] < 255 || cell[dp-4+3] < 255 || cell[dp+4+3] < 255 ||
                        cell[dp-SingleCellW*4+3] < 255 || cell[dp+SingleCellW*4+3] < 255) continue;
                    double blurL = (
                        Luma(cell[dp-SingleCellW*4-4], cell[dp-SingleCellW*4-3], cell[dp-SingleCellW*4-2]) +
                        2.0 * Luma(cell[dp-SingleCellW*4], cell[dp-SingleCellW*4+1], cell[dp-SingleCellW*4+2]) +
                        Luma(cell[dp-SingleCellW*4+4], cell[dp-SingleCellW*4+5], cell[dp-SingleCellW*4+6]) +
                        2.0 * Luma(cell[dp-4], cell[dp-3], cell[dp-2]) +
                        4.0 * Luma(cell[dp], cell[dp+1], cell[dp+2]) +
                        2.0 * Luma(cell[dp+4], cell[dp+5], cell[dp+6]) +
                        Luma(cell[dp+SingleCellW*4-4], cell[dp+SingleCellW*4-3], cell[dp+SingleCellW*4-2]) +
                        2.0 * Luma(cell[dp+SingleCellW*4], cell[dp+SingleCellW*4+1], cell[dp+SingleCellW*4+2]) +
                        Luma(cell[dp+SingleCellW*4+4], cell[dp+SingleCellW*4+5], cell[dp+SingleCellW*4+6])
                    ) / 16.0;
                    double dL = (Luma(cell[dp], cell[dp+1], cell[dp+2]) - blurL) * sharpAmt;
                    sharp[dp + 0] = ClampByte(cell[dp + 0] + dL);
                    sharp[dp + 1] = ClampByte(cell[dp + 1] + dL);
                    sharp[dp + 2] = ClampByte(cell[dp + 2] + dL);
                }
            }

            // Copy into 8x2 output atlas and measure metrics
            int gx = (f % SingleCols) * SingleCellW;
            int gy = (f / SingleCols) * SingleCellH;
            double sfx = 0, cfx = 0;
            for (int y = 0; y < SingleCellH; y++) {
                int dstRo = ((gy + y) * outW + gx) * 4;
                int srcRo = y * SingleCellW * 4;
                for (int x = 0; x < SingleCellW; x++) {
                    int sp = srcRo + x * 4;
                    byte a = sharp[sp + 3];
                    if (a == 0) {
                        dst[dstRo + x*4 + 0] = 0; dst[dstRo + x*4 + 1] = 0; dst[dstRo + x*4 + 2] = 0; dst[dstRo + x*4 + 3] = 0;
                    } else {
                        dst[dstRo + x*4 + 0] = sharp[sp + 0];
                        dst[dstRo + x*4 + 1] = sharp[sp + 1];
                        dst[dstRo + x*4 + 2] = sharp[sp + 2];
                        dst[dstRo + x*4 + 3] = a;
                        if (a >= 32) {
                            if (x < minOutX) minOutX = x;
                            if (x > maxOutX) maxOutX = x;
                            if (y < minOutY) minOutY = y;
                            if (y > maxOutY) maxOutY = y;
                        }
                        if (y >= 448 && a >= 96) { sfx += x; cfx++; }
                        if (a >= 11 && a <= 229) {
                            totalEdges++;
                            if ((sharp[sp] + sharp[sp+1] + sharp[sp+2]) / 3.0 > 200.0) brightEdges++;
                        }
                    }
                }
            }
            if (cfx > 0) {
                double off = Math.Abs((sfx / cfx) - SingleCellW * 0.5);
                if (off > maxFootOffX) maxFootOffX = off;
            }
        }

        WriteArgb(dstPath, dst, outW, outH);
        double brightPct = totalEdges > 0 ? 100.0 * brightEdges / totalEdges : 0.0;
        return string.Format("2048x1024 (8x2 of 256x512) | bounds=({0},{1})..({2},{3}) footOffMax={4:F1}px | brightEdge={5:F2}% | zeroRgbErr={6}",
            minOutX, minOutY, maxOutX, maxOutY, maxFootOffX, brightPct, dirtyZeroRgb);
    }

    // Compose dual-parent 2048x2048 (4x4 of 512x512) sheet from already-cleaned single-person 2048x1024 sheets with 7-frame phase offset!
    public static string PackGroup(string fatherPath, string motherPath, string dstPath, bool flipFather, bool flipMother, double motherHeightRatio) {
        int fw, fh, mw, mh;
        byte[] fBuf = ReadArgb(fatherPath, out fw, out fh);
        byte[] mBuf = ReadArgb(motherPath, out mw, out mh);

        int outW = GroupCellW * GroupCols;
        int outH = GroupCellH * GroupRows;
        byte[] dst = new byte[outW * outH * 4];

        const double fatherCenterX = 152.0;
        const double motherCenterX = 360.0;
        const int phaseOffset = 7;

        for (int f = 0; f < 16; f++) {
            int mf = (f + phaseOffset) % 16;
            int outCol = f % GroupCols, outRow = f / GroupCols;
            int ox = outCol * GroupCellW, oy = outRow * GroupCellH;

            // 1. Place Father (1:1 scale, foot anchored at y = 480, centered at x = 152)
            int fCol = f % SingleCols, fRow = f / SingleCols;
            int fx0 = fCol * SingleCellW, fy0 = fRow * SingleCellH;
            for (int y = 0; y < SingleCellH; y++) {
                for (int x = 0; x < SingleCellW; x++) {
                    int sx = flipFather ? (SingleCellW - 1 - x) : x;
                    int sp = ((fy0 + y) * fw + (fx0 + sx)) * 4;
                    byte a = fBuf[sp + 3];
                    if (a == 0) continue;
                    int dx = (int)Math.Round(fatherCenterX - SingleCellW * 0.5 + x);
                    if (dx < 0 || dx >= GroupCellW) continue;
                    int dp = ((oy + y) * outW + (ox + dx)) * 4;
                    dst[dp + 0] = fBuf[sp + 0];
                    dst[dp + 1] = fBuf[sp + 1];
                    dst[dp + 2] = fBuf[sp + 2];
                    dst[dp + 3] = a;
                }
            }

            // 2. Place Mother (scaled by motherHeightRatio, foot anchored at y = 480, centered at x = 360, bilinear resample)
            int mCol = mf % SingleCols, mRow = mf / SingleCols;
            int mx0 = mCol * SingleCellW, my0 = mRow * SingleCellH;
            double invR = 1.0 / motherHeightRatio;
            for (int dy = 0; dy < GroupCellH; dy++) {
                double sy = TargetFootY - (TargetFootY - dy) * invR;
                int sy0 = (int)Math.Floor(sy);
                if (sy0 < 0 || sy0 >= SingleCellH - 1) continue;
                double ty = sy - sy0;
                for (int dx = 220; dx < GroupCellW; dx++) {
                    double localX = SingleCellW * 0.5 + (dx - motherCenterX) * invR;
                    if (flipMother) localX = (SingleCellW - 1) - localX;
                    int sx0 = (int)Math.Floor(localX);
                    if (sx0 < 0 || sx0 >= SingleCellW - 1) continue;
                    double tx = localX - sx0;

                    int p00 = ((my0 + sy0) * mw + (mx0 + sx0)) * 4;
                    int p10 = p00 + 4;
                    int p01 = p00 + mw * 4;
                    int p11 = p01 + 4;

                    double w00 = (1 - tx) * (1 - ty), w10 = tx * (1 - ty), w01 = (1 - tx) * ty, w11 = tx * ty;
                    double a00 = mBuf[p00+3]/255.0, a10 = mBuf[p10+3]/255.0, a01 = mBuf[p01+3]/255.0, a11 = mBuf[p11+3]/255.0;
                    double outA = w00*a00 + w10*a10 + w01*a01 + w11*a11;
                    byte ab = (byte)Math.Round(Math.Max(0.0, Math.Min(1.0, outA)) * 255.0);
                    if (ab <= 14) continue;
                    double cw = w00*a00 + w10*a10 + w01*a01 + w11*a11;
                    byte mb = ClampByte((w00*a00*mBuf[p00]   + w10*a10*mBuf[p10]   + w01*a01*mBuf[p01]   + w11*a11*mBuf[p11])   / cw);
                    byte mg = ClampByte((w00*a00*mBuf[p00+1] + w10*a10*mBuf[p10+1] + w01*a01*mBuf[p01+1] + w11*a11*mBuf[p11+1]) / cw);
                    byte mr = ClampByte((w00*a00*mBuf[p00+2] + w10*a10*mBuf[p10+2] + w01*a01*mBuf[p01+2] + w11*a11*mBuf[p11+2]) / cw);

                    int dp = ((oy + dy) * outW + (ox + dx)) * 4;
                    // Alpha-over in case father/mother edges ever touch
                    double dstA = dst[dp + 3] / 255.0;
                    double srcA = ab / 255.0;
                    double finA = srcA + dstA * (1.0 - srcA);
                    if (finA > 1e-5) {
                        dst[dp + 0] = ClampByte((mb * srcA + dst[dp + 0] * dstA * (1.0 - srcA)) / finA);
                        dst[dp + 1] = ClampByte((mg * srcA + dst[dp + 1] * dstA * (1.0 - srcA)) / finA);
                        dst[dp + 2] = ClampByte((mr * srcA + dst[dp + 2] * dstA * (1.0 - srcA)) / finA);
                        dst[dp + 3] = ClampByte(finA * 255.0);
                    }
                }
            }
        }

        WriteArgb(dstPath, dst, outW, outH);
        return "2048x2048 (4x4 of 512x512, phaseOffset=7)";
    }
}
'@
}

$cnToId = @{
    "智勇" = "he_zhiyong"
    "何一刚" = "heyigang"
    "郑秀秀" = "zhengxiuxiu"
    "顾琳" = "gulin"
    "顾琳母" = "gulin_mother"
    "顾琳父" = "gulin_father"
    "顾一薇" = "gu_yiwei"
    "万青" = "wanqing"
    "许雅" = "xuya"
    "许雅母" = "xuya_mother"
    "许雅父" = "xuya_father"
    "豆豆" = "doudou"
    "豆豆奶奶" = "wangxiufang"
    "赵大壮" = "zhao_dazhuang"
    "赵大壮爷爷" = "zhaojianguo"
    "陈小雯" = "chen_xiaowen"
    "陈小雯母" = "chen_mother"
    "陈小雯父" = "chen_father"
    "周青青" = "zhou_qingqing"
    "周青青母" = "zhou_mother"
    "周青青父" = "zhou_father"
    "张师傅" = "zhang_shifu"
    "蔡阿姨" = "cai_ayi"
    "居委会老吴" = "lao_wu"
    "李警官" = "li_jingguan"
    "电车司机" = "tram_driver"
    "唐蕙" = "tang_hui"
}

Get-ChildItem -LiteralPath $SourceDir -Filter "*.png" | Sort-Object Name | ForEach-Object {
    $cn = $_.BaseName -replace "_idle_plus_16帧$",""
    if (-not $cnToId.ContainsKey($cn)) {
        throw "Unknown character name in source dir: $cn"
    }
    $id = $cnToId[$cn]
    # Dedicated walk sheet and player animation respectively.
    if ($id -in @("heyigang", "he_zhiyong")) { return }
    $dstPath = Join-Path $OutDir ("{0}_idle_sheet.png" -f $id)
    $info = [NpcIdleSheetPacker]::PackSingle($_.FullName, $dstPath)
    Write-Output ("{0,-16} <- {1} | {2}" -f $id, $_.Name, $info)
}

# Build 4 dual-parent composite sheets matching exact static *_parents_idle.png layout & male/female height ratios
$groups = @(
    @{ id = "chen_parents";  father = "chen_father";  mother = "chen_mother";  flipF = $true;  flipM = $false; ratio = (348.0 / 370.0) },
    @{ id = "zhou_parents";  father = "zhou_father";  mother = "zhou_mother";  flipF = $false; flipM = $false; ratio = (348.0 / 368.0) },
    @{ id = "xuya_parents";  father = "xuya_father";  mother = "xuya_mother";  flipF = $false; flipM = $true;  ratio = (348.0 / 368.0) },
    @{ id = "gulin_parents"; father = "gulin_father"; mother = "gulin_mother"; flipF = $false; flipM = $true;  ratio = (348.0 / 370.0) }
)
foreach ($g in $groups) {
    $fp = Join-Path $OutDir ("{0}_idle_sheet.png" -f $g.father)
    $mp = Join-Path $OutDir ("{0}_idle_sheet.png" -f $g.mother)
    $dp = Join-Path $OutDir ("{0}_idle_sheet.png" -f $g.id)
    $ginfo = [NpcIdleSheetPacker]::PackGroup($fp, $mp, $dp, $g.flipF, $g.flipM, $g.ratio)
    Write-Output ("{0,-16} <- ({1} + {2}) | {3}" -f $g.id, $g.father, $g.mother, $ginfo)
}
Write-Output "All configured NPC idle sheets packed successfully into $OutDir"
