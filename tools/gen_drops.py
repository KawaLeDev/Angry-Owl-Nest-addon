"""Generate AngryOwlNest/Data/Drops.lua: which creatures (NPC ids) drop each item.

Used by Modules/FarmMarks.lua: a guild farm goal item -> the mobs that drop it -> a mark on
their tooltip and nameplate. No drop rates (the game does not give them).

Source: AllTheThings (ATTWoWAddon/AllTheThings, MIT License, Copyright (c) 2026 AllTheThings WoW Addon),
its WoW Forever database `.contrib/.db/forever/` (same source as tools/gen_sources.py).

An item is linked to a creature when:
  * its own entry names it (`cr = id`, `crs = { ids }`, `crs = LIST`), or
  * it sits inside a creature or boss header (`n(id, ...)`, `e(id, { creatureID = id / crs = ... })`),
    and is neither sold (`cost`), nor a quest reward, nor in a chest/object, nor under a vendor header.
Items with no named creature (world drops "any mob level 40-50", instance trash drops) are left out:
we cannot tell which mob to mark.

Usage:
  git clone --depth 1 --filter=blob:none --sparse https://github.com/ATTWoWAddon/AllTheThings.git att
  (cd att && git sparse-checkout set .contrib/.db/forever)
  python3 tools/gen_drops.py att/.contrib/.db/forever <att commit> > AngryOwlNest/Data/Drops.lua
"""
import os, re, sys

SKIP_DIRS = {".config", ".hqt", ".nyi", "00 - Item DB", "00 - Missing DB", "profession db", "character", "secrets",
             "crafted items", "promotions"}
MAX_NPCS = 40            # an item dropped by more named mobs than this is a "world drop": too vague to mark
NO_DROP_HEADERS = ("VENDORS", "QUESTS", "TREASURES", "PROFESSIONS", "REWARDS", "ACHIEVEMENTS")


def split_code_comment(line):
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


def parse_list_ids(lines):
    """Local tables of NPC ids: local NAME = { 643, 1234, ... }."""
    lists, cur = {}, None
    for line in lines:
        code = strip_strings(split_code_comment(line)[0])
        m = re.match(r"\s*local (\w+) = \{(.*)", code)
        if m:
            cur = lists.setdefault(m.group(1), [])
            rest = m.group(2)
            cur += [int(x) for x in re.findall(r"\b(\d+)\b", rest.split("}")[0])]
            if "}" in rest:
                cur = None
            continue
        if cur is not None:
            cur += [int(x) for x in re.findall(r"^\s*(\d+)\s*,", code)]
            if "}" in code:
                cur = None
    return lists


class Frame:
    def __init__(self, code, kind):
        self.code = code
        self.kind = kind        # "item", "npc", "boss", "quest", "object", "header", "crs", "other"
        self.item = None
        self.npcs = []
        self.sold = False
        self.header = None


def frame_kind(code):
    if re.search(r"\bcrs\s*=\s*\{", code):
        return "crs"
    if re.search(r"\bi\(\d+", code):
        return "item"
    m = re.search(r"\bn\((\w+)", code)
    if m:
        return "npc" if m.group(1).isdigit() else "header"
    if re.search(r"\be\(\d+", code):
        return "boss"
    if re.search(r"\bq\(\d+", code):
        return "quest"
    if re.search(r"\bo\(\d+", code):
        return "object"
    return "other"


def scan(path, drops, lists):
    lines = open(path, encoding="utf-8").read().split("\n")
    stack = []

    def top_real():
        for f in reversed(stack):
            if f.kind != "crs":
                return f
        return None

    def fields(code, f):
        """cr = 5 / creatureID = 5 / crs = LIST / cost on this line -> frame f."""
        if f is None:
            return
        for m in re.finditer(r"\b(?:cr|creatureID)\s*=\s*(\d+)", code):
            f.npcs.append(int(m.group(1)))
        m = re.search(r"\bcrs\s*=\s*(\w+)", code)
        if m and m.group(1) in lists:
            f.npcs += lists[m.group(1)]
        m = re.search(r"\bcrs\s*=\s*\{([^}]*)\}", code)
        if m:
            f.npcs += [int(x) for x in re.findall(r"\d+", m.group(1))]
        if re.search(r"\bcost\s*=", code):
            f.sold = True

    def finish(f):
        if f.kind != "item" or f.item is None or f.sold:
            return
        npcs = list(f.npcs)
        if not npcs:
            for p in reversed(stack):
                if p.kind in ("quest", "object"):
                    return
                if p.kind == "header" and p.header in NO_DROP_HEADERS:
                    return
                if p.kind in ("npc", "boss"):
                    if p.sold:
                        return
                    npcs = list(p.npcs)
                    if p.kind == "npc":
                        m = re.search(r"\bn\((\d+)", p.code)
                        npcs = [int(m.group(1))] + npcs
                    break
        if npcs:
            drops.setdefault(f.item, set()).update(npcs)

    for line in lines:
        code = strip_strings(split_code_comment(line)[0])
        opens, closes = code.count("{"), code.count("}")
        kind = frame_kind(code)
        # Numbers inside an open `crs = {` list belong to the frame that owns the list.
        if stack and stack[-1].kind == "crs":
            ids = [int(x) for x in re.findall(r"^\s*(\d+)\s*,?", code)]
            owner = top_real()
            if owner is not None:
                owner.npcs += ids
        if opens > closes:
            f = Frame(code, kind)
            m = re.search(r"\bi\((\d+)", code)
            if kind == "item" and m:
                f.item = int(m.group(1))
            m = re.search(r"\bn\(([A-Z_]+)", code)
            if kind == "header" and m:
                f.header = m.group(1)
            if kind == "crs":
                fields(code.split("crs", 1)[0], top_real())
            else:
                fields(code, f)
                # A vendor NPC: what it holds is sold.
                if kind == "npc" and re.search(r"\bcost\b", code):
                    f.sold = True
            stack.append(f)
            for _ in range(opens - closes - 1):
                stack.append(Frame("", "other"))
        else:
            # A one-line item: i(123), or i(123, { cr = 5 }).
            m = re.search(r"\bi\((\d+)", code)
            if m:
                f = Frame(code, "item")
                f.item = int(m.group(1))
                fields(code, f)
                finish(f)
            else:
                fields(code, top_real())
            for _ in range(closes - opens):
                if stack:
                    f = stack.pop()
                    finish(f)


def main():
    root, commit = sys.argv[1], (sys.argv[2] if len(sys.argv) > 2 else "unknown")
    files = []
    for d, dirs, fs in os.walk(root):
        dirs[:] = sorted(x for x in dirs if x not in SKIP_DIRS)
        files += [os.path.join(d, f) for f in sorted(fs) if f.endswith(".lua")]
    lists = {}
    for f in files:
        lists.update(parse_list_ids(open(f, encoding="utf-8").read().split("\n")))
    drops = {}
    for f in files:
        scan(f, drops, lists)
    out = ["-- Generated by tools/gen_drops.py. Do not edit.",
           "-- Which creatures (NPC ids) drop each item; no rates. Data: AllTheThings' WoW Forever database,",
           "-- commit %s (MIT License, Copyright (c) 2026 AllTheThings WoW Addon," % commit[:12],
           "-- https://github.com/ATTWoWAddon/AllTheThings).",
           "local _, ns = ...",
           "ns.DropData = {",
           '    origin = "AllTheThings %s",' % commit[:7],
           "    items = {"]
    kept = 0
    for iid in sorted(drops):
        npcs = sorted(n for n in drops[iid] if n > 0)
        if not npcs or len(npcs) > MAX_NPCS:
            continue
        kept += 1
        ids = [str(n) for n in npcs]
        rows = [", ".join(ids[k:k + 20]) for k in range(0, len(ids), 20)]
        out.append("        [%d] = { %s }," % (iid, (",\n            ").join(rows)))
    out += ["    },", "}"]
    print("\n".join(out))
    print("items %d (of %d seen)" % (kept, len(drops)), file=sys.stderr)


main()
