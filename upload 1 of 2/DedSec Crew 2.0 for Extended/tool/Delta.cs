// Binary patch "recipe": turns one exact source file into one exact target file.
// The recipe holds only COPY (offset + length in the source) and ADD (new bytes) steps, so it carries no source content.
// Layout: "DSCD", u32 version 1, u64 source length, 32-byte source SHA-256, u64 target length, 32-byte target SHA-256,
//   steps: u8 1 COPY (s64 source offset, s32 length) | u8 2 ADD (s32 length, bytes) | u8 0 end.
using System;
using System.Collections.Generic;
using System.IO;
using System.Security.Cryptography;

namespace DedSecMerge
{
    public class DeltaStats
    {
        public long Copied, Added;
        public int CopySteps, AddSteps;
        public List<long[]> AddRuns = new List<long[]>();   // { target offset, length } of every ADD step
    }

    public static class Delta
    {
        const int B = 16;                 // block size for matching
        const int MinCopy = 24;           // shorter matches are cheaper as ADD
        const ulong P = 1099511628211UL;  // rolling-hash multiplier

        static byte[] Sha(byte[] b) { using (var s = SHA256.Create()) return s.ComputeHash(b); }

        static ulong BlockHash(byte[] a, int o)
        {
            ulong h = 0;
            for (int i = 0; i < B; i++) h = unchecked(h * P + a[o + i]);
            return h;
        }

        public static byte[] Make(byte[] src, byte[] tgt, DeltaStats st)
        {
            // index the source at every B-th position: any match of B*2-1 bytes or more is sure to be found
            var idx = new Dictionary<ulong, int>();
            for (int o = 0; o + B <= src.Length; o += B)
            {
                ulong h = BlockHash(src, o);
                if (!idx.ContainsKey(h)) idx[h] = o;
            }
            ulong top = 1;
            for (int i = 0; i < B - 1; i++) top = unchecked(top * P);

            var ms = new MemoryStream();
            var w = new BinaryWriter(ms);
            w.Write(0x44435344u); w.Write(1u);
            w.Write((ulong)src.Length); w.Write(Sha(src));
            w.Write((ulong)tgt.Length); w.Write(Sha(tgt));

            int addStart = 0;   // start of target bytes not yet covered by a step
            int t = 0;
            ulong rh = tgt.Length >= B ? BlockHash(tgt, 0) : 0;
            while (t + B <= tgt.Length)
            {
                int s;
                int len = 0, back = 0;
                if (idx.TryGetValue(rh, out s))
                {
                    while (s + len < src.Length && t + len < tgt.Length && src[s + len] == tgt[t + len]) len++;
                    if (len >= B)
                        while (t - back > addStart && s - back > 0 && src[s - back - 1] == tgt[t - back - 1]) back++;
                }
                if (len >= B && len + back >= MinCopy)
                {
                    int cs = s - back, ct = t - back, cl = len + back;
                    if (ct > addStart) WriteAdd(w, tgt, addStart, ct - addStart, st);
                    w.Write((byte)1); w.Write((long)cs); w.Write(cl);
                    st.Copied += cl; st.CopySteps++;
                    t = ct + cl;
                    addStart = t;
                    if (t + B <= tgt.Length) rh = BlockHash(tgt, t);
                    continue;
                }
                if (t + B < tgt.Length) rh = unchecked((rh - tgt[t] * top) * P + tgt[t + B]);
                t++;
            }
            if (tgt.Length > addStart) WriteAdd(w, tgt, addStart, tgt.Length - addStart, st);
            w.Write((byte)0);
            w.Flush();
            return ms.ToArray();
        }

        static void WriteAdd(BinaryWriter w, byte[] tgt, int o, int n, DeltaStats st)
        {
            w.Write((byte)2); w.Write(n); w.Write(tgt, o, n);
            st.Added += n; st.AddSteps++;
            st.AddRuns.Add(new long[] { o, n });
        }

        // throws unless the source is the exact expected file and the result is the exact expected target
        public static byte[] Apply(byte[] src, byte[] delta)
        {
            var r = new BinaryReader(new MemoryStream(delta));
            if (r.ReadUInt32() != 0x44435344u || r.ReadUInt32() != 1u) throw new Exception("not a DedSec Crew patch recipe");
            long srcLen = (long)r.ReadUInt64(); byte[] srcSha = r.ReadBytes(32);
            long tgtLen = (long)r.ReadUInt64(); byte[] tgtSha = r.ReadBytes(32);
            if (src.Length != srcLen || !Same(Sha(src), srcSha)) throw new Exception("source file is not the expected version");
            var o = new byte[tgtLen];
            long p = 0;
            while (true)
            {
                byte op = r.ReadByte();
                if (op == 0) break;
                if (op == 1)
                {
                    long so = r.ReadInt64(); int n = r.ReadInt32();
                    if (so < 0 || n < 0 || so + n > src.Length || p + n > tgtLen) throw new Exception("bad COPY step");
                    Buffer.BlockCopy(src, (int)so, o, (int)p, n); p += n;
                }
                else if (op == 2)
                {
                    int n = r.ReadInt32();
                    if (n < 0 || p + n > tgtLen) throw new Exception("bad ADD step");
                    byte[] b = r.ReadBytes(n);
                    if (b.Length != n) throw new Exception("recipe is cut short");
                    Buffer.BlockCopy(b, 0, o, (int)p, n); p += n;
                }
                else throw new Exception("bad step " + op);
            }
            if (p != tgtLen || !Same(Sha(o), tgtSha)) throw new Exception("result does not match the expected file");
            return o;
        }

        static bool Same(byte[] a, byte[] b)
        {
            if (a.Length != b.Length) return false;
            for (int i = 0; i < a.Length; i++) if (a[i] != b[i]) return false;
            return true;
        }
    }
}
