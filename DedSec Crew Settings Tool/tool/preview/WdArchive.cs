// Read-only access to WD2 archives (.fat/.dat, FAT5 v11): find a file by its path and unpack it.
// Names: FNV-1 64 of the lower-case path, top 3 bits set to 101 (checked on 2 known files).
// Scheme 2 = compressed; this tries LZ4 block format (checked against an already-unpacked copy).
using System;
using System.Collections.Generic;
using System.IO;

public static class WdArchive
{
    public static ulong NameHash(string path)
    {
        ulong h = 0xcbf29ce484222325UL;
        foreach (char c in path.ToLowerInvariant()) { h *= 0x100000001b3UL; h ^= (byte)c; }
        return (h & 0x1FFFFFFFFFFFFFFFUL) | 0xA000000000000000UL;
    }

    public class Entry { public ulong Hash; public long Offset; public int Size; public int Unpacked; public int Scheme; public string Dat; }

    public static Dictionary<ulong, Entry> Index(IEnumerable<string> fats)
    {
        var d = new Dictionary<ulong, Entry>();
        foreach (var fat in fats)
        {
            var b = File.ReadAllBytes(fat);
            if (BitConverter.ToUInt32(b, 0) != 0x46415435 || BitConverter.ToInt32(b, 4) != 11) continue;
            int n = BitConverter.ToInt32(b, 24);
            string dat = Path.ChangeExtension(fat, ".dat");
            for (int i = 0; i < n; i++)
            {
                int o = 28 + i * 20;
                ulong hash = BitConverter.ToUInt64(b, o);
                uint bb = BitConverter.ToUInt32(b, o + 8), cc = BitConverter.ToUInt32(b, o + 12), dd = BitConverter.ToUInt32(b, o + 16);
                var e = new Entry { Hash = hash, Size = (int)(bb & 0x3FFFFFFF), Offset = ((long)cc << 2) | (bb >> 30), Unpacked = (int)(dd >> 2), Scheme = (int)(dd & 3), Dat = dat };
                if (!d.ContainsKey(hash)) d[hash] = e;   // first archive listed wins
            }
        }
        return d;
    }

    public static byte[] ReadRaw(Entry e)
    {
        using (var s = new FileStream(e.Dat, FileMode.Open, FileAccess.Read, FileShare.Read))
        {
            s.Position = e.Offset;
            var buf = new byte[e.Size];
            int got = 0;
            while (got < buf.Length) { int r = s.Read(buf, got, buf.Length - got); if (r <= 0) throw new Exception("short read"); got += r; }
            return buf;
        }
    }

    public static byte[] Read(Entry e)
    {
        var raw = ReadRaw(e);
        if (e.Scheme == 0) return raw;
        return Lz4Block(raw, e.Unpacked);
    }

    // WD2 "scheme 2": a variable-length number we don't need, then LZ4 sequences; the final literals come without a token, so once
    // the bytes left to read equal the bytes left to write, the rest is copied as is.
    public static byte[] Lz4Block(byte[] src, int outSize)
    {
        var dst = new byte[outSize];
        int ip = 0, op = 0;
        while ((src[ip] & 0x80) != 0) ip++;   // header: a variable-length number (7 bits per byte)
        ip++;
        while (ip < src.Length)
        {
            // the last raw run: sometimes with its token (and one length byte) still in front, never decoded
            int extra = (src.Length - ip) - (outSize - op);
            if (extra >= 0 && extra <= 2) { Buffer.BlockCopy(src, ip + extra, dst, op, outSize - op); op = outSize; break; }
            int token = src[ip++];
            int lit = token >> 4;
            if (lit == 15) { int x; do { x = src[ip++]; lit += x; } while (x == 255); }
            Buffer.BlockCopy(src, ip, dst, op, lit); ip += lit; op += lit;
            if (ip >= src.Length) break;
            int off = src[ip] | (src[ip + 1] << 8); ip += 2;
            if (off >= 0xE000) off += src[ip++] << 13;   // long jump: one more byte, worth 8,192 each (found on a 160 KB file)
            int len = token & 15;
            if (len == 15) { int x; do { x = src[ip++]; len += x; } while (x == 255); }
            len += 4;
            int from = op - off;
            if (off == 0 || from < 0) throw new Exception("bad LZ4 offset");
            for (int k = 0; k < len; k++) dst[op++] = dst[from + k];
        }
        if (op != outSize) throw new Exception("LZ4: got " + op + " bytes, expected " + outSize);
        return dst;
    }
}
