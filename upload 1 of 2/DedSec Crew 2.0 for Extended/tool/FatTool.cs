// Watch Dogs 2 patch archive (.fat index + .dat data), FAT5 version 11 - reader/writer for UNCOMPRESSED entries.
// Layout (as documented in Gibbed.Disrupt, zlib license - BigFileV5.cs / EntrySerializerV11.cs):
//   u32 'FAT5', s32 version 11, u32 flags (platform / compression version / name-hash version), u64 archive hash,
//   u32 dependency count (0), u32 entry count, entries x 20 bytes:
//     u64 name hash
//     u32 b: compressed size (30 bits) | low 2 bits of the offset << 30
//     u32 c: offset >> 2
//     u32 d: uncompressed size << 2 | compression scheme (2 bits); 0 = stored as is
using System;
using System.Collections.Generic;
using System.IO;

namespace DedSecMerge
{
    public class FatEntry
    {
        public ulong Hash;
        public long Offset;
        public int Size;              // bytes in the .dat (compressed size field)
        public int UncompressedSize;  // 0 when stored as is
        public int Scheme;
    }

    public class FatFile
    {
        public int Version;
        public uint Flags;
        public ulong ArchiveHash;
        public List<FatEntry> Entries = new List<FatEntry>();

        public static FatFile Load(string fatPath)
        {
            byte[] b = File.ReadAllBytes(fatPath);
            if (b.Length < 28 || BitConverter.ToUInt32(b, 0) != 0x46415435) throw new Exception("not a FAT5 file: " + fatPath);
            var f = new FatFile();
            f.Version = BitConverter.ToInt32(b, 4);
            if (f.Version != 11) throw new Exception("unsupported .fat version " + f.Version);
            f.Flags = BitConverter.ToUInt32(b, 8);
            f.ArchiveHash = BitConverter.ToUInt64(b, 12);
            if (BitConverter.ToUInt32(b, 20) != 0) throw new Exception(".fat has dependencies (not supported)");
            uint n = BitConverter.ToUInt32(b, 24);
            if (28 + (long)n * 20 > b.Length) throw new Exception(".fat is cut short");
            for (int i = 0; i < n; i++)
            {
                int o = 28 + i * 20;
                uint bb = BitConverter.ToUInt32(b, o + 8), cc = BitConverter.ToUInt32(b, o + 12), dd = BitConverter.ToUInt32(b, o + 16);
                f.Entries.Add(new FatEntry
                {
                    Hash = BitConverter.ToUInt64(b, o),
                    Size = (int)(bb & 0x3FFFFFFF),
                    Offset = ((long)cc << 2) | ((bb >> 30) & 3),
                    UncompressedSize = (int)((dd >> 2) & 0x3FFFFFFF),
                    Scheme = (int)(dd & 3)
                });
            }
            return f;
        }

        public FatEntry Find(ulong hash)
        {
            FatEntry found = null;
            foreach (var e in Entries) if (e.Hash == hash) { if (found != null) throw new Exception("hash listed twice: " + hash.ToString("X16")); found = e; }
            return found;
        }

        public static byte[] Read(string datPath, FatEntry e)
        {
            if (e.Scheme != 0 || e.UncompressedSize != 0) throw new Exception("entry " + e.Hash.ToString("X16") + " is compressed (not supported)");
            using (var s = new FileStream(datPath, FileMode.Open, FileAccess.Read, FileShare.Read))
            {
                if (e.Offset + e.Size > s.Length) throw new Exception("entry " + e.Hash.ToString("X16") + " points past the end of the .dat");
                s.Position = e.Offset;
                var buf = new byte[e.Size];
                int got = 0;
                while (got < buf.Length) { int r = s.Read(buf, got, buf.Length - got); if (r <= 0) throw new Exception("short read"); got += r; }
                return buf;
            }
        }

        // writes stored (uncompressed) entries in the given order, back to back - the same layout WD2Pack produces
        public static void Write(string fatPath, string datPath, IList<KeyValuePair<ulong, string>> files)
        {
            var rows = new List<FatEntry>();
            using (var dat = new FileStream(datPath, FileMode.Create, FileAccess.Write))
            {
                foreach (var kv in files)
                {
                    long off = dat.Position;
                    using (var src = File.OpenRead(kv.Value)) src.CopyTo(dat);
                    long size = dat.Position - off;
                    if (size > 0x3FFFFFFF) throw new Exception("file too big for a stored entry: " + kv.Value);
                    if (off >> 2 > uint.MaxValue) throw new Exception(".dat too big");
                    rows.Add(new FatEntry { Hash = kv.Key, Offset = off, Size = (int)size });
                }
            }
            WriteFat(fatPath, 0u, ulong.MaxValue, rows);
        }

        // copies every entry of a source archive in its own order, swapping in the file from disk where the hash matches,
        // then appends the files the source doesn't have; flags and archive hash are kept from the source
        public static void WriteMerged(FatFile src, string srcDat, IDictionary<ulong, string> files, string fatPath, string datPath)
        {
            var rows = new List<FatEntry>();
            var used = new HashSet<ulong>();
            using (var inp = new FileStream(srcDat, FileMode.Open, FileAccess.Read, FileShare.Read))
            using (var dat = new FileStream(datPath, FileMode.Create, FileAccess.Write))
            {
                var buf = new byte[1 << 20];
                foreach (var e in src.Entries)
                {
                    long off = dat.Position;
                    string p;
                    if (files.TryGetValue(e.Hash, out p))
                    {
                        if (!used.Add(e.Hash)) throw new Exception("hash listed twice: " + e.Hash.ToString("X16"));
                        using (var f = File.OpenRead(p)) f.CopyTo(dat);
                        long size = dat.Position - off;
                        if (size > 0x3FFFFFFF) throw new Exception("file too big for a stored entry: " + p);
                        rows.Add(new FatEntry { Hash = e.Hash, Offset = off, Size = (int)size });
                    }
                    else
                    {
                        if (e.Offset + e.Size > inp.Length) throw new Exception("entry " + e.Hash.ToString("X16") + " points past the end of the .dat");
                        inp.Position = e.Offset;
                        long left = e.Size;
                        while (left > 0)
                        {
                            int r = inp.Read(buf, 0, (int)Math.Min(buf.Length, left));
                            if (r <= 0) throw new Exception("short read");
                            dat.Write(buf, 0, r);
                            left -= r;
                        }
                        rows.Add(new FatEntry { Hash = e.Hash, Offset = off, Size = e.Size, UncompressedSize = e.UncompressedSize, Scheme = e.Scheme });
                    }
                    if (off >> 2 > uint.MaxValue) throw new Exception(".dat too big");
                }
                var extra = new List<ulong>();
                foreach (var h in files.Keys) if (!used.Contains(h)) extra.Add(h);
                extra.Sort();   // fixed order -> the same result on every PC
                foreach (var h in extra)
                {
                    long off = dat.Position;
                    using (var f = File.OpenRead(files[h])) f.CopyTo(dat);
                    long size = dat.Position - off;
                    if (size > 0x3FFFFFFF) throw new Exception("file too big for a stored entry: " + files[h]);
                    if (off >> 2 > uint.MaxValue) throw new Exception(".dat too big");
                    rows.Add(new FatEntry { Hash = h, Offset = off, Size = (int)size });
                }
            }
            WriteFat(fatPath, src.Flags, src.ArchiveHash, rows);
        }

        static void WriteFat(string fatPath, uint flags, ulong archiveHash, List<FatEntry> rows)
        {
            using (var fs = new FileStream(fatPath, FileMode.Create, FileAccess.Write))
            using (var w = new BinaryWriter(fs))
            {
                w.Write(0x46415435u); w.Write(11); w.Write(flags); w.Write(archiveHash); w.Write(0u); w.Write((uint)rows.Count);
                foreach (var r in rows)
                {
                    w.Write(r.Hash);
                    w.Write((uint)(r.Size & 0x3FFFFFFF) | (uint)((r.Offset & 3) << 30));
                    w.Write((uint)(r.Offset >> 2));
                    w.Write((uint)((r.UncompressedSize & 0x3FFFFFFF) << 2) | (uint)(r.Scheme & 3));
                }
            }
        }
    }
}
