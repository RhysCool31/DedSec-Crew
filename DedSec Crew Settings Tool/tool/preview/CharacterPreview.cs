// Coloured preview of a whole outfit, straight from the player's own game files (read-only).
// part = (model path, colour-variant .model path or null). Per piece: material by the index in its mesh-table
// entry; the variant's materials replace the model's own by slot name. Material kinds:
//   cloth: mask (_m) black/red/green/blue -> colours 1-4 (linear), times a pattern texture (_c) if it has one
//   anything else: its colour texture (_c), grey if none. Pixels that are transparent in DXT1 are skipped.
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Imaging;
using System.Text;
using System.Text.RegularExpressions;

public class CharacterPreview
{
    readonly Dictionary<ulong, WdArchive.Entry> idx;
    readonly Dictionary<string, Tex> texCache = new Dictionary<string, Tex>();
    public List<string> Log = new List<string>();
    static readonly uint[] ClothColours = { 0x0E44F777, 0x974DA6CD, 0xE04A965B, 0x7E2E03F8 };

    public class Tex { public int[] Px; public int W, H; }
    class Batch { public List<float[]> P = new List<float[]>(); public List<float[]> UV = new List<float[]>(); public List<int[]> T = new List<int[]>(); public Tex Tex; public byte[] Raw; public int Stride;
                  public string Geo; public long Bone = -1; public float[] AnchorScale; }

    // the body under the clothes: the game switches off covered body sections (arm01-05, leg01-06, fee01-06, tor01-06 in
    // body_*_full; how a garment picks them is not known yet). The preview instead draws the bare body this much further
    // from the camera, so clothes modelled tight on the skin always win (metres). 1 cm was too little (chests poke ~3 cm
    // through tops); 5 cm checked front + angled on 4 outfits with no skin wrongly hidden.
    public static double BodyDepthBias = 0.05;

    const long HeadBone = 130111906;   // CRC32("Head")

    // a part attached to a bone (BoneAnchor in the outfit): remember which bone and the fit scale for FitAnchors
    public void AddPart(string geoPath, string modelPath, List<object> batches, long bone, float sx, float sy, float sz)
    {
        int first = batches.Count;
        AddPart(geoPath, modelPath, batches);
        for (int i = first; i < batches.Count; i++) { var b = (Batch)batches[i]; b.Bone = bone; b.AnchorScale = new[] { sx, sy, sz }; }
    }

    // the head shape a part was built on, from its folder: overweight / female / male; "unisex" and others = the men's head
    static string RefHead(string geo)
    {
        string g = geo.ToLowerInvariant();
        if (g.Contains("\\female_overweight\\")) return @"graphics\characters\wd2\body_parts\female_overweight\heads\body_fo_head.xbg";
        if (g.Contains("\\male_overweight\\")) return @"graphics\characters\wd2\body_parts\male_overweight\heads\body_mo_head.xbg";
        if (g.Contains("\\female\\")) return @"graphics\characters\wd2\body_parts\female\heads\body_f_head.xbg";
        return @"graphics\characters\wd2\body_parts\male\heads\body_m_head.xbg";
    }

    readonly Dictionary<string, float[]> headCentres = new Dictionary<string, float[]>();
    float[] HeadCentre(string headGeo)
    {
        float[] c;
        if (headCentres.TryGetValue(headGeo, out c)) return c;
        var tmp = new List<object>();
        bool v = Verbose; Verbose = false;
        AddPart(headGeo, null, tmp);
        Verbose = v;
        float[] mn = { 1e9f, 1e9f, 1e9f }, mx = { -1e9f, -1e9f, -1e9f };
        foreach (Batch b in tmp) foreach (var p in b.P) for (int k = 0; k < 3; k++) { mn[k] = Math.Min(mn[k], p[k]); mx[k] = Math.Max(mx[k], p[k]); }
        c = tmp.Count == 0 ? null : new[] { (mn[0] + mx[0]) / 2, (mn[1] + mx[1]) / 2, (mn[2] + mx[2]) / 2 };
        headCentres[headGeo] = c;
        return c;
    }

    // moves bone-attached parts onto the wearer: a part is built on its folder's head (RefHead); the game hangs it on the
    // wearer's bone instead. Head bone: shift by (wearer's head - reference head), then the outfit's fit scale around the
    // wearer's head. Other bones (e.g. Spine2, ties): height scaled by the two heads' height ratio, fit scale around the
    // part itself. The outfit's small bone-space nudge (vectorTranslation, a few cm) is skipped: the bone's axes are unknown.
    public void FitAnchors(List<object> batches, string wearerHeadGeo)
    {
        if (wearerHeadGeo == null) return;
        var wc = HeadCentre(wearerHeadGeo);
        if (wc == null) return;
        foreach (Batch b in batches)
        {
            if (b.Bone == -1 || b.AnchorScale == null || b.Geo == null) continue;
            var rc = HeadCentre(RefHead(b.Geo));
            if (rc == null) continue;
            var s = b.AnchorScale;
            if (b.Bone == HeadBone)
            {
                foreach (var p in b.P) for (int k = 0; k < 3; k++) p[k] = wc[k] + (p[k] - rc[k]) * s[k];
            }
            else
            {
                float[] mn = { 1e9f, 1e9f, 1e9f }, mx = { -1e9f, -1e9f, -1e9f };
                foreach (var p in b.P) for (int k = 0; k < 3; k++) { mn[k] = Math.Min(mn[k], p[k]); mx[k] = Math.Max(mx[k], p[k]); }
                float cz = (mn[2] + mx[2]) / 2, ratio = rc[2] != 0 ? wc[2] / rc[2] : 1;
                float[] pc = { (mn[0] + mx[0]) / 2, (mn[1] + mx[1]) / 2, cz };
                float dz = cz * ratio - cz;
                foreach (var p in b.P) { for (int k = 0; k < 3; k++) p[k] = pc[k] + (p[k] - pc[k]) * s[k]; p[2] += dz; }
            }
            if (Verbose) Log.Add(string.Format("fit {0}: bone {1}, built on {2}, worn on {3}", System.IO.Path.GetFileName(b.Geo), b.Bone, System.IO.Path.GetFileName(RefHead(b.Geo)), System.IO.Path.GetFileName(wearerHeadGeo)));
        }
    }

    static float Half(int h)
    {
        int s = (h >> 15) & 1, e = (h >> 10) & 31, f = h & 1023;
        double v = e == 0 ? f / 1024.0 * Math.Pow(2, -14) : e == 31 ? double.NaN : (1 + f / 1024.0) * Math.Pow(2, e - 15);
        return (float)(s == 1 ? -v : v);
    }

    // debugging: for each 2-byte place in a batch's points, read as a (u, v) pair three ways (unsigned / 65536, signed / 32768,
    // half float) and report the value range and how far apart the two ends of a triangle edge are on average
    // (true texture positions: small steps, few jumps)
    public List<string> AnalyzeOffsets(List<object> batches, int which)
    {
        var bt = (Batch)batches[which];
        var o = new List<string>();
        if (bt.Raw == null) { o.Add("no raw data (run with Verbose)"); return o; }
        int n = bt.Raw.Length / bt.Stride;
        for (int off = 0; off + 4 <= bt.Stride; off += 2)
            for (int kind = 0; kind < 3; kind++)
            {
                Func<int, int, double> rd = (pt, k) =>
                {
                    int raw = BitConverter.ToUInt16(bt.Raw, pt * bt.Stride + off + 2 * k);
                    if (kind == 0) return raw / 65536.0;
                    if (kind == 1) return (short)raw / 32768.0;
                    return Half(raw);
                };
                double umin = 1e9, umax = -1e9, vmin = 1e9, vmax = -1e9; bool bad = false;
                for (int p = 0; p < n; p++) { double u = rd(p, 0), v = rd(p, 1); if (double.IsNaN(u) || double.IsNaN(v) || Math.Abs(u) > 100 || Math.Abs(v) > 100) { bad = true; break; } umin = Math.Min(umin, u); umax = Math.Max(umax, u); vmin = Math.Min(vmin, v); vmax = Math.Max(vmax, v); }
                if (bad) continue;
                double sum = 0; int edges = 0, jumps = 0;
                foreach (var t in bt.T) for (int k = 0; k < 3; k++)
                {
                    int a = t[k], b = t[(k + 1) % 3];
                    double d = Math.Abs(rd(a, 0) - rd(b, 0)) + Math.Abs(rd(a, 1) - rd(b, 1));
                    sum += d; edges++; if (d > 0.25) jumps++;
                }
                double spread = Math.Max(1e-9, (umax - umin) + (vmax - vmin));
                o.Add(string.Format("off {0,2} {1,-8} u {2,8:0.000}..{3,8:0.000}  v {4,8:0.000}..{5,8:0.000}  edge step {6:0.0000} ({7:0.0}% of spread), jumps {8:0.0}%",
                    off, kind == 0 ? "u16" : kind == 1 ? "s16" : "half", umin, umax, vmin, vmax, sum / edges, 100 * sum / edges / spread, 100.0 * jumps / edges));
            }
        return o;
    }

    public CharacterPreview(Dictionary<ulong, WdArchive.Entry> index) { idx = index; }

    // debugging: DebugUV = colour each pixel by its texture position (red = u, green = v, blue = batch number x 16);
    // Verbose = log each batch's material and colour texture
    public static bool DebugUV, Verbose;
    // decoded textures are kept for speed; the settings window empties the store now and then so memory stays small
    public void TrimCache(int max) { if (texCache.Count > max) texCache.Clear(); }
    // texture position (CONFIRMED 2026-11-14 on heads, eyes, cap, 10 clothing pieces): signed 16-bit x scale (header float
    // @48) + bias (header float @44: 0.5 for most parts, 0 for bodies, 1 seen once). UVRule 0 = the old, WRONG readings
    // (unsigned for 36-byte points, signed + 0.5 for SignedStrides), kept only so work\models\uvcompare.ps1 can show both.
    public static int UVRule = 1;
    public static int[] SignedStrides = { 40, 32 };
    public Tex DebugMaterialTexture(string matPath) { return MaterialTexture(matPath); }

    // debugging: batch `which`'s texture with its triangles drawn on top (texture space). Triangles that jump across the
    // texture edge (wrap) are drawn in red, the rest in yellow.
    public Bitmap UVSheet(List<object> batches, int which, int size)
    {
        var bt = (Batch)batches[which];
        var bmp = new Bitmap(size, size, PixelFormat.Format32bppRgb);
        using (var g = Graphics.FromImage(bmp))
        {
            g.Clear(Color.FromArgb(40, 40, 40));
            if (bt.Tex != null)
                for (int y = 0; y < size; y++) for (int x = 0; x < size; x++)
                    bmp.SetPixel(x, y, Color.FromArgb(bt.Tex.Px[(y * bt.Tex.H / size) * bt.Tex.W + x * bt.Tex.W / size] | unchecked((int)0xFF000000)));
            var ok = new Pen(Color.FromArgb(150, 255, 230, 0), 1); var wrap = new Pen(Color.FromArgb(220, 255, 0, 0), 1);
            foreach (var t in bt.T)
            {
                var pts = new PointF[3]; double umin = 9, umax = -9, vmin = 9, vmax = -9;
                for (int k = 0; k < 3; k++)
                {
                    double u = bt.UV[t[k]][0], v = bt.UV[t[k]][1];
                    umin = Math.Min(umin, u); umax = Math.Max(umax, u); vmin = Math.Min(vmin, v); vmax = Math.Max(vmax, v);
                    pts[k] = new PointF((float)((u - Math.Floor(u)) * size), (float)((v - Math.Floor(v)) * size));
                }
                bool wraps = umax - umin > 0.5 || vmax - vmin > 0.5;
                if (!wraps) g.DrawPolygon(ok, pts);
                else { var c = new PointF[3]; for (int k = 0; k < 3; k++) c[k] = pts[k]; g.DrawPolygon(wrap, c); }
            }
        }
        return bmp;
    }

    byte[] Get(string path)
    {
        WdArchive.Entry e;
        if (!idx.TryGetValue(WdArchive.NameHash(path), out e)) return null;
        try { return WdArchive.Read(e); } catch { return null; }
    }

    Tex LoadTex(string path, bool keepAlpha)
    {
        string key = path + (keepAlpha ? "|a" : "");
        Tex t;
        if (texCache.TryGetValue(key, out t)) return t;
        byte[] b = Get(path.Replace(".xbt", "_high.xbt")) ?? Get(path.Replace(".xbt", "_med.xbt")) ?? Get(path);
        t = null;
        if (b != null)
        {
            try
            {
                int w, h; string fc;
                var px = XbtTexture.Decode(b, out w, out h, out fc);
                t = new Tex { Px = px, W = w, H = h };
            }
            catch (Exception ex) { Log.Add("texture " + path + ": " + ex.Message); }
        }
        texCache[key] = t;
        return t;
    }

    static List<string> MaterialPaths(string s)
    {
        var o = new List<string>();
        foreach (Match m in Regex.Matches(s, @"graphics\\_materials\\[\w\-]+\.material\.bin")) o.Add(m.Value);
        return o;
    }

    // slot names the model lists after its materials' shader names (e.g. "wd2cloth wd2cloth tshirt jacket01")
    static List<string> SlotNames(string head, int count)
    {
        var words = new List<string>();
        foreach (Match m in Regex.Matches(head, @"(?<=[\x00-\x1F])([a-z][\w]{1,30})(?=\x00)")) words.Add(m.Value);
        int first = words.FindIndex(x => !x.StartsWith("wd2"));
        var o = new List<string>();
        if (first < 0) return o;
        for (int i = first; i < words.Count && o.Count < count; i++) o.Add(words[i]);
        return o;
    }

    Tex MaterialTexture(string matPath)
    {
        byte[] b = Get(matPath);
        if (b == null) { Log.Add("material not found: " + matPath); return null; }
        string s = Encoding.ASCII.GetString(b);
        string shader = Regex.Match(s, @"WD2\w+").Value;
        var tex = new List<string>();
        foreach (Match m in Regex.Matches(s, @"graphics\\[\w\\\-]+\.xbt")) tex.Add(m.Value);
        string colourTex = tex.Find(x => Regex.IsMatch(x, @"_c\d*\.xbt$"));   // e.g. body_m_head_c03.xbt
        string maskTex = tex.Find(x => x.EndsWith("_m.xbt"));
        bool motif = colourTex != null && colourTex.IndexOf(@"\motifs\", StringComparison.OrdinalIgnoreCase) >= 0;
        if (shader == "WD2Cloth" && (maskTex != null || motif))
        {
            // (some garments have no colour mask, only a pattern - e.g. a 580s vest with moti_animal01: the whole
            // garment is then colour 1 with the pattern on top; shown raw it came out rainbow-coloured)
            var cols = new float[4][];
            for (int k = 0; k < 4; k++) cols[k] = new float[] { 0.2f, 0.2f, 0.2f };
            for (int i = 0; i + 20 <= b.Length; i++)
            {
                if (BitConverter.ToUInt32(b, i) != 3) continue;
                uint h = BitConverter.ToUInt32(b, i + 4);
                int k = Array.IndexOf(ClothColours, h);
                if (k >= 0) cols[k] = new[] { BitConverter.ToSingle(b, i + 8), BitConverter.ToSingle(b, i + 12), BitConverter.ToSingle(b, i + 16) };
            }
            var mask = maskTex != null ? LoadTex(maskTex, false) : new Tex { Px = new[] { unchecked((int)0xFF000000) }, W = 1, H = 1 };
            if (mask == null) return null;
            var pat = colourTex != null ? LoadTex(colourTex, true) : null;
            // the pattern ("motif") repeats across the garment: CONFIRMED a per-material repeat count exists (4 floats, id
            // 647C3B61: e.g. 35 on a wool suit, 4-5 on Prime8 prints) - it was stretched once before (blocky). The 2 floats
            // at id 8EC69AED are GUESSED to be the pattern's shift.
            var tile = Param(b, 0x647C3B61, 4); var shift = Param(b, 0x8EC69AED, 2);
            double tu = tile != null && tile[0] > 0 && tile[0] < 500 ? tile[0] : 1, tv = tile != null && tile[1] > 0 && tile[1] < 500 ? tile[1] : 1;
            double ou = shift != null ? shift[0] : 0, ov = shift != null ? shift[1] : 0;
            int ow = mask.W, oh = mask.H;
            if (pat != null)
            {
                // bake at a higher resolution when the pattern repeats a lot (about half its pixels per repeat, max 1024)
                double want = Math.Max(tu * pat.W, tv * pat.H) / 2, have = Math.Max(ow, oh);
                if (want > have) { double f = Math.Min(1024.0, want) / have; if (f > 1) { ow = (int)(ow * f); oh = (int)(oh * f); } }
            }
            var m2 = (ow == mask.W && oh == mask.H) ? mask.Px : Resample(mask, ow, oh);
            var tinted = new Tex { Px = XbtTexture.Tint(m2, cols), W = ow, H = oh };
            if (pat == null) return tinted;
            // a pattern that is itself a red/green/blue/black mask (bandana, herringbone) picks the same 4 colours and is
            // drawn where the main mask says colour 1 (GUESSED); a printed pattern multiplies. See-through pattern pixels
            // (logo backgrounds) leave the cloth as it is.
            bool maskLike = LooksLikeMask(pat);
            var patTint = maskLike ? XbtTexture.Tint(pat.Px, cols) : null;
            // a pattern made of pure red / green / blue mixes (stripes, checks) is a weight map for the material's two
            // pattern colours (ids 34AEF3A7, 6179F74B): drawn raw it came out neon pink and blue. GUESSED blend: red =
            // pattern colour 1, green = pattern colour 2, blue and black = the cloth's colour 1.
            float[] motifA = ColourParam(b, 0x34AEF3A7), motifB = ColourParam(b, 0x6179F74B);
            bool weights = !maskLike && motifA != null && motifB != null && !BorderEmpty(pat)
                           && (LooksLikeWeights(pat) || Regex.IsMatch(colourTex, @"moti_(camo|stripe|check|plaid|tartan|gingham|polkadot|dots|herring|houndstooth|zebra|leopard|tiger|animal)", RegexOptions.IgnoreCase));
            // one-off prints (logos, lettering) sit on an empty border and are printed ONCE where the repeat + shift put
            // them; seamless fabrics (wool, denim, paisley) repeat. GUESSED from the textures (the game's sampler setting
            // wasn't found): the SFPD vest otherwise shows "SFPD" 4x8 times, the Prime8 badge 5x5 times.
            bool decal = BorderEmpty(pat);
            for (int y = 0; y < oh; y++) for (int x = 0; x < ow; x++)
            {
                double u = (x + 0.5) / ow * tu + ou, v = (y + 0.5) / oh * tv + ov;
                if (decal && (u < 0 || u >= 1 || v < 0 || v >= 1)) continue;
                u -= Math.Floor(u); v -= Math.Floor(v);
                int pi = Math.Min(pat.H - 1, (int)(v * pat.H)) * pat.W + Math.Min(pat.W - 1, (int)(u * pat.W));
                int pa = (pat.Px[pi] >> 24) & 255;
                if (pa < 8) continue;
                int k = y * ow + x, a = tinted.Px[k], res;
                if (maskLike)
                {
                    int mk = m2[k];
                    if (((mk >> 16) & 255) + ((mk >> 8) & 255) + (mk & 255) > 96) continue;   // not the colour-1 area
                    res = patTint[pi];
                }
                else if (weights)
                {
                    int mk = m2[k];
                    if (((mk >> 16) & 255) + ((mk >> 8) & 255) + (mk & 255) > 96) continue;   // only on the cloth's colour-1 area
                    res = WeightTint(pat.Px[pi], cols[0], motifA, motifB);
                }
                else
                {
                    int p = pat.Px[pi];
                    int r = ((a >> 16) & 255) * ((p >> 16) & 255) / 160, g = ((a >> 8) & 255) * ((p >> 8) & 255) / 160, bl = (a & 255) * (p & 255) / 160;
                    res = (Math.Min(255, r) << 16) | (Math.Min(255, g) << 8) | Math.Min(255, bl);
                }
                int rr = (((a >> 16) & 255) * (255 - pa) + ((res >> 16) & 255) * pa) / 255;
                int gg = (((a >> 8) & 255) * (255 - pa) + ((res >> 8) & 255) * pa) / 255;
                int bb = ((a & 255) * (255 - pa) + (res & 255) * pa) / 255;
                tinted.Px[k] = unchecked((int)0xFF000000) | (rr << 16) | (gg << 8) | bb;
            }
            return tinted;
        }
        // glass lenses: the game draws them see-through; their _c texture is only a dirt pattern -> leave them out
        if (shader == "WD2Glass") return new Tex { Px = new int[] { 0 }, W = 1, H = 1 };
        if (shader == "WD2Hair" && colourTex != null)
        {
            // hair: the colour texture is grey; the hair colour is the material's colour 1 (linear). See-through comes
            // from a separate _a texture. GUESSED shader maths: colour 1 x grey (both linear).
            float[] hc = null;
            for (int i = 0; i + 20 <= b.Length && hc == null; i++)
                if (BitConverter.ToUInt32(b, i) == 3 && BitConverter.ToUInt32(b, i + 4) == ClothColours[0])
                    hc = new[] { BitConverter.ToSingle(b, i + 8), BitConverter.ToSingle(b, i + 12), BitConverter.ToSingle(b, i + 16) };
            var grey = LoadTex(colourTex, false);
            string alphaTex = tex.Find(x => x.EndsWith("_a.xbt"));
            var al = alphaTex != null ? LoadTex(alphaTex, true) : null;
            if (grey != null && hc != null) return HairTexture(grey, al, hc);
            if (hc == null) Log.Add("hair colour not found: " + matPath);
        }
        if (colourTex != null)
        {
            var tx = LoadTex(colourTex, true);
            if (tx != null && shader == "WD2Eye")
            {
                // the eye texture is a colour mask: red = white of the eye, blue = iris, green = ring round the pupil,
                // black = pupil. Colours from the material: 1 = iris, 2 = pupil, 3 = white of the eye, 4 = ring
                // (CONFIRMED the 4 colours exist, e.g. dark brown / near-black / pinkish white / orange-brown;
                // which colour goes with which mask channel is GUESSED from how the colours look)
                var ec = new float[4][];
                for (int i = 0; i + 20 <= b.Length; i++)
                {
                    if (BitConverter.ToUInt32(b, i) != 3) continue;
                    int k = Array.IndexOf(ClothColours, BitConverter.ToUInt32(b, i + 4));
                    if (k >= 0) ec[k] = new[] { BitConverter.ToSingle(b, i + 8), BitConverter.ToSingle(b, i + 12), BitConverter.ToSingle(b, i + 16) };
                }
                if (ec[0] != null && ec[1] != null && ec[2] != null && ec[3] != null)
                {
                    Func<double, int> srgb = v => (int)Math.Max(0, Math.Min(255, Math.Pow(Math.Max(0, v), 1 / 2.2) * 255));
                    var o = new Tex { Px = new int[tx.Px.Length], W = tx.W, H = tx.H };
                    for (int i = 0; i < tx.Px.Length; i++)
                    {
                        int c = tx.Px[i];
                        double r = ((c >> 16) & 255) / 255.0, g = ((c >> 8) & 255) / 255.0, bl = (c & 255) / 255.0;
                        double white = r, iris = bl * (1 - r), ring = g * (1 - r), pupil = Math.Max(0, 1 - white - iris - ring);
                        double sum = white + iris + ring + pupil;
                        var col = new double[3];
                        for (int ch = 0; ch < 3; ch++) col[ch] = (white * ec[2][ch] + iris * ec[0][ch] + ring * ec[3][ch] + pupil * ec[1][ch]) / sum;
                        o.Px[i] = unchecked((int)0xFF000000) | (srgb(col[0]) << 16) | (srgb(col[1]) << 8) | srgb(col[2]);
                    }
                    return o;
                }
                Log.Add("eye colours not found: " + matPath);
            }
            return tx;
        }
        return null;
    }

    // a material setting: [u32 count][u32 id][count floats]; null if the material doesn't have it
    static float[] Param(byte[] b, uint id, int count)
    {
        for (int i = 0; i + 8 + 4 * count <= b.Length; i++)
            if (BitConverter.ToUInt32(b, i) == (uint)count && BitConverter.ToUInt32(b, i + 4) == id)
            {
                var o = new float[count];
                for (int k = 0; k < count; k++) o[k] = BitConverter.ToSingle(b, i + 8 + 4 * k);
                return o;
            }
        return null;
    }

    // true if the outer 2-pixel ring is (almost) all black or see-through: a print on an empty background, not a fabric
    static bool BorderEmpty(Tex t)
    {
        int n = 0, empty = 0;
        for (int y = 0; y < t.H; y++) for (int x = 0; x < t.W; x++)
        {
            if (x > 1 && x < t.W - 2 && y > 1 && y < t.H - 2) continue;
            int c = t.Px[y * t.W + x];
            int a = (c >> 24) & 255, mx = Math.Max((c >> 16) & 255, Math.Max((c >> 8) & 255, c & 255));
            n++; if (a < 16 || mx < 28) empty++;
        }
        return n > 0 && empty > n * 0.9;
    }

    // nearest-pixel resize
    static int[] Resample(Tex t, int w, int h)
    {
        var o = new int[w * h];
        for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) o[y * w + x] = t.Px[(y * t.H / h) * t.W + x * t.W / w];
        return o;
    }

    // true if most pixels are near-pure red / green / blue / black (a colour mask, not a printed picture)
    // a material colour (type 3 = 3 floats) by id, or null
    static float[] ColourParam(byte[] b, uint id)
    {
        for (int i = 0; i + 20 <= b.Length; i++)
            if (BitConverter.ToUInt32(b, i) == 3 && BitConverter.ToUInt32(b, i + 4) == id)
                return new[] { BitConverter.ToSingle(b, i + 8), BitConverter.ToSingle(b, i + 12), BitConverter.ToSingle(b, i + 16) };
        return null;
    }
    // every channel off, half or full (stripes / checks made of red, green, blue and their mixes); small textures only
    static bool LooksLikeWeights(Tex t)
    {
        if (t.W > 512 || t.H > 512) return false;
        Func<int, bool> lvl = v => v < 40 || (v > 88 && v < 168) || v > 215;
        int n = 0, strong = 0;
        foreach (int c in t.Px)
        {
            int r = (c >> 16) & 255, g = (c >> 8) & 255, bl = c & 255;
            if (lvl(r) && lvl(g) && lvl(bl)) n++;
            if (Math.Max(r, Math.Max(g, bl)) - Math.Min(r, Math.Min(g, bl)) > 150) strong++;
        }
        return n > t.Px.Length * 0.85 && strong > t.Px.Length * 0.3;
    }
    // weight map pixel -> colour: red = pattern colour 1, green = pattern colour 2, blue / black = cloth colour 1 (linear in, screen out)
    static int WeightTint(int p, float[] cloth, float[] a, float[] bcol)
    {
        double r = ((p >> 16) & 255) / 255.0, g = ((p >> 8) & 255) / 255.0, bl = (p & 255) / 255.0;
        double s = r + g + bl, rest = Math.Max(0, 1 - s), n = Math.Max(1, s);
        var o = new double[3];
        for (int k = 0; k < 3; k++) o[k] = rest * cloth[k] + (r * a[k] + g * bcol[k] + bl * cloth[k]) / n;
        Func<double, int> srgb = v => (int)Math.Max(0, Math.Min(255, Math.Pow(Math.Max(0, v), 1 / 2.2) * 255));
        return (srgb(o[0]) << 16) | (srgb(o[1]) << 8) | srgb(o[2]);
    }

    static bool LooksLikeMask(Tex t)
    {
        int pure = 0;
        foreach (int c in t.Px)
        {
            int r = (c >> 16) & 255, g = (c >> 8) & 255, b = c & 255;
            int mx = Math.Max(r, Math.Max(g, b)), mn = Math.Min(r, Math.Min(g, b));
            if (mx < 40 || (mx - mn > 120 && mn < 70)) pure++;
        }
        return pure > t.Px.Length * 0.8;
    }

    // grey hair texture x hair colour, alpha from the _a texture (its alpha channel if it has one, else its red channel)
    static Tex HairTexture(Tex grey, Tex al, float[] hc)
    {
        var o = new Tex { Px = new int[grey.Px.Length], W = grey.W, H = grey.H };
        bool useAlphaChannel = false;
        if (al != null) foreach (int c in al.Px) if (((c >> 24) & 255) < 250) { useAlphaChannel = true; break; }
        Func<int, int, int> alphaAt = (x, y) =>
        {
            if (al == null) return 255;
            int c = al.Px[(y * al.H / grey.H) * al.W + x * al.W / grey.W];
            return useAlphaChannel ? (c >> 24) & 255 : (c >> 16) & 255;
        };
        Func<int, double> lin = v => Math.Pow(v / 255.0, 2.2);
        const double mean = 1.0;   // plain multiply (an earlier try scaled by the average grey: too light, beards came out pink)
        Func<double, int> srgb = v => (int)Math.Max(0, Math.Min(255, Math.Pow(Math.Max(0, v), 1 / 2.2) * 255));
        for (int y = 0; y < grey.H; y++) for (int x = 0; x < grey.W; x++)
        {
            int c = grey.Px[y * grey.W + x];
            double k = (lin((c >> 16) & 255) + lin((c >> 8) & 255) + lin(c & 255)) / 3 / mean;
            o.Px[y * grey.W + x] = (alphaAt(x, y) << 24) | (srgb(hc[0] * k) << 16) | (srgb(hc[1] * k) << 8) | srgb(hc[2] * k);
        }
        return o;
    }

    public void AddPart(string geoPath, string modelPath, List<object> batches)
    {
        byte[] b = Get(geoPath);
        if (b == null) { Log.Add("model not found: " + geoPath); return; }
        string head = Encoding.ASCII.GetString(b, 0, Math.Min(b.Length, 8000));
        var mats = MaterialPaths(head);
        var slots = SlotNames(head, mats.Count);
        if (modelPath != null)
        {
            byte[] mb = Get(modelPath);
            if (mb != null)
            {
                string ms = Encoding.ASCII.GetString(mb);
                var over = MaterialPaths(ms);
                // match each swapped-in material to the slot with the same shader (wd2eye, wd2skin, wd2cloth...)
                var shaders = new List<string>();
                foreach (Match m in Regex.Matches(head, @"(?<=[\x00-\x1F])(wd2\w+)(?=\x00)")) { if (shaders.Count < mats.Count) shaders.Add(m.Value.ToLowerInvariant()); }
                var taken = new bool[mats.Count];
                for (int i = 0; i < over.Count; i++)
                {
                    string op = over[i];
                    byte[] ob = Get(op);
                    string osh = ob == null ? "" : Regex.Match(Encoding.ASCII.GetString(ob), @"WD2\w+").Value.ToLowerInvariant();
                    int k = -1;
                    if (shaders.Count == mats.Count)
                    {
                        int same = 0;
                        foreach (var s in shaders) if (s == osh) same++;
                        if (same == 1 || (same > 1 && over.Count == mats.Count)) { for (int j = 0; j < mats.Count; j++) if (!taken[j] && shaders[j] == osh) { k = j; break; } }
                    }
                    if (k < 0 && over.Count == mats.Count) k = i;
                    if (k < 0 && mats.Count == 1) k = 0;
                    if (k >= 0 && k < mats.Count) { mats[k] = op; taken[k] = true; }
                }
            }
        }
        string note;
        var levels = XbgModel.Levels(b);
        var lv = levels.Find(l => l.PointsAt >= 0);
        byte[] data = b;   // where the points and corners of lv are
        if (levels.Count > 0 && levels[0].PointsAt < 0 && levels[0].Pieces.Count > 0)
        {
            byte[] mip = Get(geoPath.Replace(".xbg", ".high.xbgmip"));
            var l0 = levels[0];
            if (mip != null)
                for (int at = 0; at + 8 <= mip.Length; at += 2)
                {
                    if (BitConverter.ToUInt32(mip, at) != (uint)l0.PointBytes) continue;
                    int ia = at + 4 + l0.PointBytes;
                    if (ia + 4 <= mip.Length && BitConverter.ToUInt32(mip, ia) == (uint)l0.CornerBytes) { l0.PointsAt = at + 4; l0.CornersAt = ia + 4; lv = l0; data = mip; }
                    break;
                }
        }
        if (lv == null)
        {
            var m = XbgModel.Best(b, out note);
            if (m == null) { Log.Add("no mesh: " + geoPath); return; }
            var bt = new Batch { P = m.P, UV = m.UV, T = m.T, Tex = mats.Count > 0 ? MaterialTexture(mats[0]) : null, Geo = geoPath };
            batches.Add(bt);
            return;
        }
        double scale = 1.0 / BitConverter.ToSingle(b, 36);
        if (double.IsInfinity(scale) || scale < 100 || scale > 1e7) scale = 16384;
        double uvScale = BitConverter.ToSingle(b, 48);
        if (!(uvScale > 0 && uvScale < 0.01)) uvScale = 1.0 / 65536;
        double uvBias = BitConverter.ToSingle(b, 44);   // header float @44: 0.5 for most parts, 0 for bodies, 1 seen once
        if (!(uvBias >= -8 && uvBias <= 8)) uvBias = 0.5;
        foreach (var p in lv.Pieces)
        {
            int matIndex = 0, format = -1, flag = -1;
            // the piece's entry: [u16 material][u16 format][u16 point size][u16 flag][byte start]...
            for (int o = 8; o + 24 <= Math.Min(b.Length, 400000); o += 4)
                if (BitConverter.ToUInt32(b, o) == (uint)p.ByteStart && BitConverter.ToUInt32(b, o + 4) == (uint)p.Tris && BitConverter.ToUInt32(b, o + 16) == (uint)p.Points && BitConverter.ToUInt16(b, o - 4) == p.Stride)
                { matIndex = BitConverter.ToUInt16(b, o - 8); format = BitConverter.ToUInt16(b, o - 6); flag = BitConverter.ToUInt16(b, o - 2); break; }
            if (Verbose) Log.Add(string.Format("   piece format 0x{0:X4} flag 0x{1:X4} stride {2}  header@32..63: {3}", format, flag, p.Stride, BitConverter.ToString(b, 32, 32)));
            var bt = new Batch { Tex = matIndex < mats.Count ? MaterialTexture(mats[matIndex]) : null, Geo = geoPath };
            if (Verbose) { bt.Stride = p.Stride; bt.Raw = new byte[p.Points * p.Stride]; Buffer.BlockCopy(data, lv.PointsAt + p.ByteStart, bt.Raw, 0, bt.Raw.Length); }
            if (Verbose) Log.Add(string.Format("batch {0}: {1} piece {2} pts, material #{3} {4}", batches.Count, System.IO.Path.GetFileName(geoPath), p.Points, matIndex, matIndex < mats.Count ? mats[matIndex] : "-"));
            for (int v = 0; v < p.Points; v++)
            {
                int o = lv.PointsAt + p.ByteStart + v * p.Stride;
                bt.P.Add(new float[] { (float)(BitConverter.ToInt16(data, o) / scale), (float)(BitConverter.ToInt16(data, o + 2) / scale), (float)(BitConverter.ToInt16(data, o + 4) / scale) });
                if (UVRule == 1)
                    // texture position = signed 16-bit x scale (header @48) + bias (header @44)
                    bt.UV.Add(new float[] { (float)(BitConverter.ToInt16(data, o + 8) * uvScale + uvBias), (float)(BitConverter.ToInt16(data, o + 10) * uvScale + uvBias) });
                else if (Array.IndexOf(SignedStrides, p.Stride) >= 0)
                    bt.UV.Add(new float[] { (float)(BitConverter.ToInt16(data, o + 8) * uvScale + 0.5), (float)(BitConverter.ToInt16(data, o + 10) * uvScale + 0.5) });
                else
                    bt.UV.Add(new float[] { (float)(BitConverter.ToUInt16(data, o + 8) * uvScale), (float)(BitConverter.ToUInt16(data, o + 10) * uvScale) });
            }
            for (int k = 0; k + 2 < p.Corners; k += 3)
            {
                int at = lv.CornersAt + (p.FirstCorner + k) * 2;
                int a = BitConverter.ToUInt16(data, at), c = BitConverter.ToUInt16(data, at + 2), d = BitConverter.ToUInt16(data, at + 4);
                if (a < p.Points && c < p.Points && d < p.Points) bt.T.Add(new[] { a, c, d });
            }
            if (Verbose)
            {
                double u0 = 9, u1 = -9, v0 = 9, v1 = -9;
                int ru0 = 65535, ru1 = 0, rv0 = 65535, rv1 = 0;
                for (int v = 0; v < p.Points; v++)
                {
                    int o = lv.PointsAt + p.ByteStart + v * p.Stride;
                    int ru = BitConverter.ToUInt16(data, o + 8), rv = BitConverter.ToUInt16(data, o + 10);
                    ru0 = Math.Min(ru0, ru); ru1 = Math.Max(ru1, ru); rv0 = Math.Min(rv0, rv); rv1 = Math.Max(rv1, rv);
                    u0 = Math.Min(u0, bt.UV[v][0]); u1 = Math.Max(u1, bt.UV[v][0]); v0 = Math.Min(v0, bt.UV[v][1]); v1 = Math.Max(v1, bt.UV[v][1]);
                }
                Log.Add(string.Format("   uv: u {0:0.000}..{1:0.000}  v {2:0.000}..{3:0.000}  (raw u16 u {4}..{5}, v {6}..{7}; uv scale {8}, stride {9})", u0, u1, v0, v1, ru0, ru1, rv0, rv1, uvScale * 65536, p.Stride));
            }
            batches.Add(bt);
        }
    }

    // smoother edges: draw at `factor` times the size, then shrink with a high-quality filter
    public Bitmap RenderSmooth(List<object> batches, int w, int h, double yawDeg, double pitchDeg, int factor)
    {
        if (factor <= 1 || DebugUV) return Render(batches, w, h, yawDeg, pitchDeg);
        using (var big = Render(batches, w * factor, h * factor, yawDeg, pitchDeg))
        {
            var small = new Bitmap(w, h, PixelFormat.Format32bppRgb);
            using (var g = Graphics.FromImage(small))
            {
                g.InterpolationMode = System.Drawing.Drawing2D.InterpolationMode.HighQualityBicubic;
                g.PixelOffsetMode = System.Drawing.Drawing2D.PixelOffsetMode.HighQuality;
                g.DrawImage(big, new Rectangle(0, 0, w, h));
            }
            return small;
        }
    }

    // diagnostics: per batch "geometry | texture size or NONE | % of texture pixels drawn see-through | triangles"
    public List<string> BatchInfo(List<object> batches)
    {
        var o = new List<string>();
        foreach (Batch bt in batches)
        {
            string tex = "NONE"; double cut = 0;
            if (bt.Tex != null)
            {
                tex = bt.Tex.W + "x" + bt.Tex.H; int n = 0;
                foreach (int c in bt.Tex.Px) if (((c >> 24) & 255) < 128) n++;
                cut = bt.Tex.Px.Length > 0 ? 100.0 * n / bt.Tex.Px.Length : 0;
            }
            o.Add(string.Format("{0}|{1}|{2:0}|{3}", bt.Geo, tex, cut, bt.T.Count));
        }
        return o;
    }

    static double[] Unit(double x, double y, double z) { double l = Math.Sqrt(x * x + y * y + z * z); return new[] { x / l, y / l, z / l }; }

    // framing: 1 = whole body, less = only the top part of the figure (0.55 top half, 0.2 the face)
    public double Zoom = 1.0;
    public bool FlatShading = false;   // the old look (one shade per triangle, nearest texture pixel)

    // texture colour at (u, v), wrapping; smooth = blend the 4 nearest texture pixels
    static int Sample(Tex tex, double u, double v, bool smooth)
    {
        u -= Math.Floor(u); v -= Math.Floor(v);
        if (!smooth || tex.W < 2 || tex.H < 2)
        {
            int tx = (int)(u * tex.W), ty = (int)(v * tex.H);
            return tex.Px[Math.Min(tex.H - 1, ty) * tex.W + Math.Min(tex.W - 1, tx)];
        }
        double fu = u * tex.W - 0.5, fv = v * tex.H - 0.5;
        int x0 = (int)Math.Floor(fu), y0 = (int)Math.Floor(fv);
        double ax = fu - x0, ay = fv - y0;
        int xa = ((x0 % tex.W) + tex.W) % tex.W, xb = (xa + 1) % tex.W, ya = ((y0 % tex.H) + tex.H) % tex.H, yb = (ya + 1) % tex.H;
        int c00 = tex.Px[ya * tex.W + xa], c10 = tex.Px[ya * tex.W + xb], c01 = tex.Px[yb * tex.W + xa], c11 = tex.Px[yb * tex.W + xb];
        int res = 0;
        for (int sh = 0; sh < 32; sh += 8)
        {
            double a = ((c00 >> sh) & 255) * (1 - ax) + ((c10 >> sh) & 255) * ax, b = ((c01 >> sh) & 255) * (1 - ax) + ((c11 >> sh) & 255) * ax;
            res |= ((int)(a * (1 - ay) + b * ay + 0.5) & 255) << sh;
        }
        return res;
    }

    public Bitmap Render(List<object> batches, int w, int h, double yawDeg, double pitchDeg)
    {
        double yaw = yawDeg * Math.PI / 180, pitch = pitchDeg * Math.PI / 180;
        float[] mn = { 1e9f, 1e9f, 1e9f }, mx = { -1e9f, -1e9f, -1e9f };
        foreach (Batch bt in batches) foreach (var p in bt.P) for (int k = 0; k < 3; k++) { mn[k] = Math.Min(mn[k], p[k]); mx[k] = Math.Max(mx[k], p[k]); }
        double cx = (mn[0] + mx[0]) / 2, cy = (mn[1] + mx[1]) / 2, cz = (mn[2] + mx[2]) / 2;
        double span = Math.Max((mx[0] - mn[0]) * h / (double)w, Math.Max(mx[1] - mn[1], mx[2] - mn[2])) * 1.08;
        if (Zoom < 0.999)
        {
            // the top part of the figure: height * Zoom, a little room above the head
            double zh = (mx[2] - mn[2]) * Zoom;
            span = zh * 1.12;
            cz = mx[2] - zh / 2 + zh * 0.03;
        }
        double[] key = Unit(-0.35, 0.55, -0.76), fill = Unit(0.65, 0.15, -0.74), top = Unit(0, 1, -0.2);
        var zb = new double[w * h];
        for (int i = 0; i < zb.Length; i++) zb[i] = double.MaxValue;
        var px = new int[w * h];
        for (int y = 0; y < h; y++) { int c = 40 + y * 20 / h; for (int x = 0; x < w; x++) px[y * w + x] = unchecked((int)0xFF000000) | (c << 16) | ((c + 4) << 8) | (c + 12); }
        int batchNo = -1;
        foreach (Batch bt in batches)
        {
            batchNo++;
            var sp = new double[bt.P.Count][];
            for (int i = 0; i < bt.P.Count; i++)
            {
                double x = bt.P[i][0] - cx, y = bt.P[i][1] - cy, z = bt.P[i][2] - cz;
                double x1 = x * Math.Cos(yaw) - y * Math.Sin(yaw), y1 = x * Math.Sin(yaw) + y * Math.Cos(yaw);
                double y2 = y1 * Math.Cos(pitch) - z * Math.Sin(pitch), z2 = y1 * Math.Sin(pitch) + z * Math.Cos(pitch);
                sp[i] = new[] { w / 2.0 + x1 / span * h, (0.5 - z2 / span) * h, y2, x1, z2 };
            }
            var tex = bt.Tex;
            double zBias = bt.Geo != null && Regex.IsMatch(bt.Geo, @"\\body_parts\\[^\\]+\\body_\w+_full\.xbg$", RegexOptions.IgnoreCase) ? BodyDepthBias : 0;
            // smooth shading: each corner gets the sum of its triangles' normals (turned to face the viewer, bigger
            // triangles count more), shared by corners at the same spot so texture seams don't show as creases
            var vn = new double[sp.Length][];
            for (int i = 0; i < vn.Length; i++) vn[i] = new double[3];
            if (!FlatShading)
            {
                foreach (var t in bt.T)
                {
                    var a = sp[t[0]]; var b2 = sp[t[1]]; var c = sp[t[2]];
                    double ux = b2[3] - a[3], uy = b2[4] - a[4], uz = b2[2] - a[2], vx = c[3] - a[3], vy = c[4] - a[4], vz = c[2] - a[2];
                    double nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx;
                    if (nz > 0) { nx = -nx; ny = -ny; nz = -nz; }
                    foreach (int q in t) { vn[q][0] += nx; vn[q][1] += ny; vn[q][2] += nz; }
                }
                var same = new Dictionary<long, double[]>();
                for (int i = 0; i < sp.Length; i++)
                {
                    long kk = ((long)Math.Round(bt.P[i][0] * 500) * 73856093L) ^ ((long)Math.Round(bt.P[i][1] * 500) * 19349663L) ^ ((long)Math.Round(bt.P[i][2] * 500) * 83492791L);
                    double[] s; if (!same.TryGetValue(kk, out s)) { s = new double[3]; same[kk] = s; }
                    s[0] += vn[i][0]; s[1] += vn[i][1]; s[2] += vn[i][2];
                }
                for (int i = 0; i < sp.Length; i++)
                {
                    long kk = ((long)Math.Round(bt.P[i][0] * 500) * 73856093L) ^ ((long)Math.Round(bt.P[i][1] * 500) * 19349663L) ^ ((long)Math.Round(bt.P[i][2] * 500) * 83492791L);
                    var s = same[kk]; double l = Math.Sqrt(s[0] * s[0] + s[1] * s[1] + s[2] * s[2]);
                    if (l > 1e-20) { vn[i][0] = s[0] / l; vn[i][1] = s[1] / l; vn[i][2] = s[2] / l; }
                }
            }
            foreach (var t in bt.T)
            {
                var a = sp[t[0]]; var b2 = sp[t[1]]; var c = sp[t[2]];
                var ua = bt.UV[t[0]]; var ub = bt.UV[t[1]]; var uc = bt.UV[t[2]];
                double ux = b2[3] - a[3], uy = b2[4] - a[4], uz = b2[2] - a[2], vx = c[3] - a[3], vy = c[4] - a[4], vz = c[2] - a[2];
                double nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx;
                double len = Math.Sqrt(nx * nx + ny * ny + nz * nz); if (len < 1e-14) continue;
                double shade = Math.Abs((nx * -0.35 + ny * 0.55 + nz * -0.76) / len); shade = 0.42 + 0.58 * Math.Min(1, shade);
                var na = vn[t[0]]; var nb = vn[t[1]]; var nc = vn[t[2]];
                bool smooth = !FlatShading && (na[0] != 0 || na[1] != 0 || na[2] != 0);
                int x0 = (int)Math.Max(0, Math.Floor(Math.Min(a[0], Math.Min(b2[0], c[0])))), x1 = (int)Math.Min(w - 1, Math.Ceiling(Math.Max(a[0], Math.Max(b2[0], c[0]))));
                int y0 = (int)Math.Max(0, Math.Floor(Math.Min(a[1], Math.Min(b2[1], c[1])))), y1 = (int)Math.Min(h - 1, Math.Ceiling(Math.Max(a[1], Math.Max(b2[1], c[1]))));
                double area = (b2[0] - a[0]) * (c[1] - a[1]) - (b2[1] - a[1]) * (c[0] - a[0]);
                if (Math.Abs(area) < 1e-9) continue;
                for (int y = y0; y <= y1; y++) for (int x = x0; x <= x1; x++)
                {
                    double w0 = ((b2[0] - x) * (c[1] - y) - (b2[1] - y) * (c[0] - x)) / area;
                    double w1 = ((c[0] - x) * (a[1] - y) - (c[1] - y) * (a[0] - x)) / area;
                    double w2 = 1 - w0 - w1;
                    if (w0 < 0 || w1 < 0 || w2 < 0) continue;
                    double z = w0 * a[2] + w1 * b2[2] + w2 * c[2] + zBias;
                    int k = y * w + x;
                    if (z >= zb[k]) continue;
                    int col = unchecked((int)0xFF8C8C8C);
                    if (tex != null)
                    {
                        double u = w0 * ua[0] + w1 * ub[0] + w2 * uc[0], v = w0 * ua[1] + w1 * ub[1] + w2 * uc[1];
                        col = Sample(tex, u, v, !FlatShading);
                        if (((col >> 24) & 255) < 128) continue;   // see-through (hair strands)
                    }
                    double sh = shade;
                    if (smooth)
                    {
                        // two lights (key from the upper left, softer fill from the right) + a little from above
                        double mx0 = w0 * na[0] + w1 * nb[0] + w2 * nc[0], my0 = w0 * na[1] + w1 * nb[1] + w2 * nc[1], mz0 = w0 * na[2] + w1 * nb[2] + w2 * nc[2];
                        double ml = Math.Sqrt(mx0 * mx0 + my0 * my0 + mz0 * mz0);
                        if (ml > 1e-12)
                        {
                            mx0 /= ml; my0 /= ml; mz0 /= ml;
                            double d1 = Math.Max(0, mx0 * key[0] + my0 * key[1] + mz0 * key[2]);
                            double d2 = Math.Max(0, mx0 * fill[0] + my0 * fill[1] + mz0 * fill[2]);
                            double d3 = Math.Max(0, mx0 * top[0] + my0 * top[1] + mz0 * top[2]);
                            sh = Math.Min(1.08, 0.30 + 0.62 * d1 + 0.22 * d2 + 0.10 * d3);
                        }
                    }
                    zb[k] = z;
                    if (DebugUV)
                    {
                        double u = w0 * ua[0] + w1 * ub[0] + w2 * uc[0], v = w0 * ua[1] + w1 * ub[1] + w2 * uc[1];
                        px[k] = unchecked((int)0xFF000000) | ((int)((u - Math.Floor(u)) * 255) << 16) | ((int)((v - Math.Floor(v)) * 255) << 8) | ((batchNo * 16) & 255);
                        continue;
                    }
                    int r = Math.Min(255, (int)(((col >> 16) & 255) * sh)), g = Math.Min(255, (int)(((col >> 8) & 255) * sh)), bl = Math.Min(255, (int)((col & 255) * sh));
                    px[k] = unchecked((int)0xFF000000) | (r << 16) | (g << 8) | bl;
                }
            }
        }
        var bmp = new Bitmap(w, h, PixelFormat.Format32bppRgb);
        var data = bmp.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.WriteOnly, PixelFormat.Format32bppRgb);
        System.Runtime.InteropServices.Marshal.Copy(px, 0, data.Scan0, px.Length);
        bmp.UnlockBits(data);
        return bmp;
    }
}
