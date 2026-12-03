// Settings window preview: renders an outfit from the player's own game files on a background thread, so the window
// never freezes. Ask() queues a request (only the newest waiting one is kept); a window timer calls Poll() to collect
// the finished picture and start the next request. Read-only: it never writes to the game.
using System;
using System.Collections.Generic;
using System.Drawing;
using System.IO;
using System.Threading.Tasks;

public class PreviewService
{
    class Request { public string Outfit; public double Yaw, Zoom = 1.0; public int W, H; public OutfitData.Piece[] Pieces; }
    public double Zoom = 1.0;         // framing of the next requests: 1 = whole body, 0.55 = top half, 0.2 = face

    readonly string gameDir;
    Dictionary<ulong, WdArchive.Entry> idx;
    OutfitData od;
    CharacterPreview cp;
    Task<Bitmap> task;
    Request running, pending;
    public string Error;              // last error, or null
    public bool Busy { get { return task != null || pending != null; } }
    public bool Ready { get { return od != null; } }   // game files read (the first request does that)

    public PreviewService(string gameFolder) { gameDir = gameFolder; }

    public void Ask(string outfit, double yaw, int w, int h)
    {
        pending = new Request { Outfit = outfit, Yaw = yaw, W = w, H = h, Zoom = Zoom };
    }

    // draw a list of pieces (the character maker's design); tag comes back from Poll as "shows"
    public void AskPieces(string tag, OutfitData.Piece[] pieces, double yaw, int w, int h)
    {
        pending = new Request { Outfit = tag, Yaw = yaw, W = w, H = h, Pieces = pieces, Zoom = Zoom };
    }

    // the game's outfits and parts, once the first request has read them (null before that)
    public OutfitData Data { get { return od; } }
    // the game files' index (null before the first request); read-only, shared with the picture picker
    public Dictionary<ulong, WdArchive.Entry> Index { get { return idx; } }

    // start reading the game files now (the first picture request does the same)
    public void Warm() { if (od == null && task == null && pending == null) { running = null; task = Task.Run(() => { if (idx == null) idx = WdArchive.Index(Archives()); if (od == null) od = OutfitData.Load(idx); return (Bitmap)null; }); } }

    // a finished picture (and which outfit it shows), or null; also starts the next waiting request
    public Bitmap Poll(out string shows)
    {
        shows = null;
        Bitmap done = null;
        if (task != null && task.IsCompleted)
        {
            if (task.IsFaulted) Error = task.Exception.InnerException != null ? task.Exception.InnerException.Message : task.Exception.Message;
            else if (running != null) { done = task.Result; shows = running.Outfit; Error = null; }
            task = null;
        }
        if (task == null && pending != null)
        {
            running = pending; pending = null;
            var r = running;
            task = Task.Run(() => Render(r));
        }
        return done;
    }

    // every archive in data_win64, patches first (the first one that has a file wins, like the game)
    List<string> Archives()
    {
        string data = Path.Combine(gameDir, "data_win64");
        var first = new List<string>();
        foreach (var n in new[] { "patch3", "patch2", "patch", "common" }) { var f = Path.Combine(data, n + ".fat"); if (File.Exists(f)) first.Add(f); }
        var all = new List<string>(first);
        foreach (var f in Directory.GetFiles(data, "*.fat", SearchOption.AllDirectories))
        {
            string name = Path.GetFileName(f).ToLowerInvariant();
            if (all.Exists(x => string.Equals(x, f, StringComparison.OrdinalIgnoreCase))) continue;
            if (name.StartsWith("sound") || name.StartsWith("videos") || name.StartsWith("shadersobj")) continue;
            all.Add(f);
        }
        return all;
    }

    Bitmap Render(Request r)
    {
        if (idx == null) idx = WdArchive.Index(Archives());
        if (od == null) od = OutfitData.Load(idx);
        if (cp == null) cp = new CharacterPreview(idx);
        cp.TrimCache(60);
        cp.Log.Clear();
        OutfitData.Outfit o;
        if (r.Pieces != null) { o = new OutfitData.Outfit { Name = r.Outfit }; foreach (var p in r.Pieces) if (p != null) o.Pieces.Add(p); }
        else if (!od.OutfitsByName.TryGetValue(r.Outfit, out o)) throw new Exception("This outfit isn't in your game files: " + r.Outfit);
        var batches = new List<object>();
        foreach (var pc in o.Pieces)
        {
            OutfitData.Part p;
            if (!od.Parts.TryGetValue(pc.PartKey, out p) || string.IsNullOrEmpty(p.Geo)) continue;
            if (p.Geo.IndexOf(@"\technicals\", StringComparison.OrdinalIgnoreCase) >= 0) continue;   // weapon holders: invisible in game, grey blobs here
            string model = pc.Model ?? p.DefaultModel;
            if (pc.Bone != -1) cp.AddPart(p.Geo, model, batches, pc.Bone, pc.Scale[0], pc.Scale[1], pc.Scale[2]);
            else cp.AddPart(p.Geo, model, batches);
        }
        if (batches.Count == 0) throw new Exception("Couldn't draw this outfit (no pieces found).");
        cp.FitAnchors(batches, od.HeadGeo(o));
        cp.Zoom = r.Zoom;
        return cp.RenderSmooth(batches, r.W, r.H, r.Yaw, 0, r.Zoom < 0.5 ? 3 : 2);
    }
}
