// Reverse-engineering helper for WD2 .xbg models (read-only). Decodes points + triangles with a guessed layout,
// draws them shaded to a PNG so the guess can be checked by eye.
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;

public static class XbgView
{
    public class Mesh { public List<float[]> P = new List<float[]>(); public List<float[]> UV = new List<float[]>(); public List<int[]> T = new List<int[]>(); public List<int> TriColour = new List<int>(); public string Note = ""; }

    // positions = 3 x int16 / scale at the start of each vertex; triangles = u16 list
    public static Mesh Decode(byte[] b, int vStart, int vCount, int stride, double scale, int iStart, int iCount)
    {
        var m = new Mesh();
        double uvScale = BitConverter.ToSingle(b, 48);
        if (!(uvScale > 0 && uvScale < 0.01)) uvScale = 1.0 / 65536;
        for (int v = 0; v < vCount; v++)
        {
            int o = vStart + v * stride;
            m.P.Add(new float[] { (float)(BitConverter.ToInt16(b, o) / scale), (float)(BitConverter.ToInt16(b, o + 2) / scale), (float)(BitConverter.ToInt16(b, o + 4) / scale) });
            m.UV.Add(new float[] { (float)(BitConverter.ToUInt16(b, o + 8) * uvScale), (float)(BitConverter.ToUInt16(b, o + 10) * uvScale) });
        }
        int bad = 0;
        for (int t = 0; t + 2 < iCount; t += 3)
        {
            int a = BitConverter.ToUInt16(b, iStart + t * 2), c = BitConverter.ToUInt16(b, iStart + t * 2 + 2), d = BitConverter.ToUInt16(b, iStart + t * 2 + 4);
            if (a >= vCount || c >= vCount || d >= vCount) { bad++; continue; }
            m.T.Add(new[] { a, c, d });
        }
        float[] mn = { 1e9f, 1e9f, 1e9f }, mx = { -1e9f, -1e9f, -1e9f };
        foreach (var p in m.P) for (int k = 0; k < 3; k++) { mn[k] = Math.Min(mn[k], p[k]); mx[k] = Math.Max(mx[k], p[k]); }
        m.Note = string.Format("points {0}, triangles {1}, bad {2}, box x {3:0.###}..{4:0.###} y {5:0.###}..{6:0.###} z {7:0.###}..{8:0.###}",
            m.P.Count, m.T.Count, bad, mn[0], mx[0], mn[1], mx[1], mn[2], mx[2]);
        return m;
    }

    // flat-shaded render, z up; yaw turns it around the up axis
    public static void Render(Mesh m, string png, int size, double yawDeg, double pitchDeg)
    {
        double yaw = yawDeg * Math.PI / 180, pitch = pitchDeg * Math.PI / 180;
        float[] mn = { 1e9f, 1e9f, 1e9f }, mx = { -1e9f, -1e9f, -1e9f };
        foreach (var p in m.P) for (int k = 0; k < 3; k++) { mn[k] = Math.Min(mn[k], p[k]); mx[k] = Math.Max(mx[k], p[k]); }
        double cx = (mn[0] + mx[0]) / 2, cy = (mn[1] + mx[1]) / 2, cz = (mn[2] + mx[2]) / 2;
        double span = Math.Max(mx[0] - mn[0], Math.Max(mx[1] - mn[1], mx[2] - mn[2])) * 1.15;
        var sp = new double[m.P.Count][];
        for (int i = 0; i < m.P.Count; i++)
        {
            double x = m.P[i][0] - cx, y = m.P[i][1] - cy, z = m.P[i][2] - cz;
            double x1 = x * Math.Cos(yaw) - y * Math.Sin(yaw), y1 = x * Math.Sin(yaw) + y * Math.Cos(yaw);   // around z
            double y2 = y1 * Math.Cos(pitch) - z * Math.Sin(pitch), z2 = y1 * Math.Sin(pitch) + z * Math.Cos(pitch); // tilt
            sp[i] = new[] { (x1 / span + 0.5) * size, (0.5 - z2 / span) * size, y2, x1, z2 };
        }
        var zb = new double[size * size];
        for (int i = 0; i < zb.Length; i++) zb[i] = double.MaxValue;
        var bmp = new Bitmap(size, size, PixelFormat.Format24bppRgb);
        using (var g = Graphics.FromImage(bmp)) g.Clear(Color.FromArgb(40, 44, 52));
        var px = new int[size * size];
        for (int i = 0; i < px.Length; i++) px[i] = unchecked((int)0xFF282C34);
        foreach (var t in m.T)
        {
            var a = sp[t[0]]; var b2 = sp[t[1]]; var c = sp[t[2]];
            // light from the normal of the projected triangle (view-space), works for both windings
            // normal in metres (view space: x right, z up, depth away), light from front-top-left
            double ux = b2[3] - a[3], uy = b2[4] - a[4], uz = b2[2] - a[2], vx = c[3] - a[3], vy = c[4] - a[4], vz = c[2] - a[2];
            double nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx;
            double len = Math.Sqrt(nx * nx + ny * ny + nz * nz); if (len < 1e-12) continue;
            double shade = Math.Abs((nx * -0.35 + ny * 0.55 + nz * -0.76) / len); shade = 0.18 + 0.82 * Math.Min(1, shade);
            int col = unchecked((int)0xFF000000) | ((int)(shade * 210) << 16) | ((int)(shade * 205) << 8) | (int)(shade * 190);
            int x0 = (int)Math.Max(0, Math.Floor(Math.Min(a[0], Math.Min(b2[0], c[0])))), x1 = (int)Math.Min(size - 1, Math.Ceiling(Math.Max(a[0], Math.Max(b2[0], c[0]))));
            int y0 = (int)Math.Max(0, Math.Floor(Math.Min(a[1], Math.Min(b2[1], c[1])))), y1 = (int)Math.Min(size - 1, Math.Ceiling(Math.Max(a[1], Math.Max(b2[1], c[1]))));
            double area = (b2[0] - a[0]) * (c[1] - a[1]) - (b2[1] - a[1]) * (c[0] - a[0]);
            if (Math.Abs(area) < 1e-9) continue;
            for (int y = y0; y <= y1; y++) for (int x = x0; x <= x1; x++)
            {
                double w0 = ((b2[0] - x) * (c[1] - y) - (b2[1] - y) * (c[0] - x)) / area;
                double w1 = ((c[0] - x) * (a[1] - y) - (c[1] - y) * (a[0] - x)) / area;
                double w2 = 1 - w0 - w1;
                if (w0 < 0 || w1 < 0 || w2 < 0) continue;
                double z = w0 * a[2] + w1 * b2[2] + w2 * c[2];
                int k = y * size + x;
                if (z < zb[k]) { zb[k] = z; px[k] = col; }
            }
        }
        var data = bmp.LockBits(new Rectangle(0, 0, size, size), ImageLockMode.WriteOnly, PixelFormat.Format32bppRgb);
        System.Runtime.InteropServices.Marshal.Copy(px, 0, data.Scan0, px.Length);
        bmp.UnlockBits(data);
        bmp.Save(png, ImageFormat.Png);
        bmp.Dispose();
    }

    public static int[] Pixels(Bitmap tex) {
        var d = tex.LockBits(new Rectangle(0, 0, tex.Width, tex.Height), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
        var px = new int[tex.Width * tex.Height];
        System.Runtime.InteropServices.Marshal.Copy(d.Scan0, px, 0, px.Length);
        tex.UnlockBits(d);
        return px;
    }

    public static void RenderTex(Mesh m, string png, int size, double yawDeg, double pitchDeg, int[] tex, int tw, int th)
    {
        double yaw = yawDeg * Math.PI / 180, pitch = pitchDeg * Math.PI / 180;
        float[] mn = { 1e9f, 1e9f, 1e9f }, mx = { -1e9f, -1e9f, -1e9f };
        foreach (var p in m.P) for (int k = 0; k < 3; k++) { mn[k] = Math.Min(mn[k], p[k]); mx[k] = Math.Max(mx[k], p[k]); }
        double cx = (mn[0] + mx[0]) / 2, cy = (mn[1] + mx[1]) / 2, cz = (mn[2] + mx[2]) / 2;
        double span = Math.Max(mx[0] - mn[0], Math.Max(mx[1] - mn[1], mx[2] - mn[2])) * 1.15;
        var sp = new double[m.P.Count][];
        for (int i = 0; i < m.P.Count; i++)
        {
            double x = m.P[i][0] - cx, y = m.P[i][1] - cy, z = m.P[i][2] - cz;
            double x1 = x * Math.Cos(yaw) - y * Math.Sin(yaw), y1 = x * Math.Sin(yaw) + y * Math.Cos(yaw);
            double y2 = y1 * Math.Cos(pitch) - z * Math.Sin(pitch), z2 = y1 * Math.Sin(pitch) + z * Math.Cos(pitch);
            sp[i] = new[] { (x1 / span + 0.5) * size, (0.5 - z2 / span) * size, y2, x1, z2 };
        }
        var zb = new double[size * size];
        for (int i = 0; i < zb.Length; i++) zb[i] = double.MaxValue;
        var px = new int[size * size];
        for (int i = 0; i < px.Length; i++) px[i] = unchecked((int)0xFF282C34);
        for (int ti = 0; ti < m.T.Count; ti++)
        {
            var t = m.T[ti];
            int fixedCol = ti < m.TriColour.Count ? m.TriColour[ti] : 0;
            var a = sp[t[0]]; var b2 = sp[t[1]]; var c = sp[t[2]];
            var ua = m.UV[t[0]]; var ub = m.UV[t[1]]; var uc = m.UV[t[2]];
            double ux = b2[3] - a[3], uy = b2[4] - a[4], uz = b2[2] - a[2], vx = c[3] - a[3], vy = c[4] - a[4], vz = c[2] - a[2];
            double nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx;
            double len = Math.Sqrt(nx * nx + ny * ny + nz * nz); if (len < 1e-12) continue;
            double shade = Math.Abs((nx * -0.35 + ny * 0.55 + nz * -0.76) / len); shade = 0.35 + 0.65 * Math.Min(1, shade);
            int x0 = (int)Math.Max(0, Math.Floor(Math.Min(a[0], Math.Min(b2[0], c[0])))), x1 = (int)Math.Min(size - 1, Math.Ceiling(Math.Max(a[0], Math.Max(b2[0], c[0]))));
            int y0 = (int)Math.Max(0, Math.Floor(Math.Min(a[1], Math.Min(b2[1], c[1])))), y1 = (int)Math.Min(size - 1, Math.Ceiling(Math.Max(a[1], Math.Max(b2[1], c[1]))));
            double area = (b2[0] - a[0]) * (c[1] - a[1]) - (b2[1] - a[1]) * (c[0] - a[0]);
            if (Math.Abs(area) < 1e-9) continue;
            for (int y = y0; y <= y1; y++) for (int x = x0; x <= x1; x++)
            {
                double w0 = ((b2[0] - x) * (c[1] - y) - (b2[1] - y) * (c[0] - x)) / area;
                double w1 = ((c[0] - x) * (a[1] - y) - (c[1] - y) * (a[0] - x)) / area;
                double w2 = 1 - w0 - w1;
                if (w0 < 0 || w1 < 0 || w2 < 0) continue;
                double z = w0 * a[2] + w1 * b2[2] + w2 * c[2];
                int k = y * size + x;
                if (z >= zb[k]) continue;
                zb[k] = z;
                double u = w0 * ua[0] + w1 * ub[0] + w2 * uc[0], v = w0 * ua[1] + w1 * ub[1] + w2 * uc[1];
                int tx = (int)Math.Floor((u - Math.Floor(u)) * tw), ty = (int)Math.Floor((v - Math.Floor(v)) * th);
                int col = fixedCol != 0 ? fixedCol : tex[Math.Min(th - 1, ty) * tw + Math.Min(tw - 1, tx)];
                int r = (int)(((col >> 16) & 255) * shade), g = (int)(((col >> 8) & 255) * shade), bl = (int)((col & 255) * shade);
                px[k] = unchecked((int)0xFF000000) | (r << 16) | (g << 8) | bl;
            }
        }
        var bmp = new Bitmap(size, size, PixelFormat.Format32bppRgb);
        var data = bmp.LockBits(new Rectangle(0, 0, size, size), ImageLockMode.WriteOnly, PixelFormat.Format32bppRgb);
        System.Runtime.InteropServices.Marshal.Copy(px, 0, data.Scan0, px.Length);
        bmp.UnlockBits(data);
        bmp.Save(png, ImageFormat.Png);
        bmp.Dispose();
    }
}