// Faction symbols: paint pictures into spots of the game's icon sheet ui\supertextures\lib_icons_greenalpha.xbt
// (TBX header 44 B + DDS header 128 B, 1012x480 DXT1, one mip; white icons on black). Only the 4x4 blocks that touch
// a painted spot are re-encoded; every other byte stays as it was. Pixels of a touched block that lie OUTSIDE the
// spot keep their decoded value (neighbouring icons sit 2 px away, so edge blocks can hold some of their pixels).
using System;
using System.Collections.Generic;

public static class SheetTool
{
    public const int DataOffset = 44 + 128;

    public static int Width(byte[] x) { return BitConverter.ToInt32(x, 44 + 16); }
    public static int Height(byte[] x) { return BitConverter.ToInt32(x, 44 + 12); }

    static void C565(int c, out int r, out int g, out int b)
    {
        r = ((c >> 11) & 31) * 255 / 31; g = ((c >> 5) & 63) * 255 / 63; b = (c & 31) * 255 / 31;
    }

    // whole sheet -> grey values 0..255 (green channel; the icons are grey)
    public static byte[] DecodeGrey(byte[] x)
    {
        int w = Width(x), h = Height(x); var o = new byte[w * h]; int p = DataOffset;
        for (int by = 0; by < h / 4; by++)
            for (int bx = 0; bx < w / 4; bx++, p += 8)
            {
                var px = DecodeBlock(x, p);
                for (int i = 0; i < 16; i++) o[(by * 4 + i / 4) * w + bx * 4 + i % 4] = px[i];
            }
        return o;
    }

    public static byte[] DecodeBlock(byte[] x, int p)
    {
        int c0 = x[p] | x[p + 1] << 8, c1 = x[p + 2] | x[p + 3] << 8; uint bits = BitConverter.ToUInt32(x, p + 4);
        int r0, g0, b0, r1, g1, b1; C565(c0, out r0, out g0, out b0); C565(c1, out r1, out g1, out b1);
        var pal = new int[4]; pal[0] = g0; pal[1] = g1;
        if (c0 > c1) { pal[2] = (2 * g0 + g1) / 3; pal[3] = (g0 + 2 * g1) / 3; } else { pal[2] = (g0 + g1) / 2; pal[3] = 0; }
        var o = new byte[16];
        for (int i = 0; i < 16; i++) o[i] = (byte)pal[(bits >> (2 * i)) & 3];
        return o;
    }

    static int Grey565(int v) { return ((v >> 3) << 11) | ((v >> 2) << 5) | (v >> 3); }

    // 16 grey values -> one DXT1 block (4-colour mode, endpoints = darkest / lightest grey)
    public static byte[] EncodeBlock(byte[] px)
    {
        int lo = 255, hi = 0; foreach (var v in px) { if (v < lo) lo = v; if (v > hi) hi = v; }
        int c0 = Grey565(hi), c1 = Grey565(lo);
        var o = new byte[8];
        if (c0 == c1)
        {
            // one grey: c0 > c1 needed for 4-colour mode; a flat block can use index 0 with c1 = c0 (3-colour mode, same colour)
            o[0] = (byte)c0; o[1] = (byte)(c0 >> 8); o[2] = (byte)c1; o[3] = (byte)(c1 >> 8); return o;
        }
        int r, g0, g1, b; C565(c0, out r, out g0, out b); C565(c1, out r, out g1, out b);
        var pal = new int[] { g0, g1, (2 * g0 + g1) / 3, (g0 + 2 * g1) / 3 };
        uint bits = 0;
        for (int i = 0; i < 16; i++)
        {
            int best = 0, bd = int.MaxValue;
            for (int k = 0; k < 4; k++) { int d = Math.Abs(pal[k] - px[i]); if (d < bd) { bd = d; best = k; } }
            bits |= (uint)best << (2 * i);
        }
        o[0] = (byte)c0; o[1] = (byte)(c0 >> 8); o[2] = (byte)c1; o[3] = (byte)(c1 >> 8);
        BitConverter.GetBytes(bits).CopyTo(o, 4);
        return o;
    }

    // like EncodeBlock, but tries every pair of the block's own greys as the two end colours and keeps the pair with
    // the smallest weighted error (weight 1000 = a neighbour's pixel that must not move)
    public static byte[] EncodeBlockWeighted(byte[] px, int[] weight) { return EncodeBlockWeighted(px, weight, -1, -1); }

    // every grey level (64) plus the block's original end colours as candidates
    public static byte[] EncodeBlockWeighted(byte[] px, int[] weight, int origC0, int origC1)
    {
        var vals = new List<int>();
        for (int g6 = 0; g6 < 64; g6++) vals.Add(((g6 >> 1) << 11) | (g6 << 5) | (g6 >> 1));
        if (origC0 >= 0 && !vals.Contains(origC0)) vals.Add(origC0);
        if (origC1 >= 0 && !vals.Contains(origC1)) vals.Add(origC1);
        long bestErr = long.MaxValue; byte[] best = null;
        foreach (int a in vals) foreach (int b in vals)
        {
            if (a < b) continue;
            var o = new byte[8]; o[0] = (byte)a; o[1] = (byte)(a >> 8); o[2] = (byte)b; o[3] = (byte)(b >> 8);
            int r, ga, gb, bb; C565(a, out r, out ga, out bb); C565(b, out r, out gb, out bb);
            int[] pal = a == b ? new[] { ga, ga, ga, ga } : new[] { ga, gb, (2 * ga + gb) / 3, (ga + 2 * gb) / 3 };
            uint bits = 0; long err = 0;
            for (int i = 0; i < 16; i++)
            {
                int bi = 0, bd = int.MaxValue;
                for (int k = 0; k < (a == b ? 1 : 4); k++) { int d = Math.Abs(pal[k] - px[i]); if (d < bd) { bd = d; bi = k; } }
                bits |= (uint)bi << (2 * i); err += (long)weight[i] * bd * bd;
            }
            BitConverter.GetBytes(bits).CopyTo(o, 4);
            if (err < bestErr) { bestErr = err; best = o; }
        }
        return best;
    }

    public class Write { public int At; public byte[] Bytes; }

    // the block writes that put 'pic' (grey, pw x ph, row by row) at (sx, sy) of the sheet
    public static List<Write> Paint(byte[] x, int sx, int sy, int pw, int ph, byte[] pic)
    {
        int w = Width(x); var list = new List<Write>();
        for (int by = sy / 4; by <= (sy + ph - 1) / 4; by++)
            for (int bx = sx / 4; bx <= (sx + pw - 1) / 4; bx++)
            {
                int p = DataOffset + (by * (w / 4) + bx) * 8;
                var px = DecodeBlock(x, p); var wt = new int[16]; bool edge = false;
                for (int i = 0; i < 16; i++)
                {
                    int X = bx * 4 + i % 4, Y = by * 4 + i / 4;
                    if (X >= sx && X < sx + pw && Y >= sy && Y < sy + ph) { px[i] = pic[(Y - sy) * pw + (X - sx)]; wt[i] = 1; }
                    else { wt[i] = 1000; edge = true; }
                }
                int oc0 = x[p] | x[p + 1] << 8, oc1 = x[p + 2] | x[p + 3] << 8;
                list.Add(new Write { At = p, Bytes = edge ? EncodeBlockWeighted(px, wt, oc0, oc1) : EncodeBlockWeighted(px, wt) });
            }
        return list;
    }

    public static byte[] Apply(byte[] x, List<Write> writes)
    {
        var o = (byte[])x.Clone();
        foreach (var wr in writes) Array.Copy(wr.Bytes, 0, o, wr.At, wr.Bytes.Length);
        return o;
    }
}
