// BC7 block decoder (WD2 calls the format "ZOLA"). Standard BC7: 8 modes, 1-3 subsets, partition + anchor tables.
using System;

public static class Bc7
{
    static readonly int[,] ModeInfo = {
        // subsets, partition bits, rotation bits, index-select bits, colour bits, alpha bits, endpoint p-bits, shared p-bits, index bits, index2 bits
        { 3, 4, 0, 0, 4, 0, 1, 0, 3, 0 },
        { 2, 6, 0, 0, 6, 0, 0, 1, 3, 0 },
        { 3, 6, 0, 0, 5, 0, 0, 0, 2, 0 },
        { 2, 6, 0, 0, 7, 0, 1, 0, 2, 0 },
        { 1, 0, 2, 1, 5, 6, 0, 0, 2, 3 },
        { 1, 0, 2, 0, 7, 8, 0, 0, 2, 2 },
        { 1, 0, 0, 0, 7, 7, 1, 0, 4, 0 },
        { 2, 6, 0, 0, 5, 5, 1, 0, 2, 0 },
    };

    // 2 subsets: bit i = subset of pixel i
    static readonly ushort[] P2 = {
        0xCCCC, 0x8888, 0xEEEE, 0xECC8, 0xC880, 0xFEEC, 0xFEC8, 0xEC80, 0xC800, 0xFFEC, 0xFE80, 0xE800, 0xFFE8, 0xFF00, 0xFFF0, 0xF000,
        0xF710, 0x008E, 0x7100, 0x08CE, 0x008C, 0x7310, 0x3100, 0x8CCE, 0x088C, 0x3110, 0x6666, 0x366C, 0x17E8, 0x0FF0, 0x718E, 0x399C,
        0xAAAA, 0xF0F0, 0x5A5A, 0x33CC, 0x3C3C, 0x55AA, 0x9696, 0xA55A, 0x73CE, 0x13C8, 0x324C, 0x3BDC, 0x6996, 0xC33C, 0x9966, 0x0660,
        0x0272, 0x04E4, 0x4E40, 0x2720, 0xC936, 0x936C, 0x39C6, 0x639C, 0x9336, 0x9CC6, 0x817E, 0xE718, 0xCCF0, 0x0FCC, 0x7744, 0xEE22,
    };

    // 3 subsets: 2 bits per pixel
    static readonly uint[] P3 = {
        0xAA685050, 0x6A5A5040, 0x5A5A4200, 0x5450A0A8, 0xA5A50000, 0xA0A05050, 0x5555A0A0, 0x5A5A5050,
        0xAA550000, 0xAA555500, 0xAAAA5500, 0x90909090, 0x94949494, 0xA4A4A4A4, 0xA9A59450, 0x2A0A4250,
        0xA5945040, 0x0A425054, 0xA5A5A500, 0x55A0A0A0, 0xA8A85454, 0x6A6A4040, 0xA4A45000, 0x1A1A0500,
        0x0050A4A4, 0xAAA59090, 0x14696914, 0x69691400, 0xA08585A0, 0xAA821414, 0x50A4A450, 0x6A5A0200,
        0xA9A58000, 0x5090A0A8, 0xA8A09050, 0x24242424, 0x00AA5500, 0x24924924, 0x24499224, 0x50A50A50,
        0x500AA550, 0xAAAA4444, 0x66660000, 0xA5A0A5A0, 0x50A050A0, 0x69286928, 0x44AAAA44, 0x66666600,
        0xAA444444, 0x54A854A8, 0x95809580, 0x96969600, 0xA85454A8, 0x80959580, 0xAA141414, 0x96960000,
        0xAAAA1414, 0xA05050A0, 0xA0A5A5A0, 0x96000000, 0x40804080, 0xA9A8A9A8, 0xAAAAAA44, 0x2A4A5254,
    };

    static readonly byte[] A2 = {
        15,15,15,15,15,15,15,15, 15,15,15,15,15,15,15,15, 15, 2, 8, 2, 2, 8, 8,15, 2, 8, 2, 2, 8, 8, 2, 2,
        15,15, 6, 8, 2, 8,15,15, 2, 8, 2, 2, 2,15,15, 6, 6, 2, 6, 8,15,15, 2, 2, 15,15,15,15,15, 2, 2,15,
    };
    static readonly byte[] A3a = {
         3, 3,15,15, 8, 3,15,15, 8, 8, 6, 6, 6, 5, 3, 3, 3, 3, 8,15, 3, 3, 6,10, 5, 8, 8, 6, 8, 5,15,15,
         8,15, 3, 5, 6,10, 8,15,15, 3,15, 5,15,15,15,15, 3,15, 5, 5, 5, 8, 5,10, 5,10, 8,13,15,12, 3, 3,
    };
    static readonly byte[] A3b = {
        15, 8, 8, 3,15,15, 3, 8,15,15,15,15,15,15,15, 8,15, 8,15, 3,15, 8,15, 8, 3,15, 6,10,15,15,10, 8,
        15, 3,15,10,10, 8, 9,10, 6,15, 8,15, 3, 6, 6, 8,15, 3,15,15,15,15,15,15,15,15,15,15, 3,15,15, 8,
    };

    static readonly int[] W2 = { 0, 21, 43, 64 };
    static readonly int[] W3 = { 0, 9, 18, 27, 37, 46, 55, 64 };
    static readonly int[] W4 = { 0, 4, 9, 13, 17, 21, 26, 30, 34, 38, 43, 47, 51, 55, 60, 64 };

    class Bits
    {
        readonly byte[] b; readonly int start; int pos;
        public Bits(byte[] data, int at) { b = data; start = at; pos = 0; }
        public int Read(int n)
        {
            int v = 0;
            for (int i = 0; i < n; i++) { int bit = (b[start + ((pos) >> 3)] >> (pos & 7)) & 1; v |= bit << i; pos++; }
            return v;
        }
    }

    public static int Subset(int ns, int part, int pixel)
    {
        if (ns == 1) return 0;
        if (ns == 2) return (P2[part] >> pixel) & 1;
        return (int)((P3[part] >> (2 * pixel)) & 3);
    }

    static bool IsAnchor(int ns, int part, int pixel)
    {
        if (pixel == 0) return true;
        if (ns == 2) return pixel == A2[part];
        if (ns == 3) return pixel == A3a[part] || pixel == A3b[part];
        return false;
    }

    static int Expand(int v, int bits) { v <<= (8 - bits); return v | (v >> bits); }
    static int Interp(int e0, int e1, int w) { return ((64 - w) * e0 + w * e1 + 32) >> 6; }

    // decodes one 16-byte block into 16 ARGB pixels; returns the mode (or -1)
    public static int Block(byte[] d, int at, int[] o)
    {
        var bs = new Bits(d, at);
        int mode = 0;
        while (mode < 8 && bs.Read(1) == 0) mode++;
        if (mode == 8) { for (int i = 0; i < 16; i++) o[i] = 0; return -1; }
        int ns = ModeInfo[mode, 0], pb = ModeInfo[mode, 1], rb = ModeInfo[mode, 2], isb = ModeInfo[mode, 3];
        int cb = ModeInfo[mode, 4], ab = ModeInfo[mode, 5], epb = ModeInfo[mode, 6], spb = ModeInfo[mode, 7], ib = ModeInfo[mode, 8], ib2 = ModeInfo[mode, 9];
        int part = bs.Read(pb), rot = bs.Read(rb), sel = bs.Read(isb);
        var ep = new int[ns * 2, 4];
        for (int c = 0; c < 3; c++) for (int e = 0; e < ns * 2; e++) ep[e, c] = bs.Read(cb);
        for (int e = 0; e < ns * 2; e++) ep[e, 3] = ab > 0 ? bs.Read(ab) : 255;
        int cbits = cb, abits = ab;
        if (epb > 0)
        {
            for (int e = 0; e < ns * 2; e++) { int p = bs.Read(1); for (int c = 0; c < 3; c++) ep[e, c] = (ep[e, c] << 1) | p; if (ab > 0) ep[e, 3] = (ep[e, 3] << 1) | p; }
            cbits++; if (ab > 0) abits++;
        }
        else if (spb > 0)
        {
            for (int s = 0; s < ns; s++) { int p = bs.Read(1); for (int k = 0; k < 2; k++) { int e = s * 2 + k; for (int c = 0; c < 3; c++) ep[e, c] = (ep[e, c] << 1) | p; } }
            cbits++;
        }
        for (int e = 0; e < ns * 2; e++)
        {
            for (int c = 0; c < 3; c++) ep[e, c] = Expand(ep[e, c], cbits);
            ep[e, 3] = ab > 0 ? Expand(ep[e, 3], abits) : 255;
        }
        var idx = new int[16]; var idx2 = new int[16];
        for (int i = 0; i < 16; i++) idx[i] = bs.Read(IsAnchor(ns, part, i) ? ib - 1 : ib);
        if (ib2 > 0) for (int i = 0; i < 16; i++) idx2[i] = bs.Read(i == 0 ? ib2 - 1 : ib2);
        for (int i = 0; i < 16; i++)
        {
            int s = Subset(ns, part, i);
            int e0 = s * 2, e1 = s * 2 + 1;
            int[] wc, wa; int ic, ia;
            if (ib2 == 0) { wc = wa = ib == 2 ? W2 : ib == 3 ? W3 : W4; ic = ia = idx[i]; }
            else if (sel == 0) { wc = ib == 2 ? W2 : W3; ic = idx[i]; wa = ib2 == 2 ? W2 : W3; ia = idx2[i]; }
            else { wc = ib2 == 2 ? W2 : W3; ic = idx2[i]; wa = ib == 2 ? W2 : W3; ia = idx[i]; }
            int r = Interp(ep[e0, 0], ep[e1, 0], wc[ic]), g = Interp(ep[e0, 1], ep[e1, 1], wc[ic]), b = Interp(ep[e0, 2], ep[e1, 2], wc[ic]);
            int a = Interp(ep[e0, 3], ep[e1, 3], wa[ia]);
            if (rot == 1) { int t = a; a = r; r = t; } else if (rot == 2) { int t = a; a = g; g = t; } else if (rot == 3) { int t = a; a = b; b = t; }
            o[i] = (a << 24) | (r << 16) | (g << 8) | b;
        }
        return mode;
    }

    public static int[] Decode(byte[] d, int at, int w, int h, int[] modeCount)
    {
        var px = new int[w * h];
        var blk = new int[16];
        for (int by = 0; by < (h + 3) / 4; by++)
            for (int bx = 0; bx < (w + 3) / 4; bx++)
            {
                int m = Block(d, at, blk); at += 16;
                if (modeCount != null && m >= 0) modeCount[m]++;
                for (int y = 0; y < 4; y++) for (int x = 0; x < 4; x++)
                {
                    int X = bx * 4 + x, Y = by * 4 + y;
                    if (X < w && Y < h) px[Y * w + X] = blk[y * 4 + x];
                }
            }
        return px;
    }
}
