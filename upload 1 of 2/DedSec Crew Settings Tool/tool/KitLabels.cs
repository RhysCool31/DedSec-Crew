// Groups + readable names for the Settings window's outfit picker (display only: the settings file keeps the game's own
// outfit names). The group table and word fixes come from kit_labels.ps1.
using System;
using System.Collections.Generic;
using System.Text;
using System.Text.RegularExpressions;

public class KitRow { public string Name, Group, Label, Full, Sex, Gender, Search; }

public static class KitLabels
{
    static readonly Regex Suffix = new Regex(@"_(MO|FO|M|F)_(\d+)(.*)$");
    static readonly Regex Camel1 = new Regex(@"(?<=[a-z])(?=[A-Z])");
    static readonly Regex Camel2 = new Regex(@"(?<=[A-Z])(?=[A-Z][a-z])");
    static readonly Regex Seps = new Regex(@"[._\-\s]+");
    static readonly Regex AllCaps = new Regex(@"^[A-Z0-9]{2,}$");

    public static List<KitRow> Build(string[] names, string[] genders, string[] famKeys, string[] famGroups, string other,
                                     string[] rawFrom, string[] rawTo, string[] fixFrom, string[] fixTo, string[] dropWords)
    {
        var famGroup = new Dictionary<string, string>(StringComparer.Ordinal);
        for (int i = 0; i < famKeys.Length; i++) famGroup[famKeys[i]] = famGroups[i];
        var fix = new Dictionary<string, string>(StringComparer.Ordinal);
        for (int i = 0; i < fixFrom.Length; i++) fix[fixFrom[i]] = fixTo[i];
        var drop = new HashSet<string>(dropWords, StringComparer.Ordinal);

        int n = names.Length;
        var fam = new string[n]; var rest = new string[n];
        var firstWords = new Dictionary<string, HashSet<string>>();
        for (int i = 0; i < n; i++)
        {
            string s = names[i].StartsWith("W2CH_MOD_") ? names[i].Substring(9) : names[i];
            int dot = s.IndexOf('.');
            fam[i] = dot > 0 ? s.Substring(0, dot) : s;
            rest[i] = dot > 0 ? s.Substring(dot + 1) : s;
            var p = rest[i].Split('.');
            if (p.Length > 1) { HashSet<string> set; if (!firstWords.TryGetValue(fam[i], out set)) firstWords[fam[i]] = set = new HashSet<string>(); set.Add(p[0]); }
        }

        var rows = new List<KitRow>(n);
        for (int i = 0; i < n; i++)
        {
            string group;
            if (!famGroup.TryGetValue(fam[i], out group)) group = other;
            if (fam[i] == "fac_dedsec" && rest[i].StartsWith("Protester")) group = "DedSec: protesters";
            if (names[i].Contains("CrewMilitant")) group = "DedSec: your crew's gear";
            if (names[i].Contains("CrewCustom.")) group = "DedSec: your designs";

            string r = rest[i];
            var p = r.Split('.');
            HashSet<string> fw;
            if (p.Length > 1 && firstWords.TryGetValue(fam[i], out fw) && fw.Count == 1) r = string.Join(".", p, 1, p.Length - 1);

            string sex = "", who = "", tail = ""; int num = 0;
            var m = Suffix.Match(r);
            if (m.Success)
            {
                string code = m.Groups[1].Value;
                sex = code.Substring(0, 1);
                who = code == "M" ? "man" : code == "F" ? "woman" : code == "MO" ? "man, heavier" : "woman, heavier";
                num = int.Parse(m.Groups[2].Value);
                tail = m.Groups[3].Value;
                r = r.Substring(0, m.Index);
            }
            if (tail.Length > 0) r += " " + tail;
            for (int k = 0; k < rawFrom.Length; k++) r = r.Replace(rawFrom[k], rawTo[k]);

            // words of the group label are not repeated in the name ("Tech: Nudle" + "Nudle nerdcore" -> "Nerdcore")
            var groupWords = new HashSet<string>(StringComparer.Ordinal);
            foreach (var w in Seps.Split(group.ToLowerInvariant().Replace(":", " ").Replace("(", " ").Replace(")", " "))) if (w.Length > 0) groupWords.Add(w);

            string t = Camel2.Replace(Camel1.Replace(r, " "), " ");
            var words = new List<string>();
            foreach (var w0 in Seps.Split(t))
            {
                if (w0.Length == 0) continue;
                string l = w0.ToLowerInvariant();
                if (drop.Contains(l)) continue;
                string w = fix.ContainsKey(l) ? fix[l] : AllCaps.IsMatch(w0) ? w0 : l;
                if (words.Count > 0 && string.Equals(words[words.Count - 1], w, StringComparison.OrdinalIgnoreCase)) continue;   // "hipster hipster"
                words.Add(w);
            }
            if (words.Count > 1) { var kept = words.FindAll(w => !groupWords.Contains(w.ToLowerInvariant())); if (kept.Count > 0) words = kept; }
            if (words.Count >= 2 && words.Count % 2 == 0)   // "boho girls boho girls" -> "boho girls"
            {
                int h = words.Count / 2; bool same = true;
                for (int k = 0; k < h; k++) if (!string.Equals(words[k], words[k + h], StringComparison.OrdinalIgnoreCase)) { same = false; break; }
                if (same) words = words.GetRange(0, h);
            }
            string text = words.Count > 0 ? string.Join(" ", words) : "Outfit";
            text = char.ToUpperInvariant(text[0]) + text.Substring(1);

            if (sex.Length == 0 && (genders[i] == "M" || genders[i] == "F")) sex = genders[i];
            string label = who.Length > 0 ? text + ", " + who + " " + num : text;
            rows.Add(new KitRow { Name = names[i], Group = group, Label = label, Sex = sex, Gender = genders[i] });
        }

        // the names must be unique (they are what the lists show): number the repeats
        rows.Sort((a, b) => { int c = string.CompareOrdinal(a.Group, b.Group); if (c != 0) return c; c = string.CompareOrdinal(a.Label, b.Label); return c != 0 ? c : string.CompareOrdinal(a.Name, b.Name); });
        var seen = new Dictionary<string, int>();
        foreach (var row in rows)
        {
            string key = row.Group + "\n" + row.Label;
            int c;
            if (seen.TryGetValue(key, out c)) { seen[key] = c + 1; row.Label = row.Label + " (" + (c + 1) + ")"; } else seen[key] = 1;
            row.Full = row.Group + " - " + row.Label;
            row.Search = (row.Name + " " + row.Group + " " + row.Label).ToLowerInvariant();
        }
        // display order inside a group: by label, numbers in number order ("woman 2" before "woman 10")
        rows.Sort((a, b) => { int c = string.CompareOrdinal(a.Group, b.Group); return c != 0 ? c : NaturalCompare(a.Label, b.Label); });
        return rows;
    }

    static readonly Regex Digits = new Regex(@"\d+|\D+");
    public static int NaturalCompare(string a, string b)
    {
        var ma = Digits.Matches(a); var mb = Digits.Matches(b);
        for (int i = 0; i < ma.Count && i < mb.Count; i++)
        {
            string x = ma[i].Value, y = mb[i].Value;
            int c;
            if (char.IsDigit(x[0]) && char.IsDigit(y[0])) { c = long.Parse(x).CompareTo(long.Parse(y)); }
            else c = string.Compare(x, y, StringComparison.OrdinalIgnoreCase);
            if (c != 0) return c;
        }
        return ma.Count.CompareTo(mb.Count);
    }
}
