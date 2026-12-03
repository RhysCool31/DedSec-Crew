// Watch Dogs 2 .loc reader (and later writer). Decoding logic ported from
// github.com/ahmet-celik/watch-dogs-loc-tool Loc.cs (zlib license, (c) celikeins), rewritten to work on a byte array.
using System;
using System.Collections.Generic;
using System.IO;
using System.Text;

namespace WD2Loc
{
    public class Entry
    {
        public uint Id;          // string id (for pseudo entries: first skipped id)
        public bool Pseudo;      // skip marker (ids with no string)
        public uint Skip;        // pseudo: number of ids skipped
        public uint Lo, Hi;      // bit range, relative to subtable start
        public string Text;      // decoded
        public int CodeBytes;    // bytes used by its size code in the file
    }

    public class Block
    {
        public bool Empty;              // offset 0 in the block offset table (j >= 64)
        public uint CodesStart;         // absolute file offset of size codes
        public uint BitsStart;          // absolute file offset of bitstream
        public uint BitsEnd;            // absolute: BitsStart + ceil(maxbit/8)
        public List<Entry> Entries = new List<Entry>();
    }

    public class SubTable
    {
        public uint MaxId, Size, Delta;  // from meta
        public int MetaBytes;            // 4, 6 or 8
        public uint MetaPos;             // absolute file offset of this meta record
        public uint MetaRaw0, MetaRaw1;  // raw first/second u16
        public uint Start;               // absolute file offset of subtable data
        public uint FirstId;             // first id of this subtable
        public List<Block> Blocks = new List<Block>();
        public ushort[] BlockOffsets;
    }

    public class Table
    {
        public uint FirstId, OffsetLength, Offset, Length;
        public List<SubTable> Subs = new List<SubTable>();
        public uint DataEnd;             // absolute end of last subtable
    }

    public class LocFile
    {
        public byte[] D;
        public short Magic, Version, Language;
        public ushort TableCount;
        public uint TreeOffset, TreeMetaOffset, NodesCount;
        public uint[] TreeMeta;
        public List<Table> Tables = new List<Table>();
        public StringBuilder Log = new StringBuilder();

        int p;
        ushort U16() { ushort v = BitConverter.ToUInt16(D, p); p += 2; return v; }
        uint U32() { uint v = BitConverter.ToUInt32(D, p); p += 4; return v; }
        byte U8() { return D[p++]; }

        public static LocFile Load(string path)
        {
            var f = new LocFile();
            f.D = File.ReadAllBytes(path);
            f.Parse();
            return f;
        }

        void Parse()
        {
            p = 0;
            Magic = (short)U16(); Version = (short)U16();
            if (Magic != 0x4C53 || Version != 1) throw new Exception("not a loc file");
            Language = (short)U16(); TableCount = U16(); TreeOffset = U32();
            long endOfTables = -1;
            for (int i = 0; i < TableCount; i++)
            {
                var t = new Table();
                t.FirstId = U32(); t.OffsetLength = U32();
                int save = p;
                t.Offset = t.OffsetLength >> 4; t.Length = t.OffsetLength & 15;
                p = (int)t.Offset;
                var metas = new List<SubTable>();
                for (int k = 0; k < t.Length; k++)
                {
                    var s = new SubTable();
                    int ms = p;
                    s.MetaPos = (uint)p;
                    uint first = U16(), second = U16();
                    s.MetaRaw0 = first; s.MetaRaw1 = second;
                    uint whole = (first << 16) + second;
                    s.Delta = second;
                    if (whole >= 0x80000000u)
                    {
                        s.Size = U16();
                        if (((whole >> 30) & 1) != 0) { uint extra = U16(); s.Delta += (extra << 16); }
                        s.MaxId = first & 0x3FFF;
                    }
                    else
                    {
                        s.MaxId = first >> 7;
                        s.Size = (whole >> 12) & 0x7FF;
                        s.Delta &= 0xFFF;
                    }
                    s.MetaBytes = p - ms;
                    metas.Add(s);
                }
                uint blockFirstId = t.FirstId;
                uint blockPos = (uint)p;
                foreach (var s in metas)
                {
                    blockFirstId += s.Delta;
                    s.FirstId = blockFirstId;
                    s.Start = blockPos;
                    ReadSub(s, ref blockFirstId);
                    blockPos += s.Size;
                    t.Subs.Add(s);
                }
                t.DataEnd = blockPos;
                endOfTables = blockPos;
                Tables.Add(t);
                p = save;
            }
            TreeMetaOffset = (uint)(endOfTables + (-endOfTables & 3));
            uint tml = (TreeOffset - TreeMetaOffset) >> 2;
            TreeMeta = new uint[tml];
            p = (int)TreeMetaOffset;
            for (uint i = 0; i < tml; i++) TreeMeta[tml - i - 1] = U32();
            NodesCount = U32();
        }

        void ReadSub(SubTable s, ref uint idBegin)
        {
            p = (int)s.Start;
            uint idCount = s.MaxId + 1;
            uint nOff = (idCount - 1) >> 6;
            s.BlockOffsets = new ushort[nOff];
            for (uint i = 0; i < nOff; i++) s.BlockOffsets[i] = U16();
            for (uint j = 0; j < idCount; j += 64)
            {
                var b = new Block();
                if (j >= 64)
                {
                    uint off = s.BlockOffsets[(j >> 6) - 1];
                    if (off == 0) { b.Empty = true; s.Blocks.Add(b); continue; }
                    p = (int)(s.Start + off);
                }
                b.CodesStart = (uint)p;
                uint bits = 0; uint k = 0;
                uint limit = Math.Min(idCount - j, 64);
                while (k < limit)
                {
                    var e = new Entry();
                    e.Id = idBegin + j + k;
                    int cs = p;
                    uint c = U8();
                    if (c > 0xF0)
                    {
                        e.Pseudo = true; e.Skip = c - 240; k += c - 240;
                        if (k > 64) throw new Exception("pseudo overflow at id " + e.Id);
                    }
                    else
                    {
                        if (c == 0xF0) { c = U8(); c = ((c << 8) + U8()) + 5340; }
                        else if (c >= 0xDC) { c = ((c << 8) + U8()) - 56100; }
                        if (c != 0) c = 2 * c + 4;
                        e.Lo = bits; bits += c; e.Hi = bits; k++;
                    }
                    e.CodeBytes = p - cs;
                    b.Entries.Add(e);
                }
                b.BitsStart = (uint)p;
                b.BitsEnd = b.BitsStart + (bits + 7) / 8;
                uint delta = ((uint)p - s.Start) << 3;
                foreach (var e in b.Entries) if (!e.Pseudo) { e.Lo += delta; e.Hi += delta; }
                s.Blocks.Add(b);
            }
            idBegin += idCount;
        }

        // ---------- decoding (straight port of Loc.cs) ----------
        uint ReadU32BE(uint pos)
        {
            uint v = 0;
            for (int i = 0; i < 4; i++) v = (v << 8) | (pos + i < D.Length ? D[pos + i] : (byte)0);
            return v;
        }
        byte ByteAt(uint pos) { return pos < D.Length ? D[pos] : (byte)0; }

        public string Decode(uint subStart, uint lo, uint hi)
        {
            uint bitLength = hi - lo;
            if (bitLength == 0) return "";
            var units = new List<ushort>();
            uint byteOffset = subStart + (lo >> 3);
            uint bitLeft = lo & 7;
            uint cur = ReadU32BE(byteOffset) << (int)bitLeft;
            byteOffset += 4;
            while ((int)bitLength > 0)
            {
                uint masked = cur & 0xFFFFFFE0u;
                uint pos = FindTreePosition(ref bitLength, ref byteOffset, ref bitLeft, ref cur, masked);
                Dfs(units, pos);
            }
            var bytes = new byte[units.Count * 2];
            for (int i = 0; i < units.Count; i++) { bytes[2 * i] = (byte)units[i]; bytes[2 * i + 1] = (byte)(units[i] >> 8); }
            return Encoding.Unicode.GetString(bytes);
        }

        // how many bits the decoder actually consumes for a string (can exceed hi-lo: the last code may
        // run into the following bits, which the original packer arranged to match)
        public int Consumed(uint lo, uint hi)
        {
            uint bitLength = hi - lo;
            if (bitLength == 0) return 0;
            uint byteOffset = lo >> 3, bitLeft = lo & 7;      // lo here = absolute bit position in the file
            uint cur = ReadU32BE(byteOffset) << (int)bitLeft; byteOffset += 4;
            while ((int)bitLength > 0)
            {
                uint masked = cur & 0xFFFFFFE0u;
                FindTreePosition(ref bitLength, ref byteOffset, ref bitLeft, ref cur, masked);
            }
            return (int)(hi - lo) - (int)bitLength;
        }

        public string OverlapReport()
        {
            var sb = new StringBuilder(); var cats = new SortedDictionary<string, int>(); int shown = 0;
            for (int ti = 0; ti < Tables.Count; ti++)
            {
                var t = Tables[ti];
                for (int si = 0; si < t.Subs.Count; si++)
                {
                    var s = t.Subs[si]; uint subEndBit = (s.Start + s.Size) * 8;
                    for (int bi = 0; bi < s.Blocks.Count; bi++)
                    {
                        var b = s.Blocks[bi]; if (b.Empty) continue;
                        var real = b.Entries.FindAll(x => !x.Pseudo);
                        for (int ei = 0; ei < real.Count; ei++)
                        {
                            var e = real[ei];
                            uint absLo = s.Start * 8 + e.Lo, absHi = s.Start * 8 + e.Hi;
                            int over = Consumed(absLo, absHi) - (int)(e.Hi - e.Lo);
                            if (over <= 0) continue;
                            uint endBit = absHi + (uint)over;
                            string cat;
                            if (ei < real.Count - 1) cat = "into next string (same block)";
                            else if (endBit <= b.BitsEnd * 8 && absHi < b.BitsEnd * 8) cat = "into block padding";
                            else if (endBit <= subEndBit) cat = "into next block of same subtable";
                            else if (si < t.Subs.Count - 1) cat = "INTO NEXT SUBTABLE";
                            else cat = "INTO NEXT TABLE / TREE";
                            cats[cat] = (cats.ContainsKey(cat) ? cats[cat] : 0) + 1;
                            if (cat.StartsWith("INTO") && shown++ < 10) sb.AppendLine("  id " + e.Id + " over=" + over + " " + cat);
                        }
                    }
                }
            }
            foreach (var kv in cats) sb.AppendLine(kv.Key + ": " + kv.Value);
            return sb.ToString();
        }

        public uint Node(uint idx) { return BitConverter.ToUInt32(D, (int)(TreeOffset + 4 * idx)); }

        void Dfs(List<ushort> outp, uint treePosition)
        {
            var st = new Stack<ushort>();
            st.Push((ushort)treePosition);
            while (st.Count > 0)
            {
                ushort idx = st.Pop();
                uint node = Node(idx);
                if (node <= 0xFFFF) outp.Add((ushort)node);
                else { st.Push((ushort)node); st.Push((ushort)(node >> 16)); }
            }
        }

        uint FindTreePosition(ref uint bitLength, ref uint byteOffset, ref uint bitLeft, ref uint cur, uint masked)
        {
            uint tp; bool was24 = false; var tm = TreeMeta;
            if (masked >= tm[6])
            {
                if (masked >= tm[8])
                {
                    if (masked >= tm[10]) throw new Exception("bad code (exit 42)");
                    was24 = true; bitLength -= 24;
                    tp = unchecked(tm[11] + masked) >> 8;
                    bitLeft += 16;
                    uint nb = ByteAt(byteOffset); byteOffset += 1;
                    cur = unchecked((cur << 24) + (nb << (int)bitLeft));
                    if (bitLeft >= 16) { bitLeft -= 8; nb = ByteAt(byteOffset); byteOffset += 1; cur = unchecked(cur + (nb << (int)bitLeft)); }
                }
                else { cur <<= 16; bitLength -= 16; tp = unchecked(tm[9] + masked) >> 16; bitLeft += 8; }
            }
            else
            {
                if (masked >= tm[2])
                {
                    if (masked >= tm[4]) { cur <<= 14; bitLength -= 14; tp = unchecked(tm[7] + masked) >> 18; bitLeft += 6; }
                    else { cur <<= 12; bitLength -= 12; tp = unchecked(tm[5] + masked) >> 20; bitLeft += 4; }
                }
                else
                {
                    if (masked >= tm[0]) { cur <<= 10; bitLength -= 10; tp = unchecked(tm[3] + masked) >> 22; bitLeft += 2; }
                    else { cur <<= 8; bitLength -= 8; tp = unchecked(tm[1] + masked) >> 24; }
                }
            }
            if (!was24) { uint nb = ByteAt(byteOffset); byteOffset += 1; cur = unchecked(cur + (nb << (int)bitLeft)); }
            if (bitLeft >= 8) { bitLeft -= 8; uint nb = ByteAt(byteOffset); byteOffset += 1; cur = unchecked(cur + (nb << (int)bitLeft)); }
            return tp;
        }

        public void DecodeAll()
        {
            foreach (var t in Tables) foreach (var s in t.Subs) foreach (var b in s.Blocks) foreach (var e in b.Entries)
                if (!e.Pseudo) e.Text = Decode(s.Start, e.Lo, e.Hi);
        }

        public void ExportText(string path)
        {
            using (var w = new StreamWriter(path, false, new UTF8Encoding(false)))
                foreach (var t in Tables) foreach (var s in t.Subs) foreach (var b in s.Blocks) foreach (var e in b.Entries)
                    if (!e.Pseudo) w.WriteLine(e.Id + "=" + (e.Text ?? "").Replace("\r", "[CR]").Replace("\n", "[LF]"));
        }

        // ================= ENCODER (new) =================
        // A code of L bits with value c selects tree node ((TreeMeta base >> (32-L)) + c) mod 2^L, valid when the
        // code's bits (plus any following bits) land inside that length's threshold range. Verified against the
        // decoder above by round-trip tests (see run scripts).
        Dictionary<string, KeyValuePair<uint, int>> codeByText;   // expansion text -> (code value, length)
        int maxExpansion;

        public int CodableCount { get { BuildCodes(); return codeByText.Count; } }

        string Expand(uint idx)
        {
            var units = new List<ushort>();
            Dfs(units, idx);
            var sb = new StringBuilder();
            foreach (var u in units) sb.Append((char)u);
            return sb.ToString();
        }

        void BuildCodes()
        {
            if (codeByText != null) return;
            codeByText = new Dictionary<string, KeyValuePair<uint, int>>();
            var tm = TreeMeta;
            // (length, lower threshold, upper threshold, base)
            var classes = new List<uint[]>();
            classes.Add(new uint[] { 8, 0, tm[0], tm[1] });
            classes.Add(new uint[] { 10, tm[0], tm[2], tm[3] });
            classes.Add(new uint[] { 12, tm[2], tm[4], tm[5] });
            classes.Add(new uint[] { 14, tm[4], tm[6], tm[7] });
            classes.Add(new uint[] { 16, tm[6], tm[8], tm[9] });
            foreach (var cl in classes)
            {
                int L = (int)cl[0], shift = 32 - L;
                ulong lower = cl[1], upper = cl[2];
                ulong junkMax = ((1UL << shift) - 1) & 0xFFFFFFE0UL;
                for (ulong c = 0; c < (1UL << L); c++)
                {
                    ulong lo = c << shift, hi = lo + junkMax;
                    if (lo < lower || hi >= upper) continue;          // must classify the same for any following bits
                    uint idx = (uint)((((ulong)cl[3] >> shift) + c) & ((1UL << L) - 1));
                    // check the decoder formula agrees for both extremes of following bits
                    uint i1 = unchecked(cl[3] + (uint)lo) >> shift, i2 = unchecked(cl[3] + (uint)hi) >> shift;
                    if (i1 != idx || i2 != idx) continue;
                    if (idx == 0 || TreeOffset + 4UL * idx + 4 > (ulong)D.Length) continue;
                    string text = Expand(idx);
                    KeyValuePair<uint, int> old;
                    if (!codeByText.TryGetValue(text, out old) || old.Value > L)
                        codeByText[text] = new KeyValuePair<uint, int>((uint)c, L);
                    if (text.Length > maxExpansion) maxExpansion = text.Length;
                }
            }
        }

        // shortest code sequence (dynamic programming over the text); returns list of (value, length)
        public List<KeyValuePair<uint, int>> Encode(string text)
        {
            BuildCodes();
            int n = text.Length;
            var best = new int[n + 1]; var from = new int[n + 1]; var code = new KeyValuePair<uint, int>[n + 1];
            for (int i = 1; i <= n; i++) best[i] = int.MaxValue;
            for (int i = 0; i < n; i++)
            {
                if (best[i] == int.MaxValue) continue;
                for (int k = 1; k <= maxExpansion && i + k <= n; k++)
                {
                    KeyValuePair<uint, int> cd;
                    if (codeByText.TryGetValue(text.Substring(i, k), out cd) && best[i] + cd.Value < best[i + k])
                    { best[i + k] = best[i] + cd.Value; from[i + k] = i; code[i + k] = cd; }
                }
            }
            if (n > 0 && best[n] == int.MaxValue) throw new Exception("text can't be encoded with this file's tree: " + text);
            var res = new List<KeyValuePair<uint, int>>();
            for (int i = n; i > 0; i = from[i]) res.Add(code[i]);
            res.Reverse();
            return res;
        }

        // ================= WRITER (new) =================
        class BitWriter
        {
            public List<byte> Bytes = new List<byte>(); int used = 8;
            public void Bit(int b) { if (used == 8) { Bytes.Add(0); used = 0; } if (b != 0) Bytes[Bytes.Count - 1] |= (byte)(0x80 >> used); used++; }
            public void Code(uint v, int len) { for (int i = len - 1; i >= 0; i--) Bit((int)((v >> i) & 1)); }
        }
        int BitAt(uint absBit) { return (D[absBit >> 3] >> (7 - (int)(absBit & 7))) & 1; }

        static void SizeCode(List<byte> o, uint bits)
        {
            if (bits == 0) { o.Add(0); return; }
            if (bits < 4 || (bits & 1) != 0) throw new Exception("bad bit length " + bits);
            uint v = (bits - 4) / 2;
            if (v <= 0xDB) o.Add((byte)v);
            else if (v <= 5339) { uint w = v + 56100; o.Add((byte)(w >> 8)); o.Add((byte)w); }
            else if (v <= 65535 + 5340) { uint w = v - 5340; o.Add(0xF0); o.Add((byte)(w >> 8)); o.Add((byte)w); }
            else throw new Exception("string too long");
        }

        byte[] RebuildSub(SubTable s, Dictionary<uint, string> edits)
        {
            var o = new List<byte>();
            uint idCount = s.MaxId + 1, nOff = (idCount - 1) >> 6;
            for (uint i = 0; i < nOff; i++) { o.Add(0); o.Add(0); }
            for (int bi = 0; bi < s.Blocks.Count; bi++)
            {
                var b = s.Blocks[bi];
                if (b.Empty) continue;               // offset stays 0
                if (bi >= 1)
                {
                    if (o.Count > 0xFFFF) throw new Exception("block offset overflow");
                    o[(bi - 1) * 2] = (byte)o.Count; o[(bi - 1) * 2 + 1] = (byte)(o.Count >> 8);
                }
                var bw = new BitWriter();
                // The original packer lets a string's last code run into the next string's first bits (11,718
                // cases, always within one block). So if a block contains an edit, re-encode EVERY string in that
                // block from its decoded text (my encoder never overlaps); other blocks are copied bit-for-bit.
                bool blockEdited = false;
                if (edits != null) foreach (var e in b.Entries) if (!e.Pseudo && edits.ContainsKey(e.Id)) blockEdited = true;
                foreach (var e in b.Entries)
                {
                    if (e.Pseudo) { o.Add((byte)(240 + e.Skip)); continue; }
                    string nt = null;
                    if (blockEdited && !edits.TryGetValue(e.Id, out nt))
                    {
                        if (e.Text == null) e.Text = Decode(s.Start, e.Lo, e.Hi);
                        nt = e.Text;
                    }
                    if (nt != null)
                    {
                        var codes = Encode(nt); uint bits = 0;
                        foreach (var c in codes) { bw.Code(c.Key, c.Value); bits += (uint)c.Value; }
                        SizeCode(o, bits);
                    }
                    else
                    {
                        for (uint k = e.Lo; k < e.Hi; k++) bw.Bit(BitAt(s.Start * 8 + k));
                        SizeCode(o, e.Hi - e.Lo);
                    }
                }
                o.AddRange(bw.Bytes);
            }
            return o.ToArray();
        }

        static void Meta(List<byte> o, SubTable s, uint size)
        {
            if (s.MaxId <= 0xFF && size <= 0x7FF && s.Delta <= 0xFFF)
            {
                uint whole = (s.MaxId << 23) | (size << 12) | s.Delta;
                ushort first = (ushort)(whole >> 16), second = (ushort)whole;
                o.Add((byte)first); o.Add((byte)(first >> 8)); o.Add((byte)second); o.Add((byte)(second >> 8));
                return;
            }
            if (s.MaxId > 0x3FFF || size > 0xFFFF) throw new Exception("subtable too big for meta");
            bool big = s.Delta > 0xFFFF;
            uint fl = 0x8000u | (big ? 0x4000u : 0u) | s.MaxId;
            ushort f = (ushort)fl, sec = (ushort)s.Delta;
            o.Add((byte)f); o.Add((byte)(f >> 8)); o.Add((byte)sec); o.Add((byte)(sec >> 8));
            o.Add((byte)size); o.Add((byte)(size >> 8));
            if (big) { ushort ex = (ushort)(s.Delta >> 16); o.Add((byte)ex); o.Add((byte)(ex >> 8)); }
        }

        bool SubHasEdit(SubTable s, Dictionary<uint, string> edits)
        {
            if (edits == null) return false;
            foreach (var b in s.Blocks) foreach (var e in b.Entries) if (!e.Pseudo && edits.ContainsKey(e.Id)) return true;
            return false;
        }

        // reencodeAll=false: untouched subtables (and their meta) are copied byte-for-byte.
        public byte[] Rebuild(Dictionary<uint, string> edits, bool reencodeAll)
        {
            var body = new List<byte>();
            uint dirEnd = 12 + 8u * TableCount;
            uint pos = dirEnd;
            var dir = new List<byte>();
            foreach (var t in Tables)
            {
                if ((pos & 1) != 0) { body.Add(0); pos++; }              // tables start on even offsets
                var metas = new List<byte>(); var datas = new List<byte>();
                foreach (var s in t.Subs)
                {
                    if (reencodeAll || SubHasEdit(s, edits))
                    {
                        var sub = RebuildSub(s, edits);
                        Meta(metas, s, (uint)sub.Length);
                        datas.AddRange(sub);
                    }
                    else
                    {
                        for (uint i = 0; i < s.MetaBytes; i++) metas.Add(D[s.MetaPos + i]);
                        for (uint i = 0; i < s.Size; i++) datas.Add(D[s.Start + i]);
                    }
                }
                if (pos >= (1u << 28)) throw new Exception("table offset overflow");
                uint ol = (pos << 4) | (uint)t.Subs.Count;
                dir.AddRange(BitConverter.GetBytes(t.FirstId)); dir.AddRange(BitConverter.GetBytes(ol));
                body.AddRange(metas); body.AddRange(datas);
                pos += (uint)(metas.Count + datas.Count);
            }
            while ((pos & 3) != 0) { body.Add(0); pos++; }
            uint newTreeOffset = pos + (TreeOffset - TreeMetaOffset);
            var o = new List<byte>();
            o.AddRange(BitConverter.GetBytes((ushort)Magic)); o.AddRange(BitConverter.GetBytes((ushort)Version));
            o.AddRange(BitConverter.GetBytes((ushort)Language)); o.AddRange(BitConverter.GetBytes(TableCount));
            o.AddRange(BitConverter.GetBytes(newTreeOffset));
            o.AddRange(dir); o.AddRange(body);
            for (uint i = TreeMetaOffset; i < D.Length; i++) o.Add(D[i]);
            return o.ToArray();
        }

        public Dictionary<uint, string> AllTexts()
        {
            var r = new Dictionary<uint, string>();
            foreach (var t in Tables) foreach (var s in t.Subs) foreach (var b in s.Blocks) foreach (var e in b.Entries)
                if (!e.Pseudo) r[e.Id] = e.Text;
            return r;
        }

        // layout report: gaps / padding the writer must reproduce
        public string LayoutReport()
        {
            var sb = new StringBuilder();
            sb.AppendLine(string.Format("magic={0:X4} ver={1} lang={2} tables={3} treeOffset=0x{4:X} treeMetaOffset=0x{5:X} treeMetaLen={6} nodes={7} fileLen=0x{8:X}",
                Magic, Version, Language, TableCount, TreeOffset, TreeMetaOffset, TreeMeta.Length, NodesCount, D.Length));
            sb.Append("treeMeta: "); foreach (var v in TreeMeta) sb.Append(v.ToString("X8") + " "); sb.AppendLine();
            uint dirEnd = 12 + 8u * TableCount;
            uint expect = dirEnd;
            int strings = 0, pseudos = 0, emptyBlocks = 0, blocks = 0; long gapTotal = 0; int gaps = 0;
            var padHist = new SortedDictionary<long, int>();
            var metaForms = new SortedDictionary<int, int>();
            foreach (var t in Tables)
            {
                if (t.Offset != expect) { gaps++; gapTotal += (long)t.Offset - expect; if (gaps <= 5) sb.AppendLine(string.Format("table gap: expected 0x{0:X} got 0x{1:X}", expect, t.Offset)); }
                foreach (var s in t.Subs)
                {
                    metaForms[s.MetaBytes] = (metaForms.ContainsKey(s.MetaBytes) ? metaForms[s.MetaBytes] : 0) + 1;
                    uint subEnd = s.Start + s.Size;
                    for (int i = 0; i < s.Blocks.Count; i++)
                    {
                        var b = s.Blocks[i];
                        if (b.Empty) { emptyBlocks++; continue; }
                        blocks++;
                        foreach (var e in b.Entries) { if (e.Pseudo) pseudos++; else strings++; }
                        // next non-empty block start, or subtable end
                        uint next = subEnd;
                        for (int j = i + 1; j < s.Blocks.Count; j++) if (!s.Blocks[j].Empty) { next = s.Blocks[j].CodesStart; break; }
                        long pad = (long)next - b.BitsEnd;
                        padHist[pad] = (padHist.ContainsKey(pad) ? padHist[pad] : 0) + 1;
                    }
                }
                expect = t.DataEnd;
            }
            sb.AppendLine(string.Format("strings={0} pseudo={1} blocks={2} emptyBlocks={3} tableGaps={4} (bytes {5})", strings, pseudos, blocks, emptyBlocks, gaps, gapTotal));
            sb.Append("meta forms (bytes:count): "); foreach (var kv in metaForms) sb.Append(kv.Key + ":" + kv.Value + " "); sb.AppendLine();
            sb.Append("block trailing padding (bytes:count): "); foreach (var kv in padHist) sb.Append(kv.Key + ":" + kv.Value + " "); sb.AppendLine();
            sb.AppendLine(string.Format("tables end 0x{0:X}, align pad to treeMeta {1}", expect, TreeMetaOffset - expect));
            return sb.ToString();
        }
    }
}
