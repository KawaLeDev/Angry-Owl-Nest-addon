"""Generate AngryOwlNest/Data/Sources.lua: where each item comes from (no drop rates).

Source: AllTheThings (ATTWoWAddon/AllTheThings, MIT License, Copyright (c) 2026 AllTheThings WoW Addon),
its WoW Forever database `.contrib/.db/forever/`. We read the facts (dungeon, boss, zone, mob, vendor, quest)
and keep short English labels, at most MAX_LABELS per item.

Usage:
  git clone --depth 1 --filter=blob:none --sparse https://github.com/ATTWoWAddon/AllTheThings.git att
  (cd att && git sparse-checkout set .contrib/.db/forever)
  python3 tools/gen_sources.py att/.contrib/.db/forever <att commit> > AngryOwlNest/Data/Sources.lua
"""
import os, re, sys

MAX_LABELS = 4
ALL_ITEMS = os.environ.get("RECIPES_ONLY") != "1"   # every item by default; RECIPES_ONLY=1 keeps recipes
SKIP_DIRS = {".config", ".hqt", ".nyi", "00 - Item DB", "00 - Missing DB", "profession db", "character", "secrets"}
ZONE_FIX = {"Ungoro Crater": "Un'Goro Crater", "Zul'farrak": "Zul'Farrak", "Shendralas": "Shen'dralar"}
HEADER_KIND = {"VENDORS": "vendor", "QUESTS": "quest", "ZONE_DROPS": "drop", "RARES": "rare",
               "TREASURES": "treasure", "COMMON_BOSS_DROPS": "boss", "PROFESSIONS": "trainer"}


def split_code_comment(line):
    """Return (code, comment) of a Lua line, ignoring '--' and braces inside strings."""
    i, q = 0, None
    while i < len(line):
        c = line[i]
        if q:
            if c == "\\":
                i += 1
            elif c == q:
                q = None
        elif c in "\"'":
            q = c
        elif line.startswith("--", i):
            return line[:i], line[i + 2:].strip()
        i += 1
    return line, ""


def strip_strings(code):
    return re.sub(r'"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'', '""', code)


def clean_name(comment):
    name = re.sub(r"\(RECIPE!\)|\[[^\]]*\]|<[^>]*>", "", comment)
    name = name.split(" / ")[0].split("\t")[0]
    return name.strip(" -,")


def zone_from_file(path):
    base = os.path.splitext(os.path.basename(path))[0]
    base = re.sub(r"^[\d.]+ - ", "", base)
    name = " ".join(w[:1].upper() + w[1:] for w in base.split(" "))
    return ZONE_FIX.get(name, name)


def parse_lists(lines):
    """Local tables of NPC ids (e.g. CHEST_RECIPE_BOSSES = { 643, -- Sneed ... })."""
    lists, cur = {}, None
    for line in lines:
        code, comment = split_code_comment(line)
        m = re.match(r"\s*local (\w+) = \{", code)
        if m:
            cur = lists.setdefault(m.group(1), [])
            continue
        if cur is not None:
            if "}" in code:
                cur = None
                continue
            m = re.match(r"\s*(\d+),", code)
            if m and comment:
                cur.append(clean_name(comment))
    return lists


def mobs_of(body_lines, lists):
    """Mob names from an item's body: cr = id, -- Name / crs = { ids, -- Names } / crs = LIST."""
    names, in_crs = [], False
    for line in body_lines:
        code, comment = split_code_comment(line)
        if in_crs:
            if re.match(r"\s*\d+", code) and comment:
                names.append(clean_name(comment))
            if "}" in code:
                in_crs = False
            continue
        m = re.search(r"\bcrs?\s*=\s*(\w+)", code)
        if not m:
            continue
        if m.group(1) in lists:
            names += lists[m.group(1)]
        elif re.search(r"\bcrs\s*=\s*\{", code) and "}" not in code.split("crs", 1)[1]:
            in_crs = True
        elif comment:
            names += [clean_name(n) for n in re.split(r",\s*", comment) if n.strip()]
    seen, out = set(), []
    for n in names:
        if n and n not in seen:
            seen.add(n)
            out.append(n)
    return out


def labels_for(stack, mobs, path, body_text):
    zone, inst, boss, npc, kind, quest, obj, world = None, None, None, None, None, None, None, False
    for code, comment in stack:
        if "instanceroot(" in code:
            inst = clean_name(comment)
        elif "root(ROOTS.WorldDrops" in code:
            world = True
        elif re.search(r"\be\(\d+", code):
            boss = clean_name(comment)
        elif re.search(r"\bn\((\d+)", code):
            npc = clean_name(comment)
        elif re.search(r"\bq\(\d+", code):
            quest = clean_name(comment)
        elif re.search(r"\bo\(\d+", code):
            obj = clean_name(comment)
        m = re.search(r"\bn\(([A-Z_]+)", code)
        if m and m.group(1) in HEADER_KIND:
            kind = HEADER_KIND[m.group(1)]
    if "/zones/" in path.replace("\\", "/") or "zones" in path.split(os.sep):
        zone = zone_from_file(path)
    place = inst or zone
    out = []
    if "MERCHANTS_FAVOR" in body_text:
        return ["Sold for Merchant's Favor" + (" by " + npc if npc else "")]
    if quest:
        return ["Quest: %s%s" % (quest, " (%s)" % place if place else "")]
    if zone == "Common Vendor Items":
        return ["Sold by many vendors"]
    if kind == "trainer" and npc:
        return ["Trainer: %s%s" % (npc, " (%s)" % place if place else "")]
    if kind == "vendor" or (npc and "cost" in body_text):
        return ["Sold by %s%s" % (npc or "a vendor", " (%s)" % place if place else "")]
    if obj:
        return ["%s%s" % (obj, " (%s)" % place if place else "")]
    if boss and inst:
        return ["%s: %s" % (inst, boss)]
    if mobs:
        where = place + ": " if place else "Dropped by: "
        tag = " (trash)" if inst and kind in ("drop", None) else (" (rare)" if kind == "rare" else "")
        shown = mobs[:3]
        more = " +%d more" % (len(mobs) - 3) if len(mobs) > 3 else ""
        return ["%s%s%s%s" % (where, ", ".join(shown), more, tag)]
    if npc and place:
        return ["%s: %s" % (place, npc)]
    if world:
        return ["World drop"]
    if inst:
        return ["%s (trash)" % inst if kind == "drop" else inst]
    if zone:
        return ["%s%s" % (zone, " (treasure)" if kind == "treasure" else "")]
    return out


def scan(path, sources, lists):
    lines = open(path, encoding="utf-8").read().split("\n")
    stack, items = [], []   # items: [item id, depth, body lines, stack copy]
    for line in lines:
        code, comment = split_code_comment(line)
        code_ns = strip_strings(code)
        m = re.search(r"\bi\((\d+)", code_ns)
        is_recipe = ALL_ITEMS or "RECIPE!" in comment
        opens, closes = code_ns.count("{"), code_ns.count("}")
        for it in items:
            it[2].append(line)
        if m and is_recipe:
            iid = int(m.group(1))
            if opens > closes:
                items.append([iid, len(stack) + opens - closes, [line], list(stack)])
            else:
                for lab in labels_for(stack, mobs_of([line], lists), path, code_ns):
                    sources.setdefault(iid, []).append(lab)
        if opens > closes:
            stack.append((code_ns, comment))
            for _ in range(opens - closes - 1):
                stack.append(("", ""))
        elif closes > opens:
            for _ in range(closes - opens):
                if stack:
                    stack.pop()
                done = [it for it in items if len(stack) < it[1]]
                for it in done:
                    items.remove(it)
                    body = "\n".join(it[2])
                    for lab in labels_for(it[3], mobs_of(it[2], lists), path, strip_strings(body)):
                        sources.setdefault(it[0], []).append(lab)


def lua_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def main():
    root, commit = sys.argv[1], (sys.argv[2] if len(sys.argv) > 2 else "unknown")
    lists = {}
    files = []
    for d, dirs, fs in os.walk(root):
        dirs[:] = sorted(x for x in dirs if x not in SKIP_DIRS)
        files += [os.path.join(d, f) for f in sorted(fs) if f.endswith(".lua")]
    for f in files:
        lists.update(parse_lists(open(f, encoding="utf-8").read().split("\n")))
    sources = {}
    for f in files:
        scan(f, sources, lists)
    spells = {}
    pdb = os.path.join(root, "profession db")
    for f in sorted(os.listdir(pdb)):
        for m in re.finditer(r"^i\((\d+),\s*(\d+)\)", open(os.path.join(pdb, f), encoding="utf-8").read(), re.M):
            if int(m.group(1)) in sources:
                spells[int(m.group(2))] = int(m.group(1))
    out = ["-- Generated by tools/gen_sources.py. Do not edit.",
           "-- Where items come from (no drop rates). Data: AllTheThings' WoW Forever database, commit %s" % commit[:12],
           "-- (MIT License, Copyright (c) 2026 AllTheThings WoW Addon, https://github.com/ATTWoWAddon/AllTheThings).",
           "local _, ns = ...",
           "ns.SourceData = {",
           '    origin = "AllTheThings %s",' % commit[:7],
           "    items = {"]
    for iid in sorted(sources):
        labs = []
        for lab in sources[iid]:
            if lab and lab not in labs:
                labs.append(lab)
        if len(labs) > MAX_LABELS:
            labs = labs[:MAX_LABELS - 1] + ["+%d more places" % (len(labs) - MAX_LABELS + 1)]
        if labs:
            out.append("        [%d] = { %s }," % (iid, ", ".join(lua_str(x) for x in labs)))
    out.append("    },")
    out.append("    -- recipe spell -> recipe item, for the Crafting pages")
    out.append("    spells = {")
    for sid in sorted(spells):
        out.append("        [%d] = %d," % (sid, spells[sid]))
    out.append("    },")
    out.append("}")
    print("\n".join(out))
    print("items %d, spells %d" % (len(sources), len(spells)), file=sys.stderr)


main()
