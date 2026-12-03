// Reads outfit and part data straight from the player's own game archives (graphickit_models.lib and
// graphickit_parts.lib), so the preview needs no exported files. Read-only.
// Each outfit: its parts, the colour variant it picked for each, and any bone attachment + fit scale.
//
// The .lib files are nbCF version 3 ("binary object"): "nbCF", u32 version (3), u32 object count, u32 value count,
// then the root object. Object: count children (or a link to an earlier object), u32 name hash, count values, then per
// value u32 name hash + count size + bytes (or a link back to an identical earlier value), then the children.
// Count: one byte < 0xFE, or 0xFE / 0xFF + u32 (0xFE = link). Object link = number of the earlier object (read order);
// value link = distance back from where the count starts. The reader checks the object count against the header.
using System;
using System.Collections.Generic;
using System.Text;

public class OutfitData
{
    public class Part { public ulong Key; public string Name, Geo, DefaultModel; public List<string> Models = new List<string>(); }
    // one piece as an outfit wears it. Raw values (for the character maker): Facial = facial pose (8 B),
    // PoseId / PoseText / PosePath = body pose (heads), BoneText = "Head" etc. when pinned to a bone, Trans / Rot = the pin's
    // nudge and turn (bytes as stored: 3 floats each)
    public class Piece
    {
        public ulong PartKey; public string Model; public long Bone = -1; public float[] Scale = { 1, 1, 1 };
        public byte[] Facial, PoseId, PoseText, PosePath, BoneText, BoneRaw, TransRaw, RotRaw, ScaleRaw;
    }
    public class Outfit { public ulong Key; public string Name; public List<Piece> Pieces = new List<Piece>(); public List<Piece> All = new List<Piece>(); }

    public Dictionary<ulong, Part> Parts = new Dictionary<ulong, Part>();
    public Dictionary<ulong, Outfit> Outfits = new Dictionary<ulong, Outfit>();
    public Dictionary<string, Outfit> OutfitsByName = new Dictionary<string, Outfit>(StringComparer.OrdinalIgnoreCase);
    public List<string> Log = new List<string>();

    // ---------- nbCF v3 reader ----------
    public class Obj { public uint Hash; public Dictionary<uint, byte[]> Values = new Dictionary<uint, byte[]>(); public List<Obj> Children = new List<Obj>(); }

    class Reader
    {
        readonly byte[] d; int pos; public readonly List<Obj> Seen = new List<Obj>();
        public Reader(byte[] data, int start) { d = data; pos = start; }
        uint Count(out bool link)
        {
            byte b = d[pos++]; link = false;
            if (b < 0xFE) return b;
            link = b == 0xFE;
            uint v = BitConverter.ToUInt32(d, pos); pos += 4; return v;
        }
        public Obj Read()
        {
            bool link;
            uint children = Count(out link);
            if (link) return Seen[(int)children];
            var o = new Obj();
            Seen.Add(o);
            o.Hash = BitConverter.ToUInt32(d, pos); pos += 4;
            uint values = Count(out link);
            if (link) throw new Exception("value count can't be a link");
            for (uint i = 0; i < values; i++)
            {
                uint h = BitConverter.ToUInt32(d, pos); pos += 4;
                int at = pos;
                uint size = Count(out link);
                byte[] v;
                if (link)
                {
                    int back = pos; pos = at - (int)size;
                    bool l2; uint s2 = Count(out l2);
                    if (l2) throw new Exception("link to a link");
                    v = new byte[s2]; Buffer.BlockCopy(d, pos, v, 0, (int)s2);
                    pos = back;
                }
                else { v = new byte[size]; Buffer.BlockCopy(d, pos, v, 0, (int)size); pos += (int)size; }
                o.Values[h] = v;
            }
            for (uint i = 0; i < children; i++) o.Children.Add(Read());
            return o;
        }
    }

    public static Obj Parse(byte[] lib, out int objects, out uint headerObjects)
    {
        if (lib.Length < 16 || lib[0] != 'n' || lib[1] != 'b' || lib[2] != 'C' || lib[3] != 'F') throw new Exception("not an nbCF file");
        if (BitConverter.ToUInt32(lib, 4) != 3) throw new Exception("nbCF version " + BitConverter.ToUInt32(lib, 4) + ", expected 3");
        headerObjects = BitConverter.ToUInt32(lib, 8);
        var r = new Reader(lib, 16);
        var root = r.Read();
        objects = r.Seen.Count;
        return root;
    }

    // ---------- outfits ----------
    static uint H(string s) { return Crc32(s); }
    static string Str(Obj o, string name) { byte[] v; if (!o.Values.TryGetValue(H(name), out v) || v.Length < 1) return null; int n = v.Length; if (v[n - 1] == 0) n--; return Encoding.ASCII.GetString(v, 0, n); }
    static ulong U64(Obj o, string name) { byte[] v; return o.Values.TryGetValue(H(name), out v) && v.Length >= 8 ? BitConverter.ToUInt64(v, 0) : 0; }

    static uint[] crcTable;
    public static uint Crc32(string s)
    {
        if (crcTable == null)
        {
            var t = new uint[256];
            for (uint i = 0; i < 256; i++) { uint c = i; for (int k = 0; k < 8; k++) c = (c & 1) != 0 ? 0xEDB88320u ^ (c >> 1) : c >> 1; t[i] = c; }
            crcTable = t;
        }
        uint crc = 0xFFFFFFFF;
        foreach (char ch in s) crc = crcTable[(crc ^ (byte)ch) & 0xFF] ^ (crc >> 8);
        return crc ^ 0xFFFFFFFF;
    }

    static Obj LoadLib(Dictionary<ulong, WdArchive.Entry> idx, string name, List<string> log)
    {
        WdArchive.Entry e;
        if (!idx.TryGetValue(WdArchive.NameHash(@"generated\databases\generic\" + name), out e)) throw new Exception(name + " not found in the game files");
        int n; uint hn;
        var root = Parse(WdArchive.Read(e), out n, out hn);
        log.Add(string.Format("{0}: {1} objects read, header says {2}{3}", name, n, hn, n == hn ? "" : " (MISMATCH)"));
        return root;
    }

    public static OutfitData Load(Dictionary<ulong, WdArchive.Entry> idx)
    {
        var od = new OutfitData();
        var parts = LoadLib(idx, "graphickit_parts.lib", od.Log);
        foreach (var o in parts.Children)
        {
            var p = new Part { Key = U64(o, "hidKey"), Name = Str(o, "text_hidName"), Geo = Str(o, "text_fileGeometry") };
            foreach (var c in o.Children) if (c.Hash == H("VisualModelOverrideList"))
                foreach (var v in c.Children) { var s = Str(v, "text_fileVisualModelOverride"); if (s != null) { if (p.DefaultModel == null) p.DefaultModel = s; p.Models.Add(s); } }
            if (p.Key != 0) od.Parts[p.Key] = p;
        }
        var models = LoadLib(idx, "graphickit_models.lib", od.Log);
        uint hParts = H("Parts"), hBone = H("BoneAnchor");
        uint hFacial = H("facialposedefinitionExtraFacialPoseDefinition"), hPoseId = H("selPoseDefinitionId"), hPoseText = H("text_selPoseDefinitionPathID"), hPosePath = H("selPoseDefinitionPathID");
        uint hBoneText = H("text_selBoneName"), hTrans = H("vectorTranslation"), hRot = H("angvecRotation");
        foreach (var o in models.Children)
        {
            var ot = new Outfit { Key = U64(o, "hidKey"), Name = Str(o, "text_hidName") };
            foreach (var list in o.Children)
            {
                if (list.Hash != hParts) continue;
                foreach (var pt in list.Children)
                {
                    var pc = new Piece { PartKey = U64(pt, "graphickitpartPart"), Model = Str(pt, "text_selVisualModelOverride") };
                    pt.Values.TryGetValue(hFacial, out pc.Facial);
                    pt.Values.TryGetValue(hPoseId, out pc.PoseId);
                    pt.Values.TryGetValue(hPoseText, out pc.PoseText);
                    pt.Values.TryGetValue(hPosePath, out pc.PosePath);
                    foreach (var ba in pt.Children)
                    {
                        if (ba.Hash != hBone) continue;
                        byte[] bn, sc;
                        if (ba.Values.TryGetValue(H("selBoneName"), out bn)) { pc.BoneRaw = bn; if (bn.Length >= 4) { uint b = BitConverter.ToUInt32(bn, 0); if (b != 0xFFFFFFFF) pc.Bone = b; } }
                        if (ba.Values.TryGetValue(H("vectorNonUniformScale"), out sc) && sc.Length >= 12) { pc.ScaleRaw = sc; pc.Scale = new[] { BitConverter.ToSingle(sc, 0), BitConverter.ToSingle(sc, 4), BitConverter.ToSingle(sc, 8) }; }
                        ba.Values.TryGetValue(hBoneText, out pc.BoneText);
                        ba.Values.TryGetValue(hTrans, out pc.TransRaw);
                        ba.Values.TryGetValue(hRot, out pc.RotRaw);
                    }
                    if (pc.PartKey != 0) ot.All.Add(pc);
                    bool dup = false;
                    foreach (var q in ot.Pieces) if (q.PartKey == pc.PartKey) dup = true;
                    if (pc.PartKey != 0 && !dup) ot.Pieces.Add(pc);
                }
            }
            if (ot.Key != 0) od.Outfits[ot.Key] = ot;
            if (ot.Name != null) od.OutfitsByName[ot.Name] = ot;
        }
        od.Log.Add(string.Format("{0} parts, {1} outfits", od.Parts.Count, od.Outfits.Count));
        return od;
    }

    // the head shape the outfit wears (for fitting hats), or null
    public string HeadGeo(Outfit o)
    {
        foreach (var pc in o.Pieces) { Part p; if (Parts.TryGetValue(pc.PartKey, out p) && p.Geo != null && System.Text.RegularExpressions.Regex.IsMatch(p.Geo, @"\\heads\\body_\w+_head\.xbg$")) return p.Geo; }
        return null;
    }
}
