// Character maker picture picker: a small picture of each piece, drawn on its own (like a shop tile) by the preview
// renderer, in the background, one at a time, and saved as a PNG so it's instant next time. Separate renderer from
// the main preview (CharacterPreview isn't shared between threads); the game index and outfit data are only read.
using System;
using System.Collections.Concurrent;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.Threading.Tasks;

public class ThumbService
{
    public class Done { public string Id, File; }
    class Job { public string Id, File, Model, Outfit; public ulong Key; public int Size; }

    readonly Dictionary<ulong, WdArchive.Entry> idx;
    readonly OutfitData od;
    readonly string dir;
    CharacterPreview cp;
    Task task;
    readonly object gate = new object();
    readonly List<Job> queue = new List<Job>();
    readonly ConcurrentQueue<Done> done = new ConcurrentQueue<Done>();
    public int Made, Failed;
    public string LastError;
    public const int Version = 2;   // bump when the look of the pictures changes (older files are deleted)

    // pieces the renderer found nothing to draw for (kept in cant_draw.txt, so the lists can leave them out)
    public readonly HashSet<ulong> CantDraw = new HashSet<ulong>();
    string CantFile { get { return Path.Combine(dir, "cant_draw_v" + Version + ".txt"); } }

    public ThumbService(Dictionary<ulong, WdArchive.Entry> index, OutfitData data, string cacheDir)
    {
        idx = index; od = data; dir = cacheDir;
        Directory.CreateDirectory(dir);
        // pictures from an older look: gone (they would show the old colours)
        try { foreach (var old in Directory.GetFiles(dir, "v*_*.png")) if (!Path.GetFileName(old).StartsWith("v" + Version + "_")) File.Delete(old); } catch { }
        try { if (File.Exists(CantFile)) foreach (var l in File.ReadAllLines(CantFile)) { ulong k; if (ulong.TryParse(l.Trim(), System.Globalization.NumberStyles.HexNumber, null, out k)) CantDraw.Add(k); } } catch { }
    }
    void MarkCantDraw(ulong key)
    {
        lock (CantDraw) { if (!CantDraw.Add(key)) return; }
        try { File.AppendAllText(CantFile, key.ToString("X16") + Environment.NewLine); } catch { }
    }
    public bool CanDraw(ulong key) { lock (CantDraw) return !CantDraw.Contains(key); }

    // where a piece's picture lives: part key + colour version + size
    public string FileFor(ulong key, string model, int size)
    {
        string m = "default";
        if (!string.IsNullOrEmpty(model)) { m = Path.GetFileNameWithoutExtension(model); if (m.StartsWith("0x", StringComparison.OrdinalIgnoreCase)) m = m.Substring(2); }
        return Path.Combine(dir, string.Format("v{0}_{1:X16}_{2}_{3}.png", Version, key, m, size));
    }

    // ask for a picture: one already saved comes back at the next TryGet; the rest are drawn in the order asked
    public void Want(string id, ulong key, string model, int size)
    {
        string f = FileFor(key, model, size);
        if (File.Exists(f)) { done.Enqueue(new Done { Id = id, File = f }); return; }
        lock (gate)
        {
            queue.Add(new Job { Id = id, Key = key, Model = model, Size = size, File = f });
            if (task == null) task = Task.Run(() => Work());
        }
    }

    // the same, but drawn before everything already waiting (the colours of the piece just clicked)
    public void WantFirst(string id, ulong key, string model, int size)
    {
        string f = FileFor(key, model, size);
        if (File.Exists(f)) { done.Enqueue(new Done { Id = id, File = f }); return; }
        lock (gate)
        {
            int at = 0; while (at < queue.Count && queue[at].Id.StartsWith(id.Substring(0, Math.Max(0, id.LastIndexOf('|'))))) at++;
            queue.Insert(at, new Job { Id = id, Key = key, Model = model, Size = size, File = f });
            if (task == null) task = Task.Run(() => Work());
        }
    }

    // a whole outfit's picture (top half, the way it's worn), for the Outfits tab's picture grid
    public string FileForOutfit(string name, int size) { return Path.Combine(dir, string.Format("v{0}_o_{1:X16}_{2}.png", Version, WdArchive.NameHash(name), size)); }
    public void WantOutfit(string id, string name, int size)
    {
        string f = FileForOutfit(name, size);
        if (File.Exists(f)) { done.Enqueue(new Done { Id = id, File = f }); return; }
        lock (gate)
        {
            queue.Add(new Job { Id = id, Outfit = name, Size = size, File = f });
            if (task == null) task = Task.Run(() => Work());
        }
    }
    Bitmap RenderOutfit(Job j)
    {
        OutfitData.Outfit o;
        if (!od.OutfitsByName.TryGetValue(j.Outfit, out o)) throw new Exception("outfit not in the game files");
        var batches = new List<object>();
        foreach (var pc in o.Pieces)
        {
            OutfitData.Part p;
            if (!od.Parts.TryGetValue(pc.PartKey, out p) || string.IsNullOrEmpty(p.Geo)) continue;
            if (p.Geo.IndexOf(@"\technicals\", StringComparison.OrdinalIgnoreCase) >= 0) continue;
            string model = pc.Model ?? p.DefaultModel;
            if (pc.Bone != -1) cp.AddPart(p.Geo, model, batches, pc.Bone, pc.Scale[0], pc.Scale[1], pc.Scale[2]);
            else cp.AddPart(p.Geo, model, batches);
        }
        if (batches.Count == 0) throw new Exception("nothing to draw");
        cp.FitAnchors(batches, od.HeadGeo(o));
        cp.Zoom = 0.55;
        try { return cp.RenderSmooth(batches, j.Size, j.Size, 195, 0, 2); } finally { cp.Zoom = 1.0; }
    }

    // forget waiting pictures whose id starts with this (e.g. the colours of a piece no longer shown)
    public void Drop(string idPrefix) { lock (gate) queue.RemoveAll(j => j.Id.StartsWith(idPrefix)); }

    // forget pictures nobody is waiting for any more (the picker closed or shows another place)
    public void Clear() { lock (gate) queue.Clear(); Done d; while (done.TryDequeue(out d)) { } }

    public bool TryGet(out string id, out string file)
    {
        Done d;
        if (done.TryDequeue(out d)) { id = d.Id; file = d.File; return true; }
        id = null; file = null; return false;
    }

    public int Waiting { get { lock (gate) return queue.Count + (task != null ? 1 : 0); } }

    void Work()
    {
        while (true)
        {
            Job j;
            lock (gate)
            {
                if (queue.Count == 0) { task = null; return; }
                j = queue[0]; queue.RemoveAt(0);
            }
            try
            {
                if (!File.Exists(j.File) && j.Outfit != null)
                {
                    if (cp == null) cp = new CharacterPreview(idx);
                    cp.TrimCache(40);
                    using (var bmp = RenderOutfit(j))
                    {
                        string tmp = j.File + "." + Guid.NewGuid().ToString("N") + ".tmp";
                        bmp.Save(tmp, ImageFormat.Png);
                        if (File.Exists(j.File)) File.Delete(tmp); else File.Move(tmp, j.File);
                    }
                    Made++;
                }
                else if (!File.Exists(j.File))
                {
                    if (cp == null) cp = new CharacterPreview(idx);
                    cp.TrimCache(40);
                    OutfitData.Part p;
                    if (!od.Parts.TryGetValue(j.Key, out p) || string.IsNullOrEmpty(p.Geo)) { if (!j.Id.Contains("|c|")) MarkCantDraw(j.Key); throw new Exception("no shape for this piece"); }
                    var batches = new List<object>();
                    cp.AddPart(p.Geo, j.Model ?? p.DefaultModel, batches);
                    if (batches.Count == 0) { if (!j.Id.Contains("|c|")) MarkCantDraw(j.Key); throw new Exception("nothing to draw"); }
                    cp.Zoom = 1.0;
                    // a little from the side and above, like a shop picture
                    using (var bmp = cp.RenderSmooth(batches, j.Size, j.Size, 205, 10, 2))
                    {
                        string tmp = j.File + "." + Guid.NewGuid().ToString("N") + ".tmp";
                        bmp.Save(tmp, ImageFormat.Png);
                        if (File.Exists(j.File)) File.Delete(tmp); else File.Move(tmp, j.File);
                    }
                    Made++;
                }
                done.Enqueue(new Done { Id = j.Id, File = j.File });
            }
            catch (Exception e)
            {
                Failed++; LastError = e.Message;
                done.Enqueue(new Done { Id = j.Id, File = null });
            }
        }
    }
}
