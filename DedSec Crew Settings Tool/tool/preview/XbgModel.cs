// WD2 .xbg reader (reverse engineered, read-only).
// Header: float at 36 = position scale (int16 * scale = metres), float at 48 = texture-position scale (guess).
// Mesh table: one entry per piece = u16 point size, u16 flag, then u32 x 6:
//   [byte start in the level's point block, triangles, corners (= 3 x triangles), first corner, points, points - 1]
// A piece whose byte start is 0 begins a new detail level. Each level's data in the file:
//   u32 size + point block (pieces one after another), then u32 size + u16 corner block; corners count from the
//   piece's own first point. The most detailed level usually sits in a separate .high.xbgmip file.
using System;
using System.Collections.Generic;

public static class XbgModel
{
    public class Piece { public int Stride, ByteStart, Tris, Corners, FirstCorner, Points; }
    public class Level { public List<Piece> Pieces = new List<Piece>(); public int PointBytes, CornerBytes, PointsAt = -1, CornersAt = -1; }

    public static List<Level> Levels(byte[] b)
    {
        var levels = new List<Level>();
        Level cur = null;
        for (int o = 4; o + 24 <= b.Length && o < 400000; o += 4)
        {
            uint t = BitConverter.ToUInt32(b, o + 4), c = BitConverter.ToUInt32(b, o + 8), vc = BitConverter.ToUInt32(b, o + 16), mx = BitConverter.ToUInt32(b, o + 20);
            if (t == 0 || c != 3 * t || vc == 0 || mx != vc - 1 || vc > 65536) continue;
            int stride = BitConverter.ToUInt16(b, o - 4);
            if (stride < 12 || stride > 128 || stride % 4 != 0) continue;   // a piece entry has its point size in front
            var p = new Piece { Stride = stride, ByteStart = (int)BitConverter.ToUInt32(b, o), Tris = (int)t, Corners = (int)c, FirstCorner = (int)BitConverter.ToUInt32(b, o + 12), Points = (int)vc };
            if (p.ByteStart == 0 || cur == null) { cur = new Level(); levels.Add(cur); }
            else if (p.ByteStart != cur.PointBytes) continue;          // not the next piece of this level
            cur.Pieces.Add(p);
            cur.PointBytes += p.Points * p.Stride;
            cur.CornerBytes += p.Corners * 2;
            o += 20;
        }
        // where each level's data is: u32 size + points, then (maybe after padding) u32 size + corners
        foreach (var l in levels)
        {
            for (int at = 0; at + 8 <= b.Length && l.PointsAt < 0; at += 2)
            {
                if (BitConverter.ToUInt32(b, at) != (uint)l.PointBytes) continue;
                for (int pad = 0; pad <= 16; pad += 2)
                {
                    int ia = at + 4 + l.PointBytes + pad;
                    if (ia + 4 > b.Length) break;
                    if (BitConverter.ToUInt32(b, ia) == (uint)l.CornerBytes && ia + 4 + l.CornerBytes <= b.Length) { l.PointsAt = at + 4; l.CornersAt = ia + 4; break; }
                }
            }
        }
        return levels;
    }

    public static XbgView.Mesh Best(byte[] b, out string note)
    {
        var lv = Levels(b);
        double scale = 1.0 / BitConverter.ToSingle(b, 36);
        if (double.IsInfinity(scale) || scale < 100 || scale > 1e7) scale = 16384;
        double uvScale = BitConverter.ToSingle(b, 48);
        if (!(uvScale > 0 && uvScale < 0.01)) uvScale = 1.0 / 65536;
        var found = lv.FindAll(l => l.PointsAt >= 0);
        note = string.Format("{0} level(s) listed, {1} in this file; scale 1/{2:0}; first in file: {3}", lv.Count, found.Count, scale,
            found.Count == 0 ? "-" : string.Join(" + ", found[0].Pieces.ConvertAll(p => p.Points + "x" + p.Stride + "B").ToArray()));
        if (found.Count == 0) return Simple(b, scale, ref note);        var l0 = found[0];
        var m = new XbgView.Mesh();
        foreach (var p in l0.Pieces)
        {
            int baseIndex = m.P.Count;
            for (int v = 0; v < p.Points; v++)
            {
                int o = l0.PointsAt + p.ByteStart + v * p.Stride;
                m.P.Add(new float[] { (float)(BitConverter.ToInt16(b, o) / scale), (float)(BitConverter.ToInt16(b, o + 2) / scale), (float)(BitConverter.ToInt16(b, o + 4) / scale) });
                m.UV.Add(new float[] { (float)(BitConverter.ToUInt16(b, o + 8) * uvScale), (float)(BitConverter.ToUInt16(b, o + 10) * uvScale) });
            }
            for (int k = 0; k + 2 < p.Corners; k += 3)
            {
                int at = l0.CornersAt + (p.FirstCorner + k) * 2;
                int a = BitConverter.ToUInt16(b, at), c = BitConverter.ToUInt16(b, at + 2), d = BitConverter.ToUInt16(b, at + 4);
                if (a >= p.Points || c >= p.Points || d >= p.Points) continue;
                m.T.Add(new[] { a + baseIndex, c + baseIndex, d + baseIndex });
            }
        }
        m.Note = note;
        return m;
    }

    // older finder for files whose table we don't read yet: one piece, u32 size + 36-B points, u32 size + corners
    static XbgView.Mesh Simple(byte[] b, double scale, ref string note)
    {
        for (int at = 0; at + 8 < b.Length; at += 2)
        {
            uint vs = BitConverter.ToUInt32(b, at);
            if (vs < 64 || at + 4 + vs + 8 > b.Length || vs % 36 != 0) continue;
            int vc = (int)(vs / 36);
            for (int pad = 0; pad <= 16; pad += 2)
            {
                int ia = at + 4 + (int)vs + pad;
                if (ia + 4 > b.Length) break;
                uint isz = BitConverter.ToUInt32(b, ia);
                if (isz < 6 || isz % 6 != 0 || ia + 4 + isz > b.Length) continue;
                int ic = (int)(isz / 2), max = 0; bool ok = true;
                for (int k = 0; k < ic; k++) { int v = BitConverter.ToUInt16(b, ia + 4 + k * 2); if (v >= vc) { ok = false; break; } if (v > max) max = v; }
                if (!ok || max != vc - 1) continue;
                note += "; simple layout";
                var m = XbgView.Decode(b, at + 4, vc, 36, scale, ia + 4, ic);
                m.Note = note;
                return m;
            }
        }
        return null;
    }
}