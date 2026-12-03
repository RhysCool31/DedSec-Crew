// Character maker: the crew's own designed outfits (CrewCustom.Design_M_01..05 / Design_F_01..05 in our patch).
// Each design outfit has 13 fixed places ("slots") in a fixed order; the settings tool swaps the pieces in place
// (every value keeps its size), so patch3 is never rebuilt. Read and write logic shared by the window and the engine.
//
// Slot layout of a design outfit (Parts list, same order in PartsSet):
//   0 body  1 head  2 hair  3 beard  4 top  5 over  6 legs  7 feet  8 hands  9 hat  10 face  11 extra  12 snapper
// hat + face are pinned to the Head bone (so any hat sits on the head); head carries the face pose files.
// An empty optional slot repeats a piece the outfit already wears ("filler"): a doubled piece worked in game
// (character test 1); an empty piece made people invisible (test 1 men), so empty pieces are never used.
using System;
using System.Collections.Generic;
using System.Text;
using System.Text.RegularExpressions;

public static class Designs
{
    public class Slot { public string Id, Label; public bool Required, Pinned, Head, Fixed; }
    public static readonly Slot[] Slots = {
        new Slot { Id = "body",  Label = "Body and skin", Required = true },
        new Slot { Id = "head",  Label = "Face",          Required = true, Head = true },
        new Slot { Id = "hair",  Label = "Hair" },
        new Slot { Id = "beard", Label = "Beard" },
        new Slot { Id = "top",   Label = "Top",           Required = true },
        new Slot { Id = "over",  Label = "Vest / jacket" },
        new Slot { Id = "legs",  Label = "Trousers",      Required = true },
        new Slot { Id = "feet",  Label = "Shoes",         Required = true },
        new Slot { Id = "hands", Label = "Gloves" },
        new Slot { Id = "hat",   Label = "Hat",           Pinned = true },
        new Slot { Id = "face",  Label = "Face item",     Pinned = true },
        new Slot { Id = "extra", Label = "Accessory" },
        new Slot { Id = "snap",  Label = "Weapon holder", Required = true, Fixed = true },
    };
    public const int SlotCount = 13;
    static readonly int[] FillerChain = { 7, 6, 4, 0 };   // empty slot -> repeat shoes, then trousers, top, body
    public const string KitPrefix = "W2CH_MOD_fac_dedsec.CrewCustom.Design_";

    // ---------- which slot a part goes in ----------
    static readonly Regex BeardWords = new Regex("beard|moustache|mustache|goatee|stubble|sideburn|chinstrap|soulpatch", RegexOptions.IgnoreCase);
    static readonly Regex FaceWords = new Regex("glass|mask|scarf\\w*face|bandana|balaclava|goggle|sunglass|eyepatch|_face|bandage|respirator", RegexOptions.IgnoreCase);
    static readonly Regex HatWords = new Regex("helmet|hat|cap|beanie|hood|headband|headphone|beret|visor|earmuff|durag|turban", RegexOptions.IgnoreCase);
    static readonly Regex Kind = new Regex(@"^W2CH_PAR_([a-z]+)_(m|f|u|ma|fa)_([a-z]+)\.", RegexOptions.IgnoreCase);

    // slot index for a part on a body of this gender ('M' / 'F'), or -1. Clothes go by kind only (the crew women wear the
    // men's army boots, proven in game); whether a piece suits a body is decided by real outfits wearing it (catalogue).
    public static int SlotOf(OutfitData.Part p, char g)
    {
        if (p == null || p.Name == null || p.Geo == null) return -1;
        string geo = p.Geo.ToLowerInvariant(), gl = g == 'M' ? "m" : "f";
        if (Regex.IsMatch(geo, @"\\body_parts\\(male|female)\\body_" + gl + @"_full\.xbg$")) return 0;
        if (Regex.IsMatch(geo, @"\\heads\\body_" + gl + @"_head\.xbg$") && !p.Name.ToLowerInvariant().Contains("empty")) return 1;
        if (p.Name.Contains("Technicals.Snapper") && p.Name.Contains(g == 'M' ? ".Male2Hand" : ".Female2Hand")) return 12;
        var m = Kind.Match(p.Name);
        if (!m.Success) return -1;
        string a = m.Groups[1].Value.ToLowerInvariant(), b = m.Groups[3].Value.ToLowerInvariant(), rest = p.Name.Substring(m.Length);
        if (a == "body") return -1;
        if (a == "hair" && b == "hea") return BeardWords.IsMatch(rest) ? 3 : 2;
        if (a == "fill" && b == "tor") return 4;
        if (a == "avat" && b == "tor") return 4;   // Marcus's shop clothes
        if ((a == "spec" || a == "acce") && b == "tor") return 5;
        if ((a == "fill" || a == "spec" || a == "avat") && b == "leg") return 6;
        if ((a == "fill" || a == "spec" || a == "avat") && b == "fee") return 7;
        if ((a == "fill" || a == "spec" || a == "avat") && b == "arm") return 8;
        if (a == "acce" && b == "hea") return HatWords.IsMatch(rest) ? 9 : FaceWords.IsMatch(rest) ? 10 : 9;   // a helmet with goggles is a hat
        if (a == "acce" && (b == "arm" || b == "leg" || b == "nec" || b == "han" || b == "bel")) return 11;
        return -1;
    }

    static readonly Regex ModelForm = new Regex(@"^graphics\\models\\0x[0-9a-f]{16}\.model$", RegexOptions.IgnoreCase);
    public static bool GoodModel(string m) { return m != null && ModelForm.IsMatch(m); }
    public static string ModelHex(string m) { return m.Substring(m.Length - 22, 16).ToUpperInvariant(); }
    public static string ModelPath(string hex) { return @"graphics\models\0x" + hex.ToLowerInvariant() + ".model"; }

    // ---------- the catalogue: pieces per gender and slot ----------
    public class Item
    {
        public ulong Key; public string Name, Label; public int Slot, Uses;
        public List<string> Models = new List<string>();          // colour versions (model paths), most used first
        public OutfitData.Piece Donor;                            // how real outfits wear it (pose, pin)
    }
    public class Catalog
    {
        public Dictionary<char, List<Item>[]> BySlot = new Dictionary<char, List<Item>[]>();
        public Dictionary<string, Item> ByKey = new Dictionary<string, Item>();   // "M:key" -> item
        public Item Find(char g, ulong key) { Item i; ByKey.TryGetValue(g + ":" + key.ToString("X16"), out i); return i; }
    }

    // ---------- readable names ----------
    // The game's piece names are a garment word + number, then style words run together:
    // "fill_m_tor_hoodie01_hooddownwideopentshirtin" -> "Hoodie 1 (hood down, wide open, T-shirt, tucked in)".
    // Nouns: the first word; Words: the style words (longest match wins when they're run together).
    static readonly Dictionary<string, string> Nouns = Table(
        // tops
        "coatlong=Long coat|dressmini=Mini dress|fleece=Fleece|hoodie=Hoodie|shirt=Shirt|tshirt=T-shirt|polo=Polo shirt|overshirt=Overshirt|sweater=Sweater|jersey=Jersey|" +
        "jacketsuit=Suit jacket|jacketperfecto=Leather jacket|windbreaker=Windbreaker|tshirtoversized=Oversized T-shirt|jacket=Jacket|jacketgoose=Puffer jacket|brarunning=Sports bra|" +
        "jacketbiker=Biker jacket|croptop=Crop top|corset=Corset|waistcoat=Waistcoat|blousebohemian=Boho blouse|jacketbeatup=Worn jacket|cholo=Cholo shirt|cholotshirt=Cholo T-shirt|" +
        "shirtmilitary=Military shirt|armor=Armour vest|jacketmarine=Navy jacket|tanktop=Tank top|tie=Tie|relax=Loose top|" +
        // vests, bags, jackets on top
        "necklace=Necklace|backpacklight=Small backpack|backpackheavy=Big backpack|backpackjammer=Jammer backpack|police=Police vest|bdsm=Leather harness|jacketsilk=Silk jacket|" +
        "bagmessenger=Messenger bag|scarf=Scarf|jacketreflective=Hi-vis jacket|camera=Camera|accesscard=ID badge|patches=Patches|coattrash=Scruffy coat|bagshoulder=Shoulder bag|" +
        "apron=Apron|sweaterripped=Ripped sweater|jackettactical=Tactical jacket|bagyoga=Yoga bag|keffieh=Keffiyeh|lifevest=Life vest|bulletproof=Bulletproof vest|chainbra=Chain top|" +
        "firefighter=Firefighter jacket|sleepingbag=Sleeping bag|beltgrenadier=Grenade belt|lightvestsecurity=Security vest|dslr=Camera (DSLR)|nudlecamera=Nudle camera|kungfu=Kung fu top|" +
        "taichi=Tai chi top|ruban=Ribbon|cowl=Cowl|zardoz=Bandolier|" +
        // legs
        "jeans=Jeans|pantscargo=Cargo trousers|pantspleated=Pleated trousers|jeanskinny=Skinny jeans|pantskhaki=Khakis|overall=Overalls|pantstrack=Track pants|pantsharem=Harem pants|" +
        "skirtbroomstick=Long skirt|pantsyoga=Yoga pants|skirtstraight=Straight skirt|pantsbaggy=Baggy trousers|skirtflare=Flared skirt|swimsuit=Swimsuit|waders=Waders|" +
        "pantslousy=Scruffy trousers|pantstactical=Tactical trousers|boxer=Boxers|brief=Briefs|thong=Thong|" +
        // feet
        "sandals=Sandals|sneakersretro=Retro trainers|shoesarmy=Army boots|bootscowboy=Cowboy boots|bootssexy=Heeled boots|bootspatrol=Patrol boots|sneakersskate=Skate shoes|clogs=Clogs|" +
        "shoessafety=Safety shoes|boothiking=Hiking boots|sneakersbasket=Basketball trainers|shoesdress=Dress shoes|ballerinas=Ballet flats|sneakersrunning=Running trainers|shoesoxford=Oxfords|" +
        "bootsrain=Rain boots|sandalsheels=Heeled sandals|bootscomfy=Comfy boots|flipflop=Flip-flops|sneakerscampus=Campus trainers|loafers=Loafers|barefoot=Barefoot|sandalspool=Pool sliders|" +
        "bootschukka=Chukka boots|sneakersbeatup=Worn trainers|mule=Mules|" +
        // hands, hats, face, extras
        "glovesworking=Work gloves|glovessafety=Safety gloves|glovesfitted=Fitted gloves|" +
        "helmetmotorcycle=Motorbike helmet|headphones=Headphones|capbaseball=Baseball cap|beanie=Beanie|hatsun=Sun hat|visor=Visor|beret=Beret|hatbucket=Bucket hat|hattop=Top hat|" +
        "hatfedora=Fedora|helmetconstruct=Hard hat|newera=Fitted cap|beanieslouchy=Slouchy beanie|capbreton=Breton cap|headscarf=Headscarf|truckercrown=Trucker cap|peruvian=Peruvian hat|" +
        "helmetfirefight=Firefighter helmet|bluetooth=Earpiece|receptionist=Headset|helmettactical=Tactical helmet|capflat=Flat cap|headsetvr=VR headset|hatpolice=Police cap|cap=Cap|" +
        "capcadet=Cadet cap|boater=Boater|helmetspace=Space helmet|headband=Headband|hoodmorph=Hood|bandlarge=Headband|bandthin=Thin headband|banddouble=Double headband|foulard=Head scarf|" +
        "pagne=Head wrap|baseball=Baseball cap|" +
        "glasses=Glasses|maskflu=Flu mask|gogglestactical=Tactical goggles|mask=Mask|eyepatch=Eye patch|maskanimal=Animal mask|maskdefalt=Mask|" +
        "watch=Watch|toolbelt=Tool belt|sweaterlayer=Sweater round the waist|sockslong=Long socks|" +
        // hair and beards
        "choppy=Choppy|dirty=Scruffy|natural=Natural|layeredsideswept=Layered, swept to the side|lumber=Lumberjack|messy=Messy|old=Old-school|wedge=Wedge|bob=Bob|pixie=Pixie|" +
        "sidepart=Side parting|afro=Afro|mushroom=Bowl cut|classic=Classic|fringe=Fringe|straight=Straight|curly=Curly|shaved=Shaved|bald=Bald|braid=Braid|ponytail=Ponytail|" +
        "pigtails=Pigtails|combover=Comb-over|spiky=Spiky|beard=Beard|" +
        // Marcus's shop / reward clothes
        "hatsupporter=Supporter hat|hatparty=Party hat|capnewsboy=Newsboy cap|capbandana=Bandana cap|shirtgarage=Garage shirt|bootsarmy=Army boots|" +
        "jacketbaseball=Baseball jacket|bombersweater=Bomber sweater|shortleggings=Shorts over leggings|sneakersbasket=Basketball trainers|sneakers=Trainers|sneakersbaskt=Basketball trainers|" +
        "jacketseventies=Seventies jacket|hoodieglitch=Glitch hoodie|shirtprison=Prison shirt|shirtwork=Work shirt|" +
        "jeanskinny=Skinny jeans|pantstrack=Track pants|pantskhaki=Khakis|earbuds=Earbuds|laptopbag=Laptop bag|poncho=Poncho|wetsuit=Wetsuit|gown=Gown|zentai=Full-body suit|mascotcrab=Crab mascot suit");
    static readonly Dictionary<string, string> Words = Table(
        "regular=|low=low|wide=wide|over=over|in=tucked in|open=open|closed=closed|" +
        "sleeveshort=short sleeves|sleevesshort=short sleeves|sleevelong=long sleeves|sleeveslong=long sleeves|longsleeves=long sleeves|sleevemedium=half sleeves|sleevesmedium=half sleeves|" +
        "sleevemid=half sleeves|sleeveless=sleeveless|sleevesless=sleeveless|sleeveup=sleeves rolled up|sleevesup=sleeves rolled up|sleevexsfit=tight sleeves|" +
        "hoodup=hood up|hooddown=hood down|wideopen=wide open|tshirt=T-shirt|overshirt=overshirt|tanktop=tank top|neckcrew=crew neck|vshirt=V-neck|v=V-neck|poppedcollar=popped collar|" +
        "collarup=collar up|tactical=tactical|label=label|strapless=strapless|cami=cami|crop=crop|camicrop=crop cami|studs=studs|studded=studded|oversized=oversized|fit=fitted|" +
        "belt=belt|suspenders=braces|cuffs=cuffs|cuff=cuffs|pocket=pocket|pockets=pockets|sidepockets=side pockets|frontpockets=front pockets|fancy=fancy|waisthigh=high waist|waistlow=low waist|" +
        "skinny=skinny|slim=slim|bootcut=bootcut|knees=to the knee|3quarters=three-quarter|3quarter=three-quarter|high=high|hitop=high-top|lowtop=low-top|lace=laces|laces=laces|" +
        "velcro=velcro|heels=heels|socks=socks|fur=fur|rolled=rolled up|padded=padded|simple=plain|full=full|medium=medium|long=long|short=short|spike=spiky|spikefull=spiky, full|" +
        "spikemedium=spiky, medium|bun=bun|loose=loose|bandana=bandana|ponydreads=dreads in a ponytail|rooster=quiff|squarelong=long square|squareshort=short square|" +
        "aviator=aviator|rimless=rimless|roundslim=round, thin|roundthick=round, thick|rectangle=rectangular|oval=oval|sport=sport|clubmaster=clubmaster|shield=shield|wrap=wraparound|" +
        "cateye=cat-eye|30d=3D|onears=on-ear|overears=over-ear|roundsport=round sport|squaresmart=square|hexdigital=digital|roundanalog=round|light=light|heavy=heavy|small=small|" +
        "large=large|twostraps=two straps|onestrap=one strap|half=half|retro=retro|skate=skate|casual=casual|compact=compact|security=security|flat=flat|cross=cross-body|" +
        "whaler=whaler|vandyck=Van Dyke|handlebar=handlebar moustache|goatee=goatee|imperial=imperial|mustache=moustache|ducktail=ducktail|fumanchu=Fu Manchu|muttonchops=mutton chops|" +
        "hat=under a hat|dirt=dirty|wavy=wavy|newera=fitted|crown=crown|brim=brim|widebrim=wide brim|truckercrown=trucker|left=left|right=right|back=back|double=double|thin=thin|" +
        "relax=relaxed|tie=tie|work=work|summer=summer|pointy=pointy|strap=strap|straps=straps|mesh=mesh|leather=leather|denim=denim|ripped=ripped|torn=ripped|beatup=worn|" +
        "vneck=V-neck|neck=|boatneck=boat neck|sleevexs=very short sleeves|tuckedin=tucked in|tucked=tucked in|hi=|zipper=zip|elbowpatch=elbow patches|earprotection=ear defenders|" +
        "dresscleavage=low neckline|cleavage=low neckline|headlight=head torch|google=goggles|transparent=see-through|hijab=hijab|bow=bow|yoke=yoke|toolstrap=tool strap|tool=tool|" +
        "band=band|cross=cross|wideopenhooddown=wide open, hood down|nohood=no hood|tank=tank top|buttonedup=buttoned up|gringo=gringo|sidebutton=side button|gogglesoff=goggles off|" +
        "ulc=|dlc=|reward=|gold=gold|blackops=black ops|englishman=Englishman|jester=jester|basketball=basketball|oakland=Oakland|tbone=T-Bone|defalt=Defalt|" +
        "outfit=|prisoner=prisoner|wkz=|seventies=|diamond=diamond|clara=Clara|punk=punk|" +
        "tezcas=Tezcas|580s=580s|dedsec=DedSec|white=white|black=black|blue=blue|red=red|green=green|grey=grey|brown=brown|shiny=shiny|side=side|fresh=fresh|police=police");
    static readonly Dictionary<string, string> Peoples = Table("cau=White|lat=Latino|asi=East Asian|nub=Black|ind=South Asian|ara=Middle Eastern");
    static readonly Dictionary<string, string> Ages = Table("y=young|m=middle-aged|o=older");

    static Dictionary<string, string> Table(string s)
    {
        var d = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        foreach (var kv in s.Split('|')) { int e = kv.IndexOf('='); d[kv.Substring(0, e)] = kv.Substring(e + 1); }
        return d;
    }

    // split run-together words using a word list (longest match first); unknown runs are kept as they are
    static List<string> Split(string s)
    {
        var o = new List<string>();
        int i = 0; var unknown = new StringBuilder();
        while (i < s.Length)
        {
            string best = null;
            for (int len = Math.Min(24, s.Length - i); len >= 1; len--)
            {
                string piece = s.Substring(i, len);
                if (Words.ContainsKey(piece) || (len > 2 && Nouns.ContainsKey(piece))) { best = piece; break; }
            }
            if (best == null || (best.Length == 1 && !char.IsUpper(s[i]) && unknown.Length > 0)) { unknown.Append(s[i]); i++; continue; }
            if (unknown.Length > 0) { o.Add(unknown.ToString()); unknown.Clear(); }
            o.Add(best); i += best.Length;
        }
        if (unknown.Length > 0) o.Add(unknown.ToString());
        return o;
    }
    static string Say(string w)
    {
        string t;
        if (w.Length == 1 && char.IsUpper(w[0])) return "style " + w;
        if (Words.TryGetValue(w, out t)) return t;
        if (Nouns.TryGetValue(w, out t)) return t.ToLowerInvariant();
        return Regex.IsMatch(w, @"^\d+$") ? "" : w.ToLowerInvariant();
    }
    static string Cap(string s) { return s.Length > 0 ? char.ToUpperInvariant(s[0]) + s.Substring(1) : s; }

    // readable name of a piece (shown in the character maker's lists; the settings file keeps the game's ids)
    public static string Label(OutfitData.Part p)
    {
        string n = p.Name; int dot = n.LastIndexOf('.'); if (dot >= 0) n = n.Substring(dot + 1);
        // street-people parts are often named "JacketBeatup01_Shirt_3": the shape's file name says it better
        if (!Regex.IsMatch(n, @"^(fill|spec|acce|hair|body|avat)_", RegexOptions.IgnoreCase) && p.Geo != null) n = System.IO.Path.GetFileNameWithoutExtension(p.Geo);
        bool shop = n.StartsWith("avat_", StringComparison.OrdinalIgnoreCase);
        // faces: body_m_head_ara_y222 -> "Face 3 - Middle Eastern, young"
        var mh = Regex.Match(n, @"^body_[mf]\w*_head_([a-z]+)_([a-z])(\d)\d*", RegexOptions.IgnoreCase);
        if (mh.Success)
        {
            string who, age;
            Peoples.TryGetValue(mh.Groups[1].Value, out who); Ages.TryGetValue(mh.Groups[2].Value, out age);
            return string.Format("Face {0} - {1}{2}", int.Parse(mh.Groups[3].Value) + 1, who ?? mh.Groups[1].Value, age != null ? ", " + age : "");
        }
        // bodies: body_ma_full01_ara -> "Skin: Middle Eastern"; body_m_full -> "Standard"
        var mb = Regex.Match(n, @"^body_[mf]\w*_full\d*(?:_([a-z]+))?$", RegexOptions.IgnoreCase);
        if (mb.Success)
        {
            string who = null; if (mb.Groups[1].Success) Peoples.TryGetValue(mb.Groups[1].Value, out who);
            return mb.Groups[1].Success ? "Skin: " + (who ?? mb.Groups[1].Value) : "Standard";
        }
        n = Regex.Replace(n, @"^(fill|spec|acce|hair|body|avat)_(m|f|u|ma|fa|mul)_(\w+?)_", "", RegexOptions.IgnoreCase);
        var tokens = new List<string>(n.Split(new[] { '_' }, StringSplitOptions.RemoveEmptyEntries));
        if (tokens.Count == 0) return p.Name;
        // the first word: garment + number
        var m0 = Regex.Match(tokens[0], @"^([A-Za-z]+?)(\d*)$");
        string first = m0.Success ? m0.Groups[1].Value : tokens[0];
        string num = m0.Success && m0.Groups[2].Value.Length > 0 ? " " + int.Parse(m0.Groups[2].Value) : "";
        string noun;
        if (!Nouns.TryGetValue(first, out noun)) noun = Cap(string.Join(" ", Split(first).ConvertAll(w => { string t; return Nouns.TryGetValue(w, out t) ? t.ToLowerInvariant() : Say(w); }).FindAll(x => x.Length > 0).ToArray()));
        var desc = new List<string>();
        for (int i = 1; i < tokens.Count; i++)
        {
            string tk = Regex.Replace(tokens[i], @"\d+$", "");
            if (tk.Length == 0) continue;
            foreach (var w in Split(tk)) { string s = Say(w); if (s.Length > 0 && !desc.Contains(s) && !string.Equals(s, noun, StringComparison.OrdinalIgnoreCase)) desc.Add(s); }
        }
        string label = (noun.Length > 0 ? noun : Cap(first)) + num;
        if (desc.Count > 0) label += " (" + string.Join(", ", desc.ToArray()) + ")";
        if (shop) label += " - Marcus's";
        return label;
    }

    public static Catalog BuildCatalog(OutfitData od)
    {
        var cat = new Catalog();
        var stats = new Dictionary<string, Item>();
        var modelUse = new Dictionary<string, Dictionary<string, int>>();
        var donorScore = new Dictionary<string, int>();
        foreach (var o in od.Outfits.Values)
        {
            if (o.Name == null || o.Name.Contains("CrewCustom.") || o.Name.StartsWith("_") || o.Name.Contains("DONOTUSE")) continue;
            char g = '?';
            foreach (var pc in o.All) { OutfitData.Part bp; if (od.Parts.TryGetValue(pc.PartKey, out bp) && bp.Geo != null) { string geo = bp.Geo.ToLowerInvariant(); if (geo.EndsWith(@"\body_m_full.xbg")) g = 'M'; else if (geo.EndsWith(@"\body_f_full.xbg")) g = 'F'; } }
            if (g == '?') continue;
            foreach (var pc in o.All)
            {
                OutfitData.Part p;
                if (!od.Parts.TryGetValue(pc.PartKey, out p)) continue;
                int slot = SlotOf(p, g);
                if (slot < 0) continue;
                if (pc.Facial == null || pc.Facial.Length != 8) continue;
                if (Slots[slot].Head) { if (pc.PoseText == null || pc.PoseId == null || pc.PoseId.Length != 4 || pc.PosePath == null || pc.PosePath.Length != 8) continue; }
                else if (pc.PoseText != null) continue;                     // pieces with a pose file only fit the face slot
                string key = g + ":" + p.Key.ToString("X16");
                Item it;
                if (!stats.TryGetValue(key, out it)) { it = new Item { Key = p.Key, Name = p.Name, Label = Label(p), Slot = slot }; stats[key] = it; modelUse[key] = new Dictionary<string, int>(); }
                it.Uses++;
                if (GoodModel(pc.Model)) { int u; modelUse[key].TryGetValue(pc.Model.ToLowerInvariant(), out u); modelUse[key][pc.Model.ToLowerInvariant()] = u + 1; }
                // donor: for pinned slots prefer a wearer pinned to the head; otherwise the first seen
                int score = Slots[slot].Pinned ? (pc.BoneText != null && Encoding.ASCII.GetString(pc.BoneText).StartsWith("Head") ? 2 : 1) : 1;
                int best; donorScore.TryGetValue(key, out best);
                if (score > best) { it.Donor = pc; donorScore[key] = score; }
            }
        }
        foreach (char g in new[] { 'M', 'F' })
        {
            var lists = new List<Item>[SlotCount];
            for (int s = 0; s < SlotCount; s++) lists[s] = new List<Item>();
            cat.BySlot[g] = lists;
        }
        // every colour / pattern version of each shape: the game keeps a separate part per colour for street people
        // (collections), so the parts library knows far more versions than the fixed outfits wear
        var geoModels = new Dictionary<string, List<string>>(StringComparer.OrdinalIgnoreCase);
        foreach (var gp in od.Parts.Values)
        {
            if (string.IsNullOrEmpty(gp.Geo)) continue;
            List<string> l; if (!geoModels.TryGetValue(gp.Geo, out l)) { l = new List<string>(); geoModels[gp.Geo] = l; }
            var all = new List<string>(gp.Models); if (gp.DefaultModel != null) all.Insert(0, gp.DefaultModel);
            foreach (var mm in all) if (GoodModel(mm)) { string mp = ModelPath(ModelHex(mm)); if (!l.Exists(x => string.Equals(x, mp, StringComparison.OrdinalIgnoreCase))) l.Add(mp); }
        }
        var covered = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        foreach (var kv in stats)
        {
            char g = kv.Key[0];
            var it = kv.Value;
            OutfitData.Part p = od.Parts[it.Key];
            var used = new List<KeyValuePair<string, int>>(modelUse[kv.Key]);
            used.Sort((a, b) => b.Value.CompareTo(a.Value));
            foreach (var u in used) it.Models.Add(ModelPath(ModelHex(u.Key)));
            foreach (var m in p.Models) if (GoodModel(m) && !it.Models.Exists(x => string.Equals(x, m, StringComparison.OrdinalIgnoreCase))) it.Models.Add(ModelPath(ModelHex(m)));
            List<string> more;
            if (p.Geo != null && geoModels.TryGetValue(p.Geo, out more)) foreach (var m in more) if (!it.Models.Exists(x => string.Equals(x, m, StringComparison.OrdinalIgnoreCase))) it.Models.Add(m);
            if (it.Models.Count == 0) continue;
            cat.BySlot[g][it.Slot].Add(it);
            cat.ByKey[kv.Key] = it;
            if (p.Geo != null) covered.Add(p.Geo);
        }
        // shapes no fixed outfit wears (street-people clothes, Marcus's shop clothes, unisex accessories): one piece per
        // shape, on the bodies its folder is made for. Not faces or bodies (those need a real wearer's face data).
        foreach (var p in od.Parts.Values)
        {
            if (string.IsNullOrEmpty(p.Geo) || covered.Contains(p.Geo)) continue;
            string geo = p.Geo.ToLowerInvariant();
            if (!geo.StartsWith(@"graphics\characters\wd2\") || Regex.IsMatch(geo, @"overweight|zlegacy|\\technicals\\|\\animals\\|\\templates\\|\\persons_of_interest\\|_mo_|_fo_")) continue;
            string file = System.IO.Path.GetFileName(geo);
            List<string> models; if (!geoModels.TryGetValue(p.Geo, out models) || models.Count == 0) continue;
            bool added = false;
            foreach (char g in new[] { 'M', 'F' })
            {
                bool fits = g == 'M' ? (geo.Contains(@"\male\") || geo.Contains(@"\male_avatar\") || geo.Contains(@"\unisex\") || Regex.IsMatch(file, @"^\w+?_(m|ma|u)_"))
                                     : (geo.Contains(@"\female\") || geo.Contains(@"\unisex\") || Regex.IsMatch(file, @"^\w+?_(f|fa|u)_"));
                if (!fits) continue;
                int slot = SlotOf(p, g);
                if (slot < 2 || slot == 12) continue;
                string key = g + ":" + p.Key.ToString("X16");
                if (cat.ByKey.ContainsKey(key)) continue;
                var it = new Item { Key = p.Key, Name = p.Name, Label = Label(p), Slot = slot };
                it.Models.AddRange(models);
                cat.BySlot[g][slot].Add(it); cat.ByKey[key] = it; added = true;
            }
            if (added) covered.Add(p.Geo);
        }
        foreach (var lists in cat.BySlot.Values) foreach (var l in lists)
        {
            l.Sort((a, b) => string.Compare(a.Label, b.Label, StringComparison.OrdinalIgnoreCase));
            // two pieces with the same readable name: say which cut it is (men's / women's), then number what's left,
            // so the list never shows the same line twice
            for (int pass = 0; pass < 2; pass++)
            {
                l.Sort((a, b) => string.Compare(a.Label, b.Label, StringComparison.OrdinalIgnoreCase));
                for (int i = 0; i < l.Count; )
                {
                    int j = i + 1; while (j < l.Count && string.Equals(l[j].Label, l[i].Label, StringComparison.OrdinalIgnoreCase)) j++;
                    if (j - i > 1) for (int k = i; k < j; k++)
                    {
                        // (faces and bodies have no "cut": two faces with the same name just get a number)
                        if (pass == 0) { string nm = l[k].Name.ToLowerInvariant(); if (nm.Contains("_head_") || nm.Contains("_full")) continue; l[k].Label += nm.Contains("_f_") ? " (women's cut)" : nm.Contains("_m_") ? " (men's cut)" : ""; }
                        else l[k].Label += " #" + (k - i + 1);
                    }
                    i = j;
                }
            }
        }
        return cat;
    }

    // ---------- a design as text (the settings file line) ----------
    // 13 entries split by ';' - "partkey:model" (16 hex each, model = the 0x... in the .model name) or "-" for empty
    public class Choice { public ulong Key; public string Model; }
    public static Choice[] ParseSpec(string s)
    {
        var p = s.Split(';');
        if (p.Length != SlotCount) throw new Exception("a design needs " + SlotCount + " places, this one has " + p.Length);
        var o = new Choice[SlotCount];
        for (int i = 0; i < SlotCount; i++)
        {
            string t = p[i].Trim();
            if (t == "-" || t.Length == 0) continue;
            var kv = t.Split(':');
            if (kv.Length != 2 || kv[0].Length != 16 || kv[1].Length != 16) throw new Exception("place " + (i + 1) + " isn't readable: " + t);
            o[i] = new Choice { Key = Convert.ToUInt64(kv[0], 16), Model = ModelPath(kv[1]) };
        }
        return o;
    }
    public static string FormatSpec(Choice[] c)
    {
        var sb = new StringBuilder();
        for (int i = 0; i < SlotCount; i++)
        {
            if (i > 0) sb.Append(';');
            if (c[i] == null) sb.Append('-'); else sb.Append(c[i].Key.ToString("X16")).Append(':').Append(ModelHex(c[i].Model));
        }
        return sb.ToString();
    }

    // ---------- where a design outfit's values are inside graphickit_models.lib ----------
    public class Pos { public int At, Len; }
    public class SlotPos { public Pos Part, Facial, ModelText, ModelHash, PoseId, PoseText, PosePath, BoneText, Bone, Trans, Rot, Scale, SetPart; }
    public class Kit { public string Name; public char Gender; public int Number; public ulong Key; public SlotPos[] Slots; }

    class Node { public uint Hash; public Dictionary<uint, Pos> Vals = new Dictionary<uint, Pos>(); public List<Node> Children = new List<Node>(); public int Linked; }

    class Walker
    {
        readonly byte[] d; public int pos;
        public Walker(byte[] data, int start) { d = data; pos = start; }
        uint Count(out bool link) { byte b = d[pos++]; link = false; if (b < 0xFE) return b; link = b == 0xFE; uint v = BitConverter.ToUInt32(d, pos); pos += 4; return v; }
        public Node Obj(bool keep)
        {
            bool link;
            uint children = Count(out link);
            if (link) { return keep ? new Node { Linked = 1 } : null; }
            var n = keep ? new Node() : null;
            uint hash = BitConverter.ToUInt32(d, pos); pos += 4;
            if (keep) n.Hash = hash;
            uint values = Count(out link);
            for (uint i = 0; i < values; i++)
            {
                uint h = BitConverter.ToUInt32(d, pos); pos += 4;
                uint size = Count(out link);
                if (link) { if (keep) n.Linked++; continue; }
                if (keep) n.Vals[h] = new Pos { At = pos, Len = (int)size };
                pos += (int)size;
            }
            for (uint i = 0; i < children; i++) { var c = Obj(keep); if (keep) n.Children.Add(c); }
            return n;
        }
        // a top-level outfit: keep it only if its name says it's a design
        public Node Kit(out string name)
        {
            int start = pos; name = null;
            bool link;
            uint children = Count(out link);
            if (link) return null;
            pos += 4;
            uint values = Count(out link);
            for (uint i = 0; i < values; i++)
            {
                uint h = BitConverter.ToUInt32(d, pos); pos += 4;
                uint size = Count(out link);
                if (link) continue;
                if (h == OutfitData.Crc32("text_hidName")) { int n = (int)size; if (n > 0 && d[pos + n - 1] == 0) n--; name = Encoding.ASCII.GetString(d, pos, n); }
                pos += (int)size;
            }
            bool keep = name != null && name.StartsWith(KitPrefix);
            pos = start;
            return Obj(keep);
        }
    }

    static int CompareKits(Kit a, Kit b)
    {
        if (a.Gender != b.Gender) return a.Gender == 'M' ? -1 : 1;   // men first
        return a.Number.CompareTo(b.Number);
    }

    static Pos V(Node n, string name) { Pos p; return n != null && n.Vals.TryGetValue(OutfitData.Crc32(name), out p) ? p : null; }

    public static List<Kit> FindKits(byte[] lib)
    {
        if (lib.Length < 16 || lib[0] != 'n' || lib[1] != 'b' || lib[2] != 'C' || lib[3] != 'F' || BitConverter.ToUInt32(lib, 4) != 3) throw new Exception("not the outfit library");
        var w = new Walker(lib, 16);
        // root header: children, hash, values (skipped)
        int p0 = w.pos;
        byte b = lib[w.pos++]; uint rootChildren = b < 0xFE ? b : BitConverter.ToUInt32(lib, w.pos); if (b >= 0xFE) w.pos += 4;
        w.pos += 4;
        byte vb = lib[w.pos++]; uint rootValues = vb < 0xFE ? vb : BitConverter.ToUInt32(lib, w.pos); if (vb >= 0xFE) w.pos += 4;
        for (uint i = 0; i < rootValues; i++) { w.pos += 4; byte sb = lib[w.pos++]; uint sz = sb < 0xFE ? sb : BitConverter.ToUInt32(lib, w.pos); if (sb >= 0xFE) w.pos += 4; if (sb != 0xFE) w.pos += (int)sz; }
        var kits = new List<Kit>();
        uint hParts = OutfitData.Crc32("Parts"), hSet = OutfitData.Crc32("PartsSet"), hBone = OutfitData.Crc32("BoneAnchor");
        for (uint i = 0; i < rootChildren; i++)
        {
            string name;
            var n = w.Kit(out name);
            if (n == null) continue;
            var m = Regex.Match(name, @"Design_([MF])_(\d+)$");
            if (!m.Success) continue;
            if (n.Linked > 0) throw new Exception(name + ": shared values, can't be changed in place");
            var kit = new Kit { Name = name, Gender = m.Groups[1].Value[0], Number = int.Parse(m.Groups[2].Value), Slots = new SlotPos[SlotCount] };
            var key = V(n, "hidKey"); kit.Key = BitConverter.ToUInt64(lib, key.At);
            Node parts = n.Children.Find(c => c.Hash == hParts), set = n.Children.Find(c => c.Hash == hSet);
            if (parts == null || set == null || parts.Children.Count != SlotCount || set.Children.Count != SlotCount) throw new Exception(name + ": expected " + SlotCount + " places");
            for (int s = 0; s < SlotCount; s++)
            {
                var pt = parts.Children[s];
                if (pt.Linked > 0) throw new Exception(name + ": shared values in place " + (s + 1));
                var ba = pt.Children.Find(c => c.Hash == hBone);
                var sp = new SlotPos
                {
                    Part = V(pt, "graphickitpartPart"), Facial = V(pt, "facialposedefinitionExtraFacialPoseDefinition"),
                    ModelText = V(pt, "text_selVisualModelOverride"), ModelHash = V(pt, "selVisualModelOverride"),
                    PoseId = V(pt, "selPoseDefinitionId"), PoseText = V(pt, "text_selPoseDefinitionPathID"), PosePath = V(pt, "selPoseDefinitionPathID"),
                    BoneText = V(ba, "text_selBoneName"), Bone = V(ba, "selBoneName"), Trans = V(ba, "vectorTranslation"), Rot = V(ba, "angvecRotation"), Scale = V(ba, "vectorNonUniformScale"),
                    SetPart = V(set.Children[s], "graphickitpartPart")
                };
                if (sp.Part == null || sp.Part.Len != 8 || sp.ModelText == null || sp.ModelText.Len != 41 || sp.ModelHash == null || sp.ModelHash.Len != 8 || sp.Facial == null || sp.Facial.Len != 8
                    || sp.Trans == null || sp.Trans.Len != 12 || sp.Rot == null || sp.Rot.Len != 12 || sp.Scale == null || sp.Scale.Len != 12 || sp.SetPart == null || sp.SetPart.Len != 8)
                    throw new Exception(name + ": place " + (s + 1) + " has an unexpected layout");
                if (Slots[s].Head != (sp.PoseText != null)) throw new Exception(name + ": place " + (s + 1) + " pose layout unexpected");
                if (Slots[s].Pinned != (sp.BoneText != null)) throw new Exception(name + ": place " + (s + 1) + " pin layout unexpected");
                kit.Slots[s] = sp;
            }
            kits.Add(kit);
        }
        kits.Sort(CompareKits);
        return kits;
    }

    // ---------- the bytes for a design ----------
    public class Write { public int At; public byte[] Bytes; }
    static byte[] Floats(float a, float b, float c) { var o = new byte[12]; BitConverter.GetBytes(a).CopyTo(o, 0); BitConverter.GetBytes(b).CopyTo(o, 4); BitConverter.GetBytes(c).CopyTo(o, 8); return o; }
    static readonly byte[] Zero3 = Floats(0, 0, 0), One3 = Floats(1, 1, 1);
    static readonly byte[] NoFacial = { 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF };

    // checks a design against the catalogue; null = fine, else what's wrong (in plain words)
    public static string Check(Choice[] c, char g, Catalog cat, Kit kit)
    {
        for (int s = 0; s < SlotCount; s++)
        {
            if (Slots[s].Fixed) continue;
            if (c[s] == null) { if (Slots[s].Required) return Slots[s].Label + " can't be empty"; continue; }
            var it = cat.Find(g, c[s].Key);
            if (it == null || it.Slot != s) return Slots[s].Label + ": that piece doesn't fit there";
            if (!GoodModel(c[s].Model)) return Slots[s].Label + ": unknown colour version";
            if (Slots[s].Head && kit != null && it.Donor.PoseText.Length != kit.Slots[s].PoseText.Len) return "Face: that face can't be used in a design";
        }
        return null;
    }

    // the writes that turn a design outfit into this design (lib = the outfit library as it is now)
    public static List<Write> Plan(byte[] lib, Kit kit, Choice[] c, Catalog cat)
    {
        string bad = Check(c, kit.Gender, cat, kit);
        if (bad != null) throw new Exception(bad);
        var keys = new ulong[SlotCount]; var models = new string[SlotCount]; var donors = new OutfitData.Piece[SlotCount]; var filled = new bool[SlotCount];
        for (int s = 0; s < SlotCount; s++)
        {
            if (Slots[s].Fixed) { keys[s] = BitConverter.ToUInt64(lib, kit.Slots[s].Part.At); continue; }
            if (c[s] == null) continue;
            var it = cat.Find(kit.Gender, c[s].Key);
            keys[s] = c[s].Key; models[s] = c[s].Model; donors[s] = it.Donor; filled[s] = true;
        }
        var w = new List<Write>();
        int f = 0;
        for (int s = 0; s < SlotCount; s++)
        {
            var sp = kit.Slots[s];
            if (Slots[s].Fixed) { w.Add(new Write { At = sp.SetPart.At, Bytes = BitConverter.GetBytes(keys[s]) }); continue; }
            ulong key; string model; OutfitData.Piece donor; bool filler = !filled[s];
            if (filler)
            {
                int from = FillerChain[f++ % FillerChain.Length];
                key = keys[from]; model = models[from]; donor = donors[from];
            }
            else { key = keys[s]; model = models[s]; donor = donors[s]; }
            w.Add(new Write { At = sp.Part.At, Bytes = BitConverter.GetBytes(key) });
            w.Add(new Write { At = sp.SetPart.At, Bytes = BitConverter.GetBytes(key) });
            var text = new byte[41]; Encoding.ASCII.GetBytes(model).CopyTo(text, 0);
            w.Add(new Write { At = sp.ModelText.At, Bytes = text });
            w.Add(new Write { At = sp.ModelHash.At, Bytes = BitConverter.GetBytes(WdArchive.NameHash(model)) });
            w.Add(new Write { At = sp.Facial.At, Bytes = Slots[s].Head ? donor.Facial : NoFacial });
            if (Slots[s].Head)
            {
                w.Add(new Write { At = sp.PoseId.At, Bytes = donor.PoseId });
                w.Add(new Write { At = sp.PoseText.At, Bytes = donor.PoseText });
                w.Add(new Write { At = sp.PosePath.At, Bytes = donor.PosePath });
            }
            // pin: a real pinned wearer's nudge, turn and fit scale; anything else sits exactly where it was made
            bool donorPinned = !filler && donor != null && donor.BoneText != null && Encoding.ASCII.GetString(donor.BoneText).StartsWith("Head")
                               && donor.TransRaw != null && donor.TransRaw.Length == 12 && donor.RotRaw != null && donor.RotRaw.Length == 12 && donor.ScaleRaw != null && donor.ScaleRaw.Length == 12;
            if (Slots[s].Pinned && donorPinned) { w.Add(new Write { At = sp.Trans.At, Bytes = donor.TransRaw }); w.Add(new Write { At = sp.Rot.At, Bytes = donor.RotRaw }); w.Add(new Write { At = sp.Scale.At, Bytes = donor.ScaleRaw }); }
            else { w.Add(new Write { At = sp.Trans.At, Bytes = Zero3 }); w.Add(new Write { At = sp.Rot.At, Bytes = Zero3 }); w.Add(new Write { At = sp.Scale.At, Bytes = One3 }); }
        }
        foreach (var x in w) if (x.Bytes == null) throw new Exception("internal: missing bytes");
        return w;
    }

    // a design made from a game outfit: each of its pieces goes to its place (with the outfit's colour) if the character
    // maker has that piece for this body; optional places it doesn't fill become empty, required ones keep `current`.
    // used = how many pieces were taken over.
    public static Choice[] FromOutfit(OutfitData od, OutfitData.Outfit o, char g, Catalog cat, Choice[] current, out int used)
    {
        var c = new Choice[SlotCount];
        for (int s = 0; s < SlotCount; s++) c[s] = (Slots[s].Required || Slots[s].Fixed) && current != null ? current[s] : null;
        var placed = new bool[SlotCount];
        used = 0;
        foreach (var pc in o.Pieces)
        {
            OutfitData.Part p;
            if (!od.Parts.TryGetValue(pc.PartKey, out p)) continue;
            int s = SlotOf(p, g);
            if (s < 0 || Slots[s].Fixed || placed[s]) continue;
            var it = cat.Find(g, p.Key);
            if (it == null || it.Slot != s) continue;
            string model = it.Models[0];
            if (GoodModel(pc.Model)) { string want = ModelPath(ModelHex(pc.Model)); if (it.Models.Exists(x => string.Equals(x, want, StringComparison.OrdinalIgnoreCase))) model = want; }
            c[s] = new Choice { Key = p.Key, Model = model };
            placed[s] = true; used++;
        }
        return c;
    }

    // ---------- share codes: a design as a short text players can post and paste ----------
    // "DSC1-" + base64url(deflate(version 1, gender, name, then per place 1-12: 0 = empty | 1 + part key + colour id))
    public const string CodePrefix = "DSC1-";
    public static string ToCode(char gender, string name, Choice[] c)
    {
        var raw = new System.IO.MemoryStream();
        var w = new System.IO.BinaryWriter(raw);
        w.Write((byte)1); w.Write((byte)gender);
        byte[] nb = Encoding.UTF8.GetBytes(name ?? ""); int nl = Math.Min(nb.Length, 40);
        w.Write((byte)nl); w.Write(nb, 0, nl);
        for (int s = 0; s < 12; s++)
        {
            if (c[s] == null || !GoodModel(c[s].Model)) { w.Write((byte)0); continue; }
            w.Write((byte)1); w.Write(c[s].Key); w.Write(Convert.ToUInt64(ModelHex(c[s].Model), 16));
        }
        w.Flush();
        var packed = new System.IO.MemoryStream();
        using (var z = new System.IO.Compression.DeflateStream(packed, System.IO.Compression.CompressionMode.Compress, true)) { var a = raw.ToArray(); z.Write(a, 0, a.Length); }
        return CodePrefix + Convert.ToBase64String(packed.ToArray()).TrimEnd('=').Replace('+', '-').Replace('/', '_');
    }
    // a code back to a design (places 1-12; place 13, the weapon holder, isn't in codes). Throws if it isn't a code.
    public static Choice[] FromCode(string code, out char gender, out string name)
    {
        string t = Regex.Replace(code ?? "", @"\s", "");
        int at = t.IndexOf(CodePrefix, StringComparison.OrdinalIgnoreCase);
        if (at < 0) throw new Exception("that isn't a DedSec Crew design code (they start with " + CodePrefix + ")");
        t = t.Substring(at + CodePrefix.Length).Replace('-', '+').Replace('_', '/');
        while (t.Length % 4 != 0) t += "=";
        byte[] packed;
        try { packed = Convert.FromBase64String(t); } catch { throw new Exception("the code is incomplete or mistyped"); }
        var raw = new System.IO.MemoryStream();
        try { using (var z = new System.IO.Compression.DeflateStream(new System.IO.MemoryStream(packed), System.IO.Compression.CompressionMode.Decompress)) z.CopyTo(raw); }
        catch { throw new Exception("the code is incomplete or mistyped"); }
        var r = new System.IO.BinaryReader(new System.IO.MemoryStream(raw.ToArray()));
        try
        {
            if (r.ReadByte() != 1) throw new Exception("the code is from a newer version of the settings tool");
            gender = (char)r.ReadByte();
            if (gender != 'M' && gender != 'F') throw new Exception("the code is incomplete or mistyped");
            int nl = r.ReadByte(); name = Encoding.UTF8.GetString(r.ReadBytes(nl));
            var c = new Choice[SlotCount];
            for (int s = 0; s < 12; s++)
            {
                if (r.ReadByte() == 0) continue;
                ulong key = r.ReadUInt64(), model = r.ReadUInt64();
                c[s] = new Choice { Key = key, Model = ModelPath(model.ToString("X16")) };
            }
            return c;
        }
        catch (System.IO.EndOfStreamException) { throw new Exception("the code is incomplete or mistyped"); }
    }

    // the design an outfit wears now, read back from the library (fillers show as repeats)
    public static Choice[] Read(byte[] lib, Kit kit)
    {
        var o = new Choice[SlotCount];
        for (int s = 0; s < SlotCount; s++)
        {
            var sp = kit.Slots[s];
            int n = 41; while (n > 0 && lib[sp.ModelText.At + n - 1] == 0) n--;
            o[s] = new Choice { Key = BitConverter.ToUInt64(lib, sp.Part.At), Model = Encoding.ASCII.GetString(lib, sp.ModelText.At, n) };
        }
        return o;
    }
}
