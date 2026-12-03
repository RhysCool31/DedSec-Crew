// .xbt = "TBX" header, then a normal DDS. DXT1 decoding of the biggest picture (first in the file).
using System;
using System.Text;
public static class XbtTexture
{
    public static int[] Decode(byte[] x, out int w, out int h, out string fourcc)
    {
        int d = Encoding.ASCII.GetString(x).IndexOf("DDS ");
        if (d < 0) throw new Exception("no DDS header");
        h = BitConverter.ToInt32(x, d + 12); w = BitConverter.ToInt32(x, d + 16);
        fourcc = Encoding.ASCII.GetString(x, d + 84, 4);
        if (fourcc == "ZOLA") return Bc7.Decode(x, d + 128, w, h, null);   // WD2's name for BC7
        if (fourcc == "ATI1" || fourcc == "BC4U") return Bc4(x, d + 128, w, h);
        if (fourcc != "DXT1" && fourcc != "DXT5") throw new Exception("format " + fourcc + " not supported yet");
        bool dxt5 = fourcc == "DXT5";
        int at = d + 128;
        var px = new int[w * h];
        for (int by = 0; by < (h + 3) / 4; by++)
            for (int bx = 0; bx < (w + 3) / 4; bx++)
            {
                var alpha = new int[16];
                if (dxt5)
                {
                    int a0 = x[at], a1 = x[at + 1];
                    ulong abits = 0; for (int k = 0; k < 6; k++) abits |= (ulong)x[at + 2 + k] << (8 * k);
                    var ap = new int[8]; ap[0] = a0; ap[1] = a1;
                    if (a0 > a1) for (int k = 1; k < 7; k++) ap[k + 1] = ((7 - k) * a0 + k * a1) / 7;
                    else { for (int k = 1; k < 5; k++) ap[k + 1] = ((5 - k) * a0 + k * a1) / 5; ap[6] = 0; ap[7] = 255; }
                    for (int k = 0; k < 16; k++) alpha[k] = ap[(int)((abits >> (3 * k)) & 7)];
                    at += 8;
                }
                int c0 = BitConverter.ToUInt16(x, at), c1 = BitConverter.ToUInt16(x, at + 2);
                uint bits = BitConverter.ToUInt32(x, at + 4);
                at += 8;
                var pal = new int[4];
                int[] r = new int[4], g = new int[4], b = new int[4];
                r[0] = ((c0 >> 11) & 31) * 255 / 31; g[0] = ((c0 >> 5) & 63) * 255 / 63; b[0] = (c0 & 31) * 255 / 31;
                r[1] = ((c1 >> 11) & 31) * 255 / 31; g[1] = ((c1 >> 5) & 63) * 255 / 63; b[1] = (c1 & 31) * 255 / 31;
                if (c0 > c1) { r[2] = (2 * r[0] + r[1]) / 3; g[2] = (2 * g[0] + g[1]) / 3; b[2] = (2 * b[0] + b[1]) / 3; r[3] = (r[0] + 2 * r[1]) / 3; g[3] = (g[0] + 2 * g[1]) / 3; b[3] = (b[0] + 2 * b[1]) / 3; }
                else { r[2] = (r[0] + r[1]) / 2; g[2] = (g[0] + g[1]) / 2; b[2] = (b[0] + b[1]) / 2; r[3] = 0; g[3] = 0; b[3] = 0; }
                for (int i = 0; i < 4; i++) pal[i] = unchecked((int)0xFF000000) | (r[i] << 16) | (g[i] << 8) | b[i];
                if (c0 <= c1 && !dxt5) pal[3] = 0;   // see-through
                for (int py = 0; py < 4; py++) for (int pxx = 0; pxx < 4; pxx++)
                {
                    int X = bx * 4 + pxx, Y = by * 4 + py;
                    if (X < w && Y < h) { int c = pal[(bits >> (2 * (py * 4 + pxx))) & 3]; if (dxt5) c = (c & 0xFFFFFF) | (alpha[py * 4 + pxx] << 24); px[Y * w + X] = c; }
                }
            }
        return px;
    }

    // ATI1 / BC4: one channel, 8-byte blocks laid out like DXT5's alpha block. Returned as opaque grey.
    static int[] Bc4(byte[] x, int at, int w, int h)
    {
        var px = new int[w * h];
        for (int by = 0; by < (h + 3) / 4; by++)
            for (int bx = 0; bx < (w + 3) / 4; bx++)
            {
                int a0 = x[at], a1 = x[at + 1];
                ulong bits = 0; for (int k = 0; k < 6; k++) bits |= (ulong)x[at + 2 + k] << (8 * k);
                at += 8;
                var ap = new int[8]; ap[0] = a0; ap[1] = a1;
                if (a0 > a1) for (int k = 1; k < 7; k++) ap[k + 1] = ((7 - k) * a0 + k * a1) / 7;
                else { for (int k = 1; k < 5; k++) ap[k + 1] = ((5 - k) * a0 + k * a1) / 5; ap[6] = 0; ap[7] = 255; }
                for (int py = 0; py < 4; py++) for (int pxx = 0; pxx < 4; pxx++)
                {
                    int X = bx * 4 + pxx, Y = by * 4 + py;
                    if (X >= w || Y >= h) continue;
                    int v = ap[(int)((bits >> (3 * (py * 4 + pxx))) & 7)];
                    px[Y * w + X] = unchecked((int)0xFF000000) | (v << 16) | (v << 8) | v;
                }
            }
        return px;
    }

    // cloth colours: black in the mask = colour 1, red/green/blue = colours 2/3/4. Colours are linear -> screen.
    public static int[] Tint(int[] mask, float[][] cols)
    {
        var o = new int[mask.Length];
        Func<double, int> srgb = v => (int)Math.Max(0, Math.Min(255, Math.Pow(Math.Max(0, v), 1 / 2.2) * 255));
        for (int i = 0; i < mask.Length; i++)
        {
            double r = ((mask[i] >> 16) & 255) / 255.0, g = ((mask[i] >> 8) & 255) / 255.0, b = (mask[i] & 255) / 255.0;
            double rest = Math.Max(0, 1 - r - g - b);
            // black = colour 1 (the main cloth), red = colour 2, green = colour 3, blue = colour 4
            double R = rest * cols[0][0] + r * cols[1][0] + g * cols[2][0] + b * cols[3][0];
            double G = rest * cols[0][1] + r * cols[1][1] + g * cols[2][1] + b * cols[3][1];
            double B = rest * cols[0][2] + r * cols[1][2] + g * cols[2][2] + b * cols[3][2];
            o[i] = unchecked((int)0xFF000000) | (srgb(R) << 16) | (srgb(G) << 8) | srgb(B);
        }
        return o;
    }
}