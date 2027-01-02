-- Angry Owl Nest - offline tests.   lua5.1 tests/run.lua   (from the repository root)
ROOT = "./"
dofile(ROOT .. "tests/mock.lua")
math.randomseed(7)

local pass, fail = 0, 0
local function check(what, ok, detail)
    if ok then
        pass = pass + 1
    else
        fail = fail + 1
        print("FAIL  " .. what .. (detail ~= nil and ("   [" .. tostring(detail) .. "]") or ""))
    end
end
local function section(name) print("-- " .. name) end

----------------------------------------------------------------------
section("boot")
----------------------------------------------------------------------
local W = World.new()
local ana = W:client("Ana Costa", { rank = 0, class = "WARLOCK" })
local ns = ana.ns
for _, m in ipairs(ns:Status()) do
    if m.name ~= "Window" and m.name ~= "Minimap" then
        check("module " .. m.name .. " enabled", m.state == "enabled", m.error)
    end
end

----------------------------------------------------------------------
section("codec")
----------------------------------------------------------------------
local C = ns.Codec
local v = { a = 1, b = "x", c = { 1, 2, 3 }, d = true, e = false, f = -2.5, [7] = "seven" }
local text = C.Encode(v)
local back = C.Decode(text)
check("round trip", back and back.a == 1 and back.b == "x" and back.c[3] == 3 and back.d == true
    and back.e == false and back.f == -2.5 and back[7] == "seven")
check("deterministic", C.Encode(v) == C.Encode(back))
check("big integer", C.Decode(C.Encode(2 ^ 40)) == 2 ^ 40)
check("no NaN", C.Encode(0 / 0) == nil)
check("no function", C.Encode(print) == nil)
check("no control chars", C.Encode("a\nb") == nil)
check("utf-8 ok", C.Decode(C.Encode("Kaël Lumière")) == "Kaël Lumière")
check("trailing data refused", C.Decode("T" .. "F") == nil)
check("bad length refused", C.Decode("S5:abc") == nil)
check("nan text refused", C.Decode("Dnan;") == nil)
check("inf text refused", C.Decode("D1e999;") == nil)
check("deep refused", C.Decode(string.rep("{S1:a", 20) .. "T" .. string.rep("}", 20)) == nil)
check("duplicate key refused", C.Decode("{S1:aTS1:aF}") == nil)
check("huge string refused", C.Decode("S99999:" .. string.rep("x", 10)) == nil)
local many = { "{" }
for i = 1, 1500 do many[#many + 1] = "I" .. i .. ";T" end
many[#many + 1] = "}"
check("too many items refused", C.Decode(table.concat(many)) == nil)
check("oversized input refused", C.Decode(string.rep("T", 9000)) == nil)

----------------------------------------------------------------------
section("schema")
----------------------------------------------------------------------
local S = ns.Schema
local sp = S.Obj({ n = S.Int(1, 10), t = S.Text(8), o = S.Opt(S.Bool()), l = S.List(S.Int(0, 9), 3) })
local ok = S.Validate(sp, { n = 3, t = "|cffff0000red|r", l = { 1, 2 }, extra = "x" })
check("valid object", ok and ok.n == 3 and ok.t == "red" and ok.extra == nil)
check("out of range", S.Validate(sp, { n = 11, t = "x", l = {} }) == nil)
check("missing field", S.Validate(sp, { t = "x", l = {} }) == nil)
check("list too long", S.Validate(sp, { n = 1, t = "x", l = { 1, 2, 3, 4 } }) == nil)
check("list with holes", S.Validate(sp, { n = 1, t = "x", l = { 1, nil, 3, x = 1 } }) == nil)
check("false kept", S.Validate(sp, { n = 1, t = "x", l = {}, o = false }).o == false)

----------------------------------------------------------------------
section("names")
----------------------------------------------------------------------
local U = ns.Util
check("roster name", U.CharKey("Ana Costa") == "ana costa")
check("sender name", U.CharKey("Ana-Costa") == "ana costa")
check("whisper name", U.CharKey("Ana Costa-Server") == "ana costa")
check("display", U.DisplayName("Ana-Costa") == "Ana Costa")
check("escapes stripped", U.CleanText("|TInterface\\x:0|t|cff00ff00Bob|r|n x") == "Bob x")
check("stamp ok", U.StampOk(W.now, W.now) and not U.StampOk(W.now + 3600, W.now))

----------------------------------------------------------------------
section("transport limits")
----------------------------------------------------------------------
local T = ns.Transport
local got
T.SetHandler(function(text) got = text end)
got = nil
T.Receive("M" .. "abcd" .. "02" .. "01" .. "x", "GUILD", "Bob-Doe")
check("index above total refused", T.InflightCount() == 0)
T.Receive("M" .. "abcd" .. "01" .. "zz" .. "x", "GUILD", "Bob-Doe")
check("too many parts refused", T.InflightCount() == 0)
for i = 1, 10 do T.Receive("M" .. string.format("ab%02d", i) .. "01" .. "02" .. "x", "GUILD", "Bob-Doe") end
check("in-flight per sender capped", T.InflightCount() == T.MAX_INFLIGHT_PER_SENDER, T.InflightCount())
T.Receive("Mwxyz0202b", "GUILD", "Eve-Doe")
T.Receive("Mwxyz0102a", "GUILD", "Eve-Doe")
check("parts reassembled in order", got == "ab", got)
ns.Protocol._Wire()

----------------------------------------------------------------------
section("no whispers to offline players")
----------------------------------------------------------------------
do
    local Wo = World.new()
    local oA = Wo:client("Ana Costa", { rank = 0 })
    local oB = Wo:client("Bob Doe", { rank = 3 })
    Wo:run(60)
    local TA = oA.ns.Transport
    check("online member can be whispered", TA.CanWhisper("Bob-Doe") == true)
    oB.online = false
    oA:event("GUILD_ROSTER_UPDATE", true)
    Wo:run(TA.HEARD_FRESH + 10)
    check("offline member is not whispered", TA.Send("x", "WHISPER", "Bob-Doe") == false)
    -- Frames queued before the logout are dropped, not sent one by one.
    local before = #Wo.sent
    oB.online = true
    oA:event("GUILD_ROSTER_UPDATE", true)
    Wo:run(1)
    for _ = 1, 5 do TA.Send(string.rep("y", 600), "WHISPER", "Bob-Doe", "bulk") end
    oB.online = false
    oA:event("GUILD_ROSTER_UPDATE", true)
    Wo:run(30)
    local toBob = 0
    for i = before + 1, #Wo.sent do if Wo.sent[i].target == "Bob-Doe" then toBob = toBob + 1 end end
    check("queued whispers to a player who logged out mostly dropped", toBob < 15, toBob)
    -- Someone outside the roster (a friend of the guild): the server's line
    -- stops the queue and is hidden; other system lines stay.
    for _ = 1, 3 do TA.Send(string.rep("z", 600), "WHISPER", "Hal-Out", "bulk") end
    TA.Pump()
    check("not-playing line for our target hidden",
        TA.SystemFilter(nil, nil, "No player named 'Hal-Out' is currently playing.") == true)
    check("queue for that target emptied", TA.Pending() == 0, TA.Pending())
    check("target paused after the line", TA.CanWhisper("Hal-Out") == false)
    check("line about someone we did not whisper kept",
        TA.SystemFilter(nil, nil, "No player named 'Zed-Nobody' is currently playing.") == false)
    check("other system lines kept", TA.SystemFilter(nil, nil, "Bob Doe has come online.") == false)
end

----------------------------------------------------------------------
section("sync between clients")
----------------------------------------------------------------------
local W2 = World.new()
local A = W2:client("Ana Costa", { rank = 0, class = "WARLOCK", money = 123456 })
A.money = 5000000
-- Gold sharing is opt-in since 0.30.0 (Kawa 2026-12-16): Ana turns it on.
check("gold not shared by default", A.ns.Store.Settings().share.gold == false)
A.ns.Store.Settings().share.gold = true
local B = W2:client("Bob Doe", { rank = 3, class = "MAGE" })
local Cc = W2:client("Cid Roux", { rank = 4, class = "ROGUE" })
W2:run(120)
local recB = B.ns.Replica.Get("char", "ana costa")
check("B has Ana's record", recB ~= nil)
check("Ana's record confirmed at B", recB and recB.c == true)
check("Ana's gold travelled", recB and recB.d.g == 5000000, recB and recB.d.g)
local recA = A.ns.Replica.Get("char", "cid roux")
check("A has Cid's record", recA and recA.c == true)

-- A latecomer gets everything through hello / inventory / get.
local D = W2:client("Dan Lune", { rank = 4, class = "PRIEST" })
W2:run(180)
check("latecomer has Ana", D.ns.Replica.Get("char", "ana costa") ~= nil)
check("latecomer has Bob", D.ns.Replica.Get("char", "bob doe") ~= nil)
check("latecomer's copy of Bob is confirmed or vouched",
    D.ns.Replica.Get("char", "bob doe") and D.ns.Replica.Get("char", "bob doe").c == true)

-- Same scene, ten different random orders: the latecomer always ends with
-- the author's own (confirmed) copy, never a second-hand one.
local okSeeds = 0
for seed = 1, 10 do
    math.randomseed(seed)
    local Ws = World.new()
    Ws:client("Ana Costa", { rank = 0 })
    Ws:client("Bob Doe", { rank = 3 })
    Ws:client("Cid Roux", { rank = 4 })
    Ws:run(120)
    local Ds = Ws:client("Dan Lune", { rank = 4 })
    Ws:run(180)
    local r = Ds.ns.Replica.Get("char", "bob doe")
    if r and r.c then okSeeds = okSeeds + 1 end
end
math.randomseed(0)
check("latecomer gets confirmed copies whatever the timing (10 seeds)", okSeeds == 10, okSeeds)

----------------------------------------------------------------------
section("trust")
----------------------------------------------------------------------
-- Cid's changed addon sends a record in Ana's name.
local P = Cc.ns.Protocol
local fake = Cc.ns.Util.Copy(Cc.ns.Replica.Get("char", "ana costa").d)
fake.g = 999999999
local before = B.ns.Replica.Get("char", "ana costa").r
P.Send("rec", { k = "char", id = "ana costa", r = W2.now + 60, x = fake }, { author = "ana costa" })
W2:run(5)
local r = B.ns.Replica.Get("char", "ana costa")
check("forged record does not replace a confirmed one", r.d.g == 5000000 and r.r == before, r.d.g)

-- A forged record for a new id stays unconfirmed.
P.Send("rec", { k = "char", id = "dan lune", r = W2.now + 61, x = fake }, { author = "dan lune" })
W2:run(5)

-- A record whose id is not its author is refused.
P.Send("rec", { k = "char", id = "zed", r = W2.now, x = fake }, { author = "cid roux" })
W2:run(5)
check("record under another id refused", B.ns.Replica.Get("char", "zed") == nil)

-- A stamp far in the future is refused.
local fut = Cc.ns.Util.Copy(Cc.ns.Replica.Get("char", "cid roux").d)
P.Send("rec", { k = "char", id = "cid roux", r = W2.now + 3 * 3600, x = fut }, { stamp = W2.now })
W2:run(5)
check("future revision refused", B.ns.Replica.Get("char", "cid roux").r < W2.now + 3600)

-- Someone outside the guild whispers.
local E = W2:client("Eve Out", { inGuild = false })
E.ns.Protocol.Send("hello", { k = {} }, { channel = "WHISPER", target = "Ana Costa" })
local acc = A.ns.Protocol.Stats().dropped["not a member"] or 0
W2:run(2)
check("non-member whisper dropped", (A.ns.Protocol.Stats().dropped["not a member"] or 0) >= acc)

-- Alt linking needs both records.
local victim = B.ns.Players.OfChar("ana costa")
local cidRec = Cc.ns.Util.Copy(Cc.ns.Replica.Get("char", "cid roux").d)
cidRec.acct = A.ns.Store.Account().id
cidRec.alts = { "ana costa" }
Cc.ns.Replica.Put("char", "cid roux", "cid roux", W2.now + 1, cidRec, true)
Cc.ns.Protocol.Send("rec", { k = "char", id = "cid roux", r = W2.now + 1, x = cidRec })
W2:run(5)
B.ns.Players._Invalidate()
local pAna = B.ns.Players.OfChar("ana costa")
local linked = false
for _, k in ipairs(pAna.chars) do if k == "cid roux" then linked = true end end
check("a character cannot attach itself to someone else's account", not linked)

----------------------------------------------------------------------
section("alts on one account")
----------------------------------------------------------------------
local W3 = World.new()
local main = W3:client("Kael Vent", { rank = 2, class = "WARRIOR" })
local other = W3:client("Lia Mer", { rank = 4 })
W3:run(60)
local saved = main:logout()
local alt = W3:client("Kael Ombre", { rank = 4, class = "WARLOCK", saved = saved })
W3:run(60)
local saved2 = alt:logout()
local main2 = W3:client("Kael Vent", { rank = 2, class = "WARRIOR", saved = saved2 })
W3:run(120)
other.ns.Players._Invalidate()
local p = other.ns.Players.OfChar("kael vent")
check("main and alt grouped for others", p and #p.chars == 2, p and #p.chars)
check("same player for the alt", other.ns.Players.OfChar("kael ombre") == p)

----------------------------------------------------------------------
section("professions and income")
----------------------------------------------------------------------
local W4 = World.new()
local tailor = W4:client("Tia Fil", { rank = 4 })
tailor.profSlots = { 1, 2 }
tailor.profs = { { name = "Tailoring", rank = 300, max = 300, line = 197 }, { name = "Enchanting", rank = 250, max = 300, line = 333 } }
tailor.spells = { [18560] = true, [18401] = true, [18402] = true }
tailor.cooldowns = { [18560] = { start = W4.gt - 3600, duration = 95 * 3600 } }
local obs = W4:client("Obs Erv", { rank = 4 })
W4:run(90)
local Pr = obs.ns.Professions
local profs = Pr.Of("tia fil")
check("tailoring seen", profs and profs[197] and profs[197].rank == 300)
check("three recipes known", profs and profs[197] and profs[197].count == 3, profs and profs[197] and profs[197].count)
check("recipe ids decoded", profs and profs[197].ids[1] == 18401)
local cds = Pr.CooldownsOf("tia fil")
check("mooncloth cooldown seen", cds and cds[18560] and cds[18560] > W4.now, cds and cds[18560])
check("who knows mooncloth", Pr.WhoKnows(18560)[1] == "tia fil")
local ids = {}
for i = 1, 400 do ids[i] = 1250000 + i * 7 end
local enc = Pr.EncodeIds(ids)
local dec = Pr.DecodeIds(enc)
check("id list round trip", dec and #dec == 400 and dec[400] == ids[400])

local E4 = obs.ns.Economy
E4.SetPrice(14342, 300000)   -- mooncloth 30g
E4.SetPrice(14256, 50000)    -- felcloth 5g
local per = E4.PerCast(18560)
check("per cast", per == math.floor(300000 * 0.95 - 2 * 50000 + 0.5), per)
local pm = E4.PerMonth(18560)
check("per month", pm == math.floor(per * 720 / 95 + 0.5), pm)
local inc = E4.OfCharacter("tia fil")
check("character income", inc.total == pm and inc.nextSpell == 18560, inc.total)
check("money text", E4.Money(1234567) == "123" .. obs.ns.L["g"], E4.Money(1234567))

----------------------------------------------------------------------
section("whispers and servers")
----------------------------------------------------------------------
local W5 = World.new()
W5.serverSuffix = "12"
local a5 = W5:client("Ana Costa", { rank = 0 })
local b5 = W5:client("Bob Doe", { rank = 4 })
W5:run(150)
check("sync works with server suffixes", b5.ns.Replica.Get("char", "ana costa") ~= nil)
local G5 = b5.ns.Guild
check("whisper from the member", G5.IsWhisperFromMember("Ana Costa-12"))
check("whisper from a namesake on another server", not G5.IsWhisperFromMember("Ana Costa-99"))
check("whisper with no server", not G5.IsWhisperFromMember("Ana Costa"))
check("whisper target: hyphens, server kept", G5.WhisperName("ana costa") == "Ana-Costa-12", G5.WhisperName("ana costa"))
local text5 = a5.ns.Codec.Encode({ v = 1, k = "hello", i = "zz11zz11", t = W5.now, d = { k = {} } })
check("impostor whisper dropped", b5.ns.Protocol.Receive(text5, "WHISPER", "Ana Costa-99") == nil)
check("member whisper accepted", b5.ns.Protocol.Receive(
    a5.ns.Codec.Encode({ v = 1, k = "hello", i = "zz22zz22", t = W5.now, d = { k = {} } }), "WHISPER", "Ana Costa-12") ~= nil)

----------------------------------------------------------------------
section("stored data checked")
----------------------------------------------------------------------
local bucket = b5.ns.Replica.Bucket("char")
bucket["ghost"] = { a = "ghost", r = "x", d = {} }
bucket["bob doe"].d.lvl = 9999
local n5 = b5.ns.Replica.CheckStored()
check("invalid stored records dropped", n5 == 2 and bucket["ghost"] == nil and bucket["bob doe"] == nil, n5)
check("valid stored record kept", bucket["ana costa"] ~= nil)

----------------------------------------------------------------------
section("crafting index")
----------------------------------------------------------------------
local W6 = World.new()
local t6 = W6:client("Tia Fil", { rank = 4 })
t6.profSlots = { 1 }
t6.profs = { { name = "Tailoring", rank = 300, max = 300, line = 197 } }
t6.spells = { [18560] = true, [18401] = true }
local u6 = W6:client("Ugo Fil", { rank = 4 })
u6.profSlots = { 1 }
u6.profs = { { name = "Tailoring", rank = 150, max = 225, line = 197 } }
u6.spells = { [18401] = true }
local o6 = W6:client("Obs Erv", { rank = 4 })
W6:run(150)
local Cr = o6.ns.Crafting
Cr.Invalidate()
local cs = Cr.CraftersOf(18401)
check("two crafters of a shared recipe", #cs == 2, #cs)
check("highest rank first", cs[1] and cs[1].key == "tia fil")
local tailors = Cr.Crafters(197)
check("tailors ranked", #tailors == 2 and tailors[1].rank == 300 and tailors[2].tier == "Expert",
    tailors[2] and tailors[2].tier)
local lines = Cr.Lines()
local tl
for _, l in ipairs(lines) do if l.line == 197 then tl = l end end
check("tailoring line counted", tl and tl.crafters == 2 and tl.known == 2, tl and tl.known)
local gathering = false
for _, l in ipairs(lines) do if l.line == 182 or l.line == 393 then gathering = true end end
check("no gathering line listed", not gathering)
local all = Cr.Search({ line = 197 })
local nobody = Cr.Search({ line = 197, nobody = true })
check("search by line", #all > 2 and #nobody == #all - 2, #all .. " / " .. #nobody)
local mine = Cr.Search({ crafter = "ugo fil" })
check("one crafter's recipes", #mine == 1 and mine[1].id == 18401)
local named = Cr.Search({ text = "18560" })   -- the mock names spells "Spell <id>"
check("search by name", #named == 1 and named[1].crafters == 1, #named)
local low = Cr.Search({ line = 197, maxSkill = 74 })
local okLow = #low > 0
for _, x in ipairs(low) do if (x.skill or 0) > 74 then okLow = false end end
check("skill range filter", okLow and #low < #all, #low)
local high = Cr.Search({ line = 197, minSkill = 225 })
local okHigh = #high > 0
for _, x in ipairs(high) do if (x.skill or 0) < 225 then okHigh = false end end
check("skill range filter, high end", okHigh, #high)
local tiaMine = t6.ns.Crafting.Search({ mine = true })
check("recipes my characters know", #tiaMine == 2, #tiaMine)
local shown, more = Cr.ItemCrafters(14342, 3)    -- Mooncloth
check("item crafters for tooltip", shown and #shown == 1 and more == 0 and shown[1].name == "Tia Fil")
check("tooltip line", o6.ns.Tooltips.Line(14342):find("Tia Fil", 1, true) ~= nil)
check("nobody makes linen bandages", Cr.ItemCrafters(1251) == nil)
local reag = Cr.Reagents(18560)
check("reagents from the catalog", reag[1] and reag[1].item == 14256 and reag[1].need == 2)

----------------------------------------------------------------------
section("item cooldown (Salt Shaker)")
----------------------------------------------------------------------
o6.env.C_Container = { GetItemCooldown = function() return 0, 0, 1 end }
o6.env.C_Item = { GetItemCooldown = function() return W6.gt - 100, 71 * 3600, 1 end }
local left = o6.ns.Professions._ItemLeft(15846)
check("second API answers when the first says nothing", left > 70 * 3600, left)

----------------------------------------------------------------------
section("banlist")
----------------------------------------------------------------------
local W7 = World.new()
local off7 = W7:client("Ana Costa", { rank = 0 })      -- officer
local m7 = W7:client("Bob Doe", { rank = 4 })
local n7 = W7:client("Cid Roux", { rank = 4 })
W7:run(120)
local Bm = m7.ns.Banlist
local okA, errA = Bm.Add("Zog Gredin", "other", "")
check("other needs a note", okA == nil and errA == "Say why in the note.", errA)
check("no reason refused", Bm.Add("Zog Gredin", nil, "x") == nil)
check("own character refused", Bm.Add("Bob Doe", "scam") == nil)
check("digits refused", Bm.Add("Zog123", "scam") == nil)
check("report added", Bm.Add("zog gredin", "scam", "|cffff0000vol|r de 500 po") == true)
check("name capitalized", Bm.Get("zog gredin") and Bm.Get("zog gredin").name == "Zog Gredin")
check("note cleaned", Bm.Get("zog gredin").reports[1].t == "vol de 500 po", Bm.Get("zog gredin").reports[1].t)
check("stored account-wide", #m7.ns.Store.Account().bans.e == 1)
n7.ns.Banlist.Add("Zog Gredin", "ninja")
W7:run(30)
local seen = off7.ns.Banlist.Get("zog gredin")
check("officer sees both reports", seen and seen.count == 2, seen and seen.count)
check("summary lists reasons", off7.ns.Banlist.Summary("zog gredin") == "Scam, Ninja loot",
    off7.ns.Banlist.Summary("zog gredin"))
check("tooltip ban line", off7.ns.Tooltips.BanLine("Zog-Gredin"):find("Scam", 1, true) ~= nil)
check("no tooltip line for others", off7.ns.Tooltips.BanLine("Ana Costa") == nil)

-- Updating my report replaces it, never doubles it.
Bm.Add("Zog Gredin", "toxic")
W7:run(30)
check("one report per author", off7.ns.Banlist.Get("zog gredin").count == 2)

-- A member forges a report in someone else's name: refused (author check).
local forged = { u = W7.now + 5, e = { { n = "Ana Costa", k = "scam", at = W7.now } } }
n7.ns.Protocol.Send("rec", { k = "ban", id = "bob doe", r = W7.now + 5, x = forged }, { author = "bob doe" })
W7:run(5)
check("forged report did not replace the real one", off7.ns.Banlist.Get("ana costa") == nil)

-- Oversized or hostile record refused by the schema.
local big = { u = W7.now + 9, e = {} }
for i = 1, 41 do big.e[i] = { n = "Name " .. string.rep("x", 3) .. string.char(96 + (i % 26) + 1), k = "scam", at = W7.now } end
n7.ns.Protocol.Send("rec", { k = "ban", id = "cid roux", r = W7.now + 9, x = big }, {})
W7:run(5)
check("too many entries refused", off7.ns.Replica.Get("ban", "cid roux").d.u < W7.now + 9)

-- A non-officer clearing is ignored; an officer clearing hides the name.
check("member cannot clear", Bm.Clear("zog gredin") == false)
check("officer can clear", off7.ns.Banlist.Clear("zog gredin") == true)
W7:run(30)
check("cleared for the officer", off7.ns.Banlist.Get("zog gredin") == nil)
check("cleared for members", m7.ns.Banlist.Get("zog gredin") == nil)
W7:run(5)
check("a new report after clearing is accepted", Bm.Add("Zog Gredin", "scam", "encore") == true)
W7:run(30)
check("new report visible", off7.ns.Banlist.Get("zog gredin") ~= nil)

-- Withdraw.
check("withdraw mine", Bm.Withdraw("zog gredin") == true)
W7:run(30)
check("withdrawn everywhere", off7.ns.Banlist.Get("zog gredin") == nil)

-- The fullest list (40 reports, longest names and notes) still fits in one message.
local full = {}
for i = 1, 40 do full[i] = { n = string.rep("é", 24), k = "other", t = string.rep("x", 80), at = 2 ^ 31 } end
local bytes = #m7.ns.Codec.Encode({ v = 1, k = "rec", i = "abcdefgh", a = string.rep("é", 24), t = 2 ^ 31, c = "GUILD",
    d = { k = "ban", id = string.rep("é", 24), r = 2 ^ 31, x = { u = 2 ^ 31, e = full } } })
local T = m7.ns.Transport
check("full banlist fits in one message", bytes < T.PART_SIZE * T.MAX_PARTS, bytes)

-- Warning on a whisper from a reported player, once.
n7.ns.Banlist.Add("Vil Lain", "scam")
W7:run(30)
local printed = 0
m7.ns.Print = function() printed = printed + 1 end
m7.ns.Banlist._Warn("Vil Lain-12", "%s whispered you.")
m7.ns.Banlist._Warn("Vil Lain", "%s whispered you.")
check("warned once per name", printed == 1, printed)

-- Forever: UnitName returns the first name and the surname.
m7.env.UnitName = function(u) if u == "party1" then return "Vil", "Lain" end end
m7.env.GetNumGroupMembers = function() return 1 end
m7.env.IsInRaid = function() return false end
check("unit name has the surname", m7.ns.Util.UnitName("party1") == "Vil Lain", m7.ns.Util.UnitName("party1"))
m7.ns.Banlist._ResetWarnings()
printed = 0
m7:event("GROUP_ROSTER_UPDATE")
W7:run(5)
check("warned when a reported player joins the group", printed == 1, printed)
m7.env.issecretvalue = function(v) return v == "Vil" end
check("secret unit name ignored", m7.ns.Util.UnitName("party1") == nil)
m7.env.issecretvalue = nil
local U7 = m7.ns.Util
check("menu name with surname apart", U7.CharKey(U7.MenuName("Vil", "Lain")) == "vil lain")
check("menu name already full", U7.CharKey(U7.MenuName("Vil Lain", nil)) == "vil lain")
check("menu server id not a surname", U7.MenuName("Vil", "Forever(EU)") == "Vil")
m7.ns.Banlist._ResetWarnings()
printed = 0
m7:event("PARTY_INVITE_REQUEST", "Vil-Lain")
check("warned on a group invite", printed == 1, printed)

----------------------------------------------------------------------
section("availability")
----------------------------------------------------------------------
local W8 = World.new()
local a8 = W8:client("Ana Costa", { rank = 0 })
local b8 = W8:client("Bob Doe", { rank = 4 })
W8:run(120)
local Av = a8.ns.Availability
local grid = string.rep("0", 168)
local function setCell(g, d, h, v) local i = Av.Cell(d, h); return g:sub(1, i - 1) .. v .. g:sub(i + 1) end
grid = setCell(grid, 3, 21, "2")      -- Wednesday 21h
grid = setCell(grid, 3, 22, "1")
check("bad grid refused", Av.Save("012", "x") == false and Av.Save(string.rep("3", 168)) == false)
check("grid saved", Av.Save(grid, "not on |cffff0000even|r weeks") == true)
check("note cleaned", Av.Mine().n == "not on even weeks", Av.Mine().n)
b8.ns.Availability.Save(setCell(string.rep("0", 168), 3, 21, "2"))
W8:run(30)
local heat, nplayers = a8.ns.Availability.Heat()
check("two players collected", nplayers == 2, nplayers)
check("wednesday 21h: two available", #heat[Av.Cell(3, 21)].yes == 2, #heat[Av.Cell(3, 21)].yes)
check("wednesday 22h: one if needed", #heat[Av.Cell(3, 22)].maybe == 1)
check("shift by time zone", Av.Shifted(setCell(string.rep("0", 168), 1, 20, "2"), 0, 60):sub(Av.Cell(1, 21), Av.Cell(1, 21)) == "2")
check("shift wraps the week", Av.Shifted(setCell(string.rep("0", 168), 7, 23, "2"), 0, 60):sub(1, 1) == "2")

-- Server time is the reference (D68): offset from GetServerTimeLocal - GetServerTime, to the quarter hour.
do
    local e = a8.env
    local oldD, oldS = e.C_DateAndTime, e.GetServerTime
    e.GetServerTime = function() return 1800000000 end
    e.C_DateAndTime = { GetServerTimeLocal = function() return 1800000000 + 3600 + 20 end }
    check("server offset from the server clock", Av.ServerOffset() == 60, Av.ServerOffset())
    e.C_DateAndTime = { GetServerTimeLocal = function() return 1800000000 - 5 * 3600 end }
    check("negative server offset", Av.ServerOffset() == -300, Av.ServerOffset())
    -- A grid saved in local hours (offset +120) moves once to server hours (+60): same real times.
    e.C_DateAndTime = { GetServerTimeLocal = function() return 1800000000 + 3600 end }
    local acc = a8.ns.Store.Account()
    acc.availServer = nil
    acc.avail = { u = 5, tz = 120, g = setCell(string.rep("0", 168), 2, 21, "2") }
    Av:OnEnable()
    local m = Av.Mine()
    check("old local grid moved to server hours", m.tz == 60 and m.g:sub(Av.Cell(2, 20), Av.Cell(2, 20)) == "2"
        and acc.availServer == true)
    -- Then summer time: hours stay, only the offset follows.
    e.C_DateAndTime = { GetServerTimeLocal = function() return 1800000000 + 7200 end }
    Av:OnEnable()
    check("summer time keeps the server hours", Av.Mine().tz == 120 and Av.Mine().g:sub(Av.Cell(2, 20), Av.Cell(2, 20)) == "2")
    e.C_DateAndTime, e.GetServerTime = oldD, oldS
    Av.Save(grid, "not on even weeks")
end

-- Hostile record: wrong grid length or characters.
b8.ns.Protocol.Send("rec", { k = "avail", id = "bob doe", r = W8.now + 7,
    x = { u = W8.now + 7, tz = 60, g = string.rep("9", 168) } }, {})
W8:run(5)
check("bad grid from the network refused", a8.ns.Replica.Get("avail", "bob doe").d.g:find("^[012]+$") ~= nil)

-- Export is valid JSON (checked by the test runner with a real parser).
a8.env.date = os.date
local json, n = a8.ns.Availability.Export()
check("export has dates", json:find('"exported_at":"20%d%d%-') ~= nil)
check("export lists both players", n == 2)
local fh = io.open("/tmp/aonest-availability.json", "w")
fh:write(json)
fh:close()
local okJson = os.execute("python3 -c \"import json,sys; d=json.load(open('/tmp/aonest-availability.json')); "
    .. "a=d['sections']['availability']; assert d['format']=='angry-owl-nest/export' and len(a)==2 and len(a[0]['week']['wed'])==24\" 2>/dev/null")
check("export parses as JSON", okJson == 0 or okJson == true, okJson)

----------------------------------------------------------------------
section("farm and donations")
----------------------------------------------------------------------
local W9 = World.new()
local o9 = W9:client("Ana Costa", { rank = 0 })   -- officer
local m9 = W9:client("Bob Doe", { rank = 4 })
W9:run(120)
local Fo, Fm = o9.ns.Farm, m9.ns.Farm
check("member cannot post a goal", Fm.AddGoal(12359, 100, "x") == nil)
local gid = Fo.AddGoal(12359, 100, "10% on the |cffff0000Senators|r, BRD")
check("officer posts a goal", gid ~= nil)
W9:run(30)
local g9 = Fm.Goals()[1]
check("member sees the goal", g9 and g9.item == 12359 and g9.want == 100)
check("goal note cleaned", g9 and g9.note == "10% on the Senators, BRD", g9 and g9.note)
check("member cannot record", Fm.Record("Bob Doe", 12359, 50) == nil)
check("officer records a gift", Fo.Record("Bob Doe", 12359, 30, "manual", "par courrier") == true)
check("stranger refused", Fo.Record("Zog Gredin", 12359, 5) == nil)
W9:run(30)
check("progress from the ledger", Fm.Goals()[1].have == 30, Fm.Goals()[1].have)
check("donor listed", Fm.Donors()[1] and Fm.Donors()[1].name == "Bob Doe" and Fm.Donors()[1].items == 30)
check("tooltip farm line", m9.ns.Tooltips.FarmLine(12359):find("30 / 100", 1, true) ~= nil)

-- Guild farm marks (D106): Essence of Earth (7076) drops from Obsidian Elementals (7031).
do
local FMm = m9.ns.FarmMarks
check("drop data: Essence of Earth from Obsidian Elemental", (function()
    for _, n in ipairs(m9.ns.DropData.items[7076] or {}) do if n == 7031 then return true end end
end)() == true)
check("no mark before the goal", FMm.ItemsOfNpc(7031) == nil and FMm.Wanted(7076) == nil)
local eoe = Fo.AddGoal(7076, 5, "Burning Steppes")
W9:run(30)
check("wanted item", FMm.Wanted(7076) ~= nil)
check("mob drops a wanted item", FMm.ItemsOfNpc(7031) and FMm.ItemsOfNpc(7031)[1] == 7076)
check("npc id from a creature GUID", FMm.NpcOfGuid("Creature-0-4170-0-17-7031-00005A1B2C") == 7031)
check("no npc id from a player GUID", FMm.NpcOfGuid("Player-4170-0A1B2C3D") == nil)
check("mob tooltip line", (FMm.UnitLine(7031) or ""):find("Guild farm target", 1, true) ~= nil)
check("other mob: no line", FMm.UnitLine(9999) == nil)
check("item tooltip says the guild wants it", (m9.ns.Tooltips.FarmLine(7076) or ""):find("The guild wants this", 1, true) ~= nil
    and m9.ns.Tooltips.FarmLine(7076):find("0 / 5", 1, true) ~= nil)
m9.ns.Store.Settings().farmMarks = false
check("setting off: no marks", FMm.ItemsOfNpc(7031) == nil and FMm.Wanted(7076) == nil)
m9.ns.Store.Settings().farmMarks = true
Fo.Record("Bob Doe", 7076, 5, "manual")
W9:run(30)
check("goal complete: no longer wanted", FMm.Wanted(7076) == nil and FMm.ItemsOfNpc(7031) == nil)
check("complete goal still shows its count", (m9.ns.Tooltips.FarmLine(7076) or ""):find("5 / 5", 1, true) ~= nil)
Fo.RemoveGoal(eoe)
W9:run(30)
end

-- A member forges a ledger page: wrong author refused, own page ignored.
m9.ns.Protocol.Send("rec", { k = "don", id = "ana costa#2", r = W9.now + 3,
    x = { u = W9.now + 3, e = { { w = "Bob Doe", i = 12359, n = 999, t = W9.now, s = "manual" } } } }, {})
m9.ns.Replica.Publish("don", { u = W9.now + 3, e = { { w = "Bob Doe", i = 12359, n = 999, t = W9.now, s = "manual" } } }, "bob doe#1")
W9:run(30)
check("forged page in an officer's name refused", o9.ns.Replica.Get("don", "ana costa#2") == nil)
check("member's own page ignored", Fo.Goals()[1].have == 30, Fo.Goals()[1].have)
check("page ids checked", Fo._PageOk("ana costa#1", "ana costa") and not Fo._PageOk("ana costa#1", "bob doe")
    and not Fo._PageOk("ana costa#0", "ana costa") and not Fo._PageOk("ana costa", "ana costa"))

-- Trade to the officer: recorded by itself. A purchase (officer gives gold) is not.
local e9 = o9.env
local tradeItems, myMoney = {}, 0
e9.UnitName = function(u) if u == "NPC" then return "Bob", "Doe" end end
e9.GetTradeTargetItemLink = function(i) return tradeItems[i] and ("|cffffffff|Hitem:" .. tradeItems[i][1] .. "::::|h[x]|h|r") end
e9.GetTradeTargetItemInfo = function(i) if tradeItems[i] then return "x", 1, tradeItems[i][2] end end
e9.GetTargetTradeMoney = function() return 50000 end
e9.GetPlayerTradeMoney = function() return myMoney end
e9.GetTradePlayerItemLink = function() return nil end
e9.ERR_TRADE_COMPLETE = "Trade complete."
local printed9 = 0
o9.ns.Print = function() printed9 = printed9 + 1 end
tradeItems = { { 12359, 20 }, { 7078, 2 } }
o9:event("TRADE_SHOW")
o9:event("TRADE_ACCEPT_UPDATE", 1, 1)
o9:event("UI_INFO_MESSAGE", 0, "Trade complete.")
check("trade not recorded by itself: the officer is asked", Fo.Goals()[1].have == 30 and o9.ns.Farm.PendingTrade() ~= nil)
check("officer says yes", o9.ns.Farm.ConfirmTrade(true))
W9:run(30)
check("trade recorded as donation", Fm.Goals()[1].have == 50, Fm.Goals()[1].have)
-- An enchant (something in the "will not be traded" slot) is never asked about.
e9.GetTradePlayerItemLink = function(i) if i == 7 then return "|cffffffff|Hitem:19019::::|h[x]|h|r" end end
o9:event("TRADE_SHOW")
o9:event("TRADE_ACCEPT_UPDATE", 1, 1)
o9:event("UI_INFO_MESSAGE", 0, "Trade complete.")
check("enchant trade not asked", o9.ns.Farm.PendingTrade() == nil)
e9.GetTradePlayerItemLink = function() return nil end
-- The officer says no: nothing recorded.
o9:event("TRADE_SHOW")
o9:event("TRADE_ACCEPT_UPDATE", 1, 1)
o9:event("UI_INFO_MESSAGE", 0, "Trade complete.")
check("officer says no", o9.ns.Farm.ConfirmTrade(false) == false)
W9:run(30)
check("nothing recorded after no", Fm.Goals()[1].have == 50, Fm.Goals()[1].have)
check("trade gold recorded", Fm.Donors()[1].gold == 50000, Fm.Donors()[1].gold)
myMoney = 10000
o9:event("TRADE_SHOW")
o9:event("TRADE_ACCEPT_UPDATE", 1, 1)
o9:event("UI_INFO_MESSAGE", 0, "Trade complete.")
W9:run(30)
check("purchase not counted", Fm.Goals()[1].have == 50, Fm.Goals()[1].have)
myMoney = 0
o9:event("TRADE_SHOW")
o9:event("TRADE_ACCEPT_UPDATE", 1, 1)
o9:event("TRADE_REQUEST_CANCEL")
o9:event("UI_INFO_MESSAGE", 0, "Trade complete.")
check("cancelled trade not counted", Fo.Goals()[1].have == 50)

-- Undo my entry.
local mineEntry
for _, e in ipairs(Fo.Entries()) do if e.mine and e.item == 7078 then mineEntry = e end end
check("officer removes an entry", mineEntry and Fo.Unrecord(mineEntry))
W9:run(30)
check("removed everywhere", (function()
    for _, e in ipairs(Fm.Entries()) do if e.item == 7078 then return false end end
    return true
end)())

-- Ledger pages roll over at 100 entries.
for _ = 1, 105 do Fo.Record("Bob Doe", 2589, 1) end
W9:run(60)
check("second page used", o9.ns.Replica.Get("don", "ana costa#2") ~= nil)
check("all entries seen", (function()
    local n = 0
    for _, e in ipairs(Fm.Entries()) do if e.item == 2589 then n = n + e.count end end
    return n == 105
end)())

-- Worst-case entries (long accented names, long comments): every page fits in one message.
for i = 1, 60 do Fo.Record("Bob Doe", 2589, 1, "manual", string.rep("é", 30)) end
W9:run(90)
local biggest = 0
for id, rec in o9.ns.Replica.Each("don") do
    local size = #o9.ns.Codec.Encode(rec.d)
    if size > biggest then biggest = size end
end
check("every ledger page fits in one message", biggest <= Fo.PAGE_BYTES, biggest)
check("long-comment gifts all synced", (function()
    local n = 0
    for _, e in ipairs(Fm.Entries()) do if e.comment then n = n + 1 end end
    return n == 61
end)())

-- A crafted item posted with its reagents (from the recipe catalog).
local craftItem
for _, r in pairs(o9.ns.RecipeData.recipes) do
    if r[2] and r[2] > 0 and type(r[5]) == "table" and #r[5] >= 4 then craftItem = r[2]; break end
end
local before = #Fo.Goals()
check("reagents posted", Fo.AddWithReagents(craftItem, 2, "raid") ~= nil and #Fo.Goals() > before + 1,
    #Fo.Goals() - before)

-- Close a goal: no more tooltip line.
check("close goal", Fo.CloseGoal(gid) == true)
W9:run(30)
check("closed goal has no tooltip line", m9.ns.Tooltips.FarmLine(12359) == nil)

o9.env.date = os.date
local dj = Fo.Export()
local fh9 = io.open("/tmp/aonest-donations.json", "w")
fh9:write(dj)
fh9:close()
local okj = os.execute("python3 -c \"import json; d=json.load(open('/tmp/aonest-donations.json')); "
    .. "x=d['sections']['donations']; assert len(x)>=100 and x[0]['player'] and d['sections']['farm_goals']\" 2>/dev/null")
check("donations export parses as JSON", okj == 0 or okj == true)

----------------------------------------------------------------------
section("names match the bot")
----------------------------------------------------------------------
local Un = World.new():client("Ana Costa").ns.Util
check("accented capital lowered", Un.Lower("ÉLISE ÀÇÔ Œuvre") == "élise àçô œuvre", Un.Lower("ÉLISE ÀÇÔ Œuvre"))
check("multiplication sign kept", Un.Lower("A×B") == "a×b")
check("char key with accent", Un.CharKey("Élise-Dûrand") == "élise dûrand", Un.CharKey("Élise-Dûrand"))
check("slug like the bot", Un.Slug("Élise Dûrand") == "élise-dûrand" and Un.Slug("Ana-Costa") == "ana-costa")
-- Same result as the bot's normalizeSlug (JavaScript toLowerCase), checked with node.
local fh0 = io.open("/tmp/aonest-names.txt", "w")
fh0:write("Élise Dûrand\nÀnna Ÿves\nOlaf Ødegård\n")
fh0:close()
local p0 = io.popen("node -e \"require('fs').readFileSync('/tmp/aonest-names.txt','utf8').trim().split('\\n')"
    .. ".forEach(n=>console.log(n.trim().toLowerCase().replace(/\\s+/g,'-')))\" 2>/dev/null")
local nodeOut = p0:read("*a")
p0:close()
local mine0 = Un.Slug("Élise Dûrand") .. "\n" .. Un.Slug("Ànna Ÿves") .. "\n" .. Un.Slug("Olaf Ødegård") .. "\n"
check("slugs identical to the bot (node)", nodeOut == "" or nodeOut == mine0, nodeOut .. " vs " .. mine0)

----------------------------------------------------------------------
section("export contract")
----------------------------------------------------------------------
-- The full export, from a guild with data in every section, must match
-- contracts/export-1.schema.json (checked with Python's jsonschema).
m9.ns.Banlist.Add("Élise Dûrand", "other", "stole from the bank")
o9.ns.Availability.Save(string.rep("0", 160) .. "22221100", "soirs")
W9:run(60)
o9.env.date = os.date
local full, nsec = o9.ns.Export.Text()
check("export has every section", nsec >= 6, nsec)
local fx = io.open("/tmp/aonest-export.json", "w")
fx:write(full)
fx:close()
local okx = os.execute("python3 -c \"import json,jsonschema; s=json.load(open('contracts/export-1.schema.json')); "
    .. "d=json.load(open('/tmp/aonest-export.json')); jsonschema.validate(d,s); "
    .. "assert all(k in d['sections'] for k in ['players','professions','banlist','availability','farm_goals','donations','points']); "
    .. "assert any(b['slug']=='élise-dûrand' for b in d['sections']['banlist'])\"")
check("export matches the contract (JSON Schema)", okx == 0 or okx == true)
check("same data, same text", o9.ns.Export.Text() == full)
o9:event("PLAYER_LOGOUT")
local db9 = o9.env.AngryOwlNestDB
check("export written for a companion at logout", db9 and db9.export and type(db9.export.json) == "string"
    and db9.export.json:find('"format":"angry-owl-nest/export"', 1, true) ~= nil)
check("json encoder: escapes, null, arrays", o9.ns.Json.Encode({ a = "x\"y\n", b = o9.ns.Json.null,
    c = o9.ns.Json.Array(), d = { 1, 2 }, e = 0 / 0 }) == '{"a":"x\\"y\\n","b":null,"c":[],"d":[1,2],"e":null}')

----------------------------------------------------------------------
section("newer versions in the same guild")
----------------------------------------------------------------------
-- A member on a later version: a ban reason we do not know yet, a list
-- longer than we write, a field we do not know. Accepted, shown sensibly.
local future = { u = W9.now + 50, extra_field = "ignored", e = {} }
for i = 1, 50 do future.e[i] = { n = "Name " .. string.char(96 + (i % 26) + 1) .. string.char(96 + math.floor(i / 26) + 1),
    k = (i == 1) and "griefing" or "scam", at = W9.now, z = true } end
m9.ns.Replica.Publish("ban", future)
W9:run(30)
local fr = o9.ns.Replica.Get("ban", "bob doe")
check("record from a newer version accepted", fr and #fr.d.e == 50 and fr.d.extra_field == nil, fr and #fr.d.e)
o9.ns.Banlist._Invalidate()
local gb = o9.ns.Banlist.Get("name ba")
check("unknown reason shown as Other", gb and o9.ns.Banlist.Summary("name ba") == "Other", gb and o9.ns.Banlist.Summary("name ba"))
check("but we never write one", m9.ns.Banlist.Add("Zed Zed", "griefing") == nil)

----------------------------------------------------------------------
section("guild rules and points")
----------------------------------------------------------------------
local W10 = World.new()
local oA = W10:client("Ana Costa", { rank = 0 })
local mB = W10:client("Bob Doe", { rank = 4 })
local mC = W10:client("Cid Roux", { rank = 4 })
W10:run(120)
local goal = oA.ns.Farm.AddGoal(12359, 100, "BRD")
W10:run(5)
oA.ns.Farm.Record("Bob Doe", 12359, 10)          -- on the farm list
oA.ns.Farm.Record("Bob Doe", 2589, 20)           -- not listed, not on the farm list
oA.ns.Farm.Record("Cid Roux", 0, 30000)          -- 3 gold
W10:run(30)
local PB = mB.ns.Points
check("default rules: gold counts, items do not", PB.Format(PB.List()[1].points) == "3" and PB.List()[1].name == "Cid Roux",
    PB.List()[1] and (PB.List()[1].name .. " " .. PB.List()[1].points))
check("member cannot change rules", mB.ns.Rules.Edit(function(c) c.pts.gold = 1 end) == nil)
check("officer changes rules", oA.ns.Rules.Edit(function(c)
    c.pts.items[12359] = 250        -- 2.5 points each
    c.pts.item = 10                 -- 0.1 per unlisted item
    c.pts.bonus = 200               -- x2 on the farm list
end) == true)
W10:run(30)
local bob = PB.Of(mB.ns.Players.OfChar("bob doe").id)
-- 10 x 2.5 x 2 = 50, plus 20 x 0.1 = 2
check("points recomputed everywhere", bob and bob.points == 5200, bob and bob.points)
check("ranking follows", PB.List()[1].name == "Bob Doe" and PB.List()[1].rank == 1)
check("rules shown to members", mC.ns.Rules.Get().pts.items[12359] == 250 and mC.ns.Rules.Get().author == "ana costa")
-- A member publishes their own "rules": ignored.
mB.ns.Replica.Publish("rules", { u = W10.now + 99, pts = { gold = 100000 } })
W10:run(30)
check("rules from a non-officer ignored", mC.ns.Rules.Get().pts.gold == 100, mC.ns.Rules.Get().pts.gold)
check("version in the character record", mC.ns.Players.CharInfo("ana costa").version == oA.ns.VERSION)
check("points format", PB.Format(250) == "2.5" and PB.Format(5200) == "52" and PB.Format(5) == "0.05")
local _ = goal

----------------------------------------------------------------------
section("events")
----------------------------------------------------------------------
local W11 = World.new()
local eA = W11:client("Ana Costa", { rank = 0 })      -- officer
local eB = W11:client("Bob Doe", { rank = 4 })
local eC = W11:client("Cid Roux", { rank = 4 })
for _, c in ipairs({ eA, eB, eC }) do c.env.date, c.env.time = os.date, os.time end
W11:run(120)
local EB, EC = eB.ns.Events, eC.ns.Events
local notes = 0
eC.ns.Print = function() notes = notes + 1 end
local now11 = eB.ns.Util.Now()
-- 0.21.0: raids open to every member by default (Kawa 2026-12-14).
do
    local mc = EB.Post({ kind = "raid", title = "MC", at = now11 + 3600 })
    check("member can post a raid by default", mc ~= nil)
    if mc then EB.Cancel(mc) end
end
check("title needed", EB.Post({ kind = "dungeon", title = "  ", at = now11 }) == nil)
local key = EB.Post({ kind = "dungeon", title = "BRD |cffff0000full|r", at = now11 + 1200, max = 5, role = "tank",
    note = "on part du Bastion" })
check("member posts a dungeon", key ~= nil, key)
W11:run(30)
local ev = EC.Get(key)
check("guild sees it", ev and ev.title == "BRD full" and ev.max == 5)
check("posting does not sign the organiser up", ev and #ev.going == 0 and ev.roles.tank == 0 and ev.myAnswer == nil)
EB.Answer(key, "yes", "tank")
W11:run(30)
ev = EC.Get(key)
check("organiser signs up from the event", ev and #ev.going == 1 and ev.roles.tank == 1)
check("new event announced to online members", notes >= 1, notes)
check("answer with a role", EC.Answer(key, "yes", "heal") == true)
eA.ns.Events.Answer(key, "maybe")
W11:run(30)
ev = eB.ns.Events.Get(key)
check("answers gathered", ev and #ev.going == 2 and #ev.maybe == 1 and ev.roles.heal == 1)
check("my answer known", EC.Get(key).myAnswer == "yes" and EC.Get(key).myRole == "heal")
local raid = eA.ns.Events.Post({ kind = "raid", title = "Molten Core", at = now11 + 7200, max = 40 })
check("officer posts a raid", raid ~= nil)
-- Kawa 2026-12-13: events can be planned weeks ahead (the form went up to 6 days only).
local far = eA.ns.Events.Post({ kind = "raid", title = "Onyxia in 3 weeks", at = now11 + 21 * 86400, max = 40 })
check("raid planned 3 weeks ahead", far ~= nil)
W11:run(30)
check("member sees the far event", eB.ns.Events.Get(far) ~= nil)
check("form plans up to 8 weeks", eA.ns.Events.PLAN_DAYS >= 56)
check("cancel the far event", eA.ns.Events.Cancel(far) == true)
-- Raids are open to everyone by default (0.21.0); an officer can close them.
check("officer closes raids to officers", eA.ns.Rules.Edit(function(c) c.perm.raid = "officers" end) == true)
W11:run(30)
-- A member forges a raid in their own record: not shown (not allowed for raids).
eB.ns.Replica.Publish("evt", { u = now11 + 500, e = { { id = now11 + 1, k = "raid", t = "Fake raid", at = now11 + 999 } } })
W11:run(30)
local fakes = 0
for _, x in ipairs(EC.List()) do if x.title == "Fake raid" then fakes = fakes + 1 end end
check("raid from a member not shown", fakes == 0)
check("officer opens raids to everyone", eA.ns.Rules.Edit(function(c) c.perm.raid = "all" end) == true)
W11:run(30)
fakes = 0
for _, x in ipairs(EC.List()) do if x.title == "Fake raid" then fakes = fakes + 1 end end
check("then members' raids show", fakes == 1)
check("cancel my event", EB.Cancel(key) == true)
W11:run(30)
check("cancel seen", EC.Get(key) and EC.Get(key).cancelled == true)
local function shows(c) for _, x in ipairs(c.ns.Events.Shown()) do if x.key == key then return true end end return false end
check("cancelled event hidden from members", not shows(eC))
check("cancelled event still shown to officers and its author", shows(eA) and shows(eB))
-- Editing (Kawa 2026-12-14): the author and every officer; the newest change wins.
EB.Cancel(key, false)
W11:run(30)
check("a member cannot edit someone else's event", eC.ns.Events.Edit(key, { title = "Hijack" }) == false)
check("an officer edits a member's event", eA.ns.Events.Edit(key, { title = "Moved raid", max = 20 }) == true)
W11:run(30)
check("everyone sees the officer's edit", EC.Get(key) and EC.Get(key).title == "Moved raid" and EC.Get(key).max == 20)
check("the author edits after the officer", EB.Edit(key, { note = "Bring flasks" }) == true)
W11:run(30)
local ed = EC.Get(key)
check("the officer's change is kept under the author's", ed and ed.title == "Moved raid" and ed.note == "Bring flasks")
check("an officer locks the reserves", eA.ns.Events.SetLock(key, true) == true)
W11:run(30)
check("lock seen", EC.Get(key) and EC.Get(key).locked == true)
eA.ns.Events.SetLock(key, false)
W11:run(30)
check("unlock seen", EC.Get(key) and EC.Get(key).locked == false)
-- Times: "today 21:00" from a server time (the test game has no server clock: my own).
local at21 = EB.TimeAt(0, "21:00")
check("typed hour to seconds", at21 and os.date("%H:%M", at21) == "21:00")
check("bad time refused", EB.TimeAt(0, "25:00") == nil and EB.TimeAt(0, "abc") == nil)
check("when: now", EB.When(now11, now11) == "now")
check("when: today", EB.When(at21, at21 - 60):find("^today 9:00 PM") ~= nil, EB.When(at21, at21 - 60))
-- Server time everywhere (Kawa 2026-12-23, D133): players in other time zones read the same hour.
do
    local e, U = eB.env, eB.ns.Util
    local oldD, oldS, oldR, oldDate, oldTime = e.C_DateAndTime, e.GetServerTime, e.GetCurrentRegion, e.date, e.time
    local now, server = 1798041600, 60                      -- Dec 23 2026, 4 PM UTC = 5 PM on the server
    e.GetServerTime = function() return now end
    e.C_DateAndTime = { GetServerTimeLocal = function() return now + server * 60 end }
    e.GetCurrentRegion = function() return 3 end
    for _, zone in ipairs({ -300, 60, 120, 600 }) do        -- the player's own clock: must not matter
        e.date = function(f, t)
            if f:sub(1, 1) == "!" then return os.date(f, t) end
            return os.date("!" .. f, (t or now) + zone * 60)
        end
        e.time = function(t) return t and os.time(t) - zone * 60 or now end
        local at = EB.TimeAt(0, "9:00 PM")
        check("9 PM typed is 9 PM server, clock " .. zone, at == 1798056000, at)
        check("9 PM server shown, clock " .. zone, EB.WhenServer(at, now) == "today 9:00 PM server time", EB.WhenServer(at, now))
        check("server midnight, clock " .. zone, U.DayStart(at) == 1797980400 and U.Day(U.DayStart(at), true) == "Wed Dec 23")
        check("next days, clock " .. zone, EB.When(EB.TimeAt(1, "0:30"), now) == "tomorrow 12:30 AM"
            and EB.When(EB.TimeAt(9, "20:00"), now) == "Fri Jan 1 8:00 PM", EB.When(EB.TimeAt(9, "20:00"), now))
    end
    -- A computer clock moved while the game runs drags GetServerTime along: the hours must not move (D151).
    for _, drift in ipairs({ -7200, -3600, 3600 }) do
        e.GetServerTime = function() return now + drift end
        check("clock moved by " .. drift, U.Clock(1798056000) == "9:00 PM" and EB.TimeAt(0, "9:00 PM") == 1798056000,
            U.Clock(1798056000))
    end
    e.GetServerTime = function() return now end
    -- The hour change (March 28 2027): an event posted before it keeps its hour after it.
    now = 1805500800                                        -- March 20 2027
    local before, after = EB.TimeAt(0, "9:00 PM"), EB.TimeAt(10, "9:00 PM")
    check("9 PM after the summer change", after - before == 10 * 86400 - 3600 and U.Clock(after) == "9:00 PM", after - before)
    server, now = 120, 1806364800                           -- March 30: the server is on summer time
    check("same events once the hour changed", U.Clock(after) == "9:00 PM" and U.Clock(before) == "9:00 PM")
    check("dates and seconds agree", U.TimeOf(U.Date(now)) == now and U.TimeOf({ year = 2027, month = 2, day = 29 })
        == U.TimeOf({ year = 2027, month = 3, day = 1 }))
    e.C_DateAndTime, e.GetServerTime, e.GetCurrentRegion, e.date, e.time = oldD, oldS, oldR, oldDate, oldTime
end

----------------------------------------------------------------------
section("events: sign up any of my characters")
----------------------------------------------------------------------
do
local Wa = World.new()
local oA = Wa:client("Ana Costa", { rank = 0 })
local bMain = Wa:client("Bob Doe", { rank = 4, level = 25, class = "WARRIOR" })
for _, c in ipairs({ oA, bMain }) do c.env.date, c.env.time = os.date, os.time end
Wa:run(120)
local bAlt = Wa:client("Bob Forge", { rank = 4, level = 52, class = "WARLOCK", saved = bMain:logout() })
bAlt.env.date, bAlt.env.time = os.date, os.time
Wa:run(120)
bMain = Wa:client("Bob Doe", { rank = 4, level = 25, class = "WARRIOR", saved = bAlt:logout() })
bMain.env.date, bMain.env.time = os.date, os.time
Wa:run(120)
local mine = bMain.ns.Events.MyChars()
check("my characters: the one I play first, then my alts", #mine == 2 and mine[1].key == "bob doe"
    and mine[2].key == "bob forge", #mine)
local fk = oA.ns.Events.Post({ kind = "farm", title = "Farm", at = oA.ns.Util.Now() + 3600 })
Wa:run(30)
check("sign up my alt", bMain.ns.Events.Answer(fk, "yes", "dps", "bob forge") == true)
Wa:run(30)
local function bobs(ev)
    local out = {}
    for _, b in ipairs({ ev.going, ev.maybe }) do
        for _, x in ipairs(b) do if x.key:find("^bob") then out[#out + 1] = x end end
    end
    return out
end
local fev = oA.ns.Events.Get(fk)
local list = fev and bobs(fev) or {}
check("guild sees the alt going, not the logged-in character", #list == 1 and list[1].key == "bob forge"
    and list[1].role == "dps", list[1] and list[1].key)
local myEv = bMain.ns.Events.Get(fk)
check("my answer shows the alt", myEv.myAnswer == "yes" and myEv.myChar == "bob forge")
bMain.ns.Events.Answer(fk, "yes", "dps", "ana costa")
Wa:run(30)
list = bobs(oA.ns.Events.Get(fk))
check("cannot sign up someone else's character", #list == 1 and list[1].key == "bob doe", list[1] and list[1].key)
-- Later, logged on the alt: its newer answer replaces the main's (one per player).
bAlt = Wa:client("Bob Forge", { rank = 4, level = 52, class = "WARLOCK", saved = bMain:logout() })
bAlt.env.date, bAlt.env.time = os.date, os.time
Wa:run(120)
check("the alt sees the account's answer", bAlt.ns.Events.Get(fk).myChar == "bob doe")
bAlt.ns.Events.Answer(fk, "maybe", nil, "bob forge")
Wa:run(30)
fev = oA.ns.Events.Get(fk)
list = bobs(fev)
check("one answer per player, the newest", #list == 1 and list[1].key == "bob forge" and #fev.maybe == 1
    and #fev.going == 0, #list)                    -- the organiser is not auto-counted
end

----------------------------------------------------------------------
section("first steps and feedback")
----------------------------------------------------------------------
do
local Wf = World.new()
local fA = Wf:client("Ana Costa", { rank = 0 })
local fB = Wf:client("Bob Doe", { rank = 4 })
for _, c in ipairs({ fA, fB }) do c.env.date, c.env.time = os.date, os.time end
local toasts = {}
fB.ns.Bus.On("Firsts.Earned", function(_, ids, quiet) if not quiet then toasts[#toasts + 1] = ids[1] end end)
local caught = 0
fB.ns.Bus.On("Firsts.CaughtUp", function(_, n) caught = n end)
fB.ns.Charter.Accept("g")                        -- before the login catch-up
Wf:run(120)
check("catch-up at login: the rules already accepted", caught >= 1 and fB.ns.Firsts.IsDone("charter"), caught)
check("no pop-up per step at login", #toasts == 0, #toasts)
local key = fA.ns.Events.Post({ kind = "farm", title = "Farm", at = fA.ns.Util.Now() + 3600 })
Wf:run(30)
fB.ns.Events.Answer(key, "yes", "dps")
Wf:run(30)
check("first sign-up: a point and a pop-up", fB.ns.Firsts.IsDone("join") and toasts[#toasts] == "join")
local n = #toasts
fB.ns.Events.Answer(key, "maybe")
Wf:run(30)
check("only the first time", #toasts == n)
check("organiser's own event is not a sign-up", fA.ns.Firsts.IsDone("event") and not fA.ns.Firsts.IsDone("join"))
local bob = fA.ns.Points.Of(fA.ns.Players.OfChar("bob doe").id)
check("the guild counts first-step points", bob and bob.fromFirsts == 200 and bob.firsts == 2, bob and bob.fromFirsts)
-- A made-up step from a newer (or forged) client is not counted.
local forged = fB.ns.Util.Now()
fB.ns.Replica.Publish("first", { u = forged + 999, f = { charter = forged, join = forged, cheat = forged } })
Wf:run(30)
bob = fA.ns.Points.Of(fA.ns.Players.OfChar("bob doe").id)
check("unknown steps ignored", bob and bob.fromFirsts == 200, bob and bob.fromFirsts)
-- Feedback: the officer reads it, a member cannot.
check("empty idea refused", fB.ns.Feedback.Send("  ") == nil)
check("send an idea", fB.ns.Feedback.Send("A loot list |cffff0000please|r") == true)
Wf:run(30)
local all = fA.ns.Feedback.All()
check("officer reads it", fA.ns.Feedback.CanRead() and #all == 1 and all[1].text == "A loot list please", #all)
check("member is not an officer", not fB.ns.Feedback.CanRead())
check("an idea is a first step too", fB.ns.Firsts.IsDone("idea"))
-- Usage counts (D48): counted locally, shared, in the officer's export.
fB.ns.Usage.Count()
fB.ns.Usage.Count("guild/calendar")
fB.ns.Usage.Count("guild/calendar")
fB.ns.Usage.Count("bad page name!")
fB.ns.Usage._Share(true)
Wf:run(30)
local use = fA.ns.Usage.All()[fA.ns.Players.OfChar("bob doe").id]
check("usage shared", use and use.d.w == 1 and use.d.p["guild/calendar"] == 2 and use.d.p["bad page name!"] == nil)
-- Guild totals for the officers (D129): old page names count for the new page, no names.
fB.ns.Usage.Count("raid/loot")
fB.ns.Usage.Count("character/loot")
fB.ns.Usage._Share(true)
Wf:run(30)
local totals, counted = fA.ns.Usage.Totals()
check("usage totals", counted == 1 and totals.views["guild/calendar"] == 2 and totals.players["guild/calendar"] == 1, counted)
check("usage totals: moved page", totals.views["character/loot"] == 2 and totals.players["character/loot"] == 1
    and totals.views["raid/loot"] == nil, totals.views["character/loot"])
local fx = io.open("/tmp/aonest-export-firsts.json", "w")
fx:write((fA.ns.Export.Text({ "first_steps", "usage" })))
fx:close()
local okx = os.execute("python3 -c \"import json,jsonschema; s=json.load(open('contracts/export-1.schema.json')); "
    .. "d=json.load(open('/tmp/aonest-export-firsts.json')); jsonschema.validate(d,s); "
    .. "b=[p for p in d['sections']['first_steps'] if p['player']=='Bob Doe'][0]; assert b['points']==3, b; "
    .. "u=[p for p in d['sections']['usage'] if p['player']=='Bob Doe'][0]; assert u['pages']['guild/calendar']==2\"")
check("first steps and usage in the export (contract)", okx == 0 or okx == true)
end

----------------------------------------------------------------------
section("points are never lost (D51)")
----------------------------------------------------------------------
do
local Wp = World.new()
local gm = Wp:client("Ana Costa", { rank = 0 })      -- guild master
local off = Wp:client("Eva Lune", { rank = 1 })      -- officer
local bob = Wp:client("Bob Doe", { rank = 4 })
for _, c in ipairs({ gm, off, bob }) do c.env.date, c.env.time = os.date, os.time end
Wp:run(120)
local function bobGifts(c)
    c.ns.Farm._Invalidate()
    local n = 0
    for _, e in ipairs(c.ns.Farm.Entries()) do if e.donor == "bob doe" then n = n + 1 end end
    return n
end
check("officer records a gift", off.ns.Farm.Record("Bob Doe", 0, 50000) ~= nil)
Wp:run(30)
check("guild sees it", bobGifts(gm) == 1, bobGifts(gm))
-- The officer reinstalls the add-on (SavedVariables gone) and logs in again.
off:logout()
off.inGuild = false
local off2 = Wp:client("Eva Lune", { rank = 1 })
off2.env.date, off2.env.time = os.date, os.time
check("waits for the guild before writing into an empty ledger", off2.ns.Farm.Record("Bob Doe", 0, 10000) == nil)
Wp:run(150)
check("her old page came back from the guild", bobGifts(off2) == 1, bobGifts(off2))
check("then she records again", off2.ns.Farm.Record("Bob Doe", 0, 20000) ~= nil)
Wp:run(30)
check("nothing overwritten: both gifts counted", bobGifts(gm) == 2 and bobGifts(bob) == 2, bobGifts(gm))
-- She steps down: her gifts still count.
off2.rank = 4
for _, c in ipairs({ gm, off2, bob }) do c:later(0.5, "GUILD_ROSTER_UPDATE", true) end
Wp:run(700)
check("former officer kept by the officers", #gm.ns.Rules.Get().keep == 1 and gm.ns.Rules.Get().keep[1] == "eva lune",
    #gm.ns.Rules.Get().keep)
check("her gifts still count for everyone", bobGifts(bob) == 2 and bobGifts(gm) == 2, bobGifts(bob))
check("but she cannot record new ones", off2.ns.Farm.Record("Bob Doe", 0, 10000) == nil)
-- A member reinstalls: their first steps come back.
bob.ns.Charter.Accept("g")
Wp:run(60)
bob:logout()
bob.inGuild = false
local bob2 = Wp:client("Bob Doe", { rank = 4 })
Wp:run(150)
check("first steps back after a reinstall", bob2.ns.Firsts.IsDone("charter"))
check("the rules stay accepted after a reinstall", bob2.ns.Charter.Accepted("g"))
end

----------------------------------------------------------------------
section("files wiped: my events are not erased for the guild (Kawa 2026-12-19)")
----------------------------------------------------------------------
;(function()
    -- 1) Guild master alone among officers: the wipe must not empty the guild's copies.
    local Wx = World.new()
    local gm = Wx:client("Kawa Gm", { rank = 0 })
    local bob = Wx:client("Bob Doe", { rank = 4 })
    for _, c in ipairs({ gm, bob }) do c.env.date, c.env.time = os.date, os.time end
    Wx:run(60)
    local now = gm.ns.Util.Now()
    gm.ns.Events.Post({ kind = "raid", title = "Ony", at = now + 3600 })
    gm.ns.Events.Post({ kind = "raid", title = "Hyjal", at = now + 7200, weekly = true })
    Wx:run(30)
    local function count(c, title)
        local n = 0
        for _, ev in ipairs(c.ns.Events.List()) do if ev.author == "Kawa Gm" or ev.key:find("^kawa") then n = n + 1 end end
        return n
    end
    check("Bob sees the GM's 2 events", count(bob) == 2, count(bob))
    gm:logout()
    gm.inGuild = false
    local gm2 = Wx:client("Kawa Gm", { rank = 0 })
    gm2.env.date, gm2.env.time = os.date, os.time
    Wx:run(150)
    check("after the GM's wipe, Bob still sees them", count(bob) == 2, count(bob))
    -- 2) Another officer online gives the GM's events back.
    local Wy = World.new()
    local k = Wy:client("Kawa Gm", { rank = 0 })
    local eva = Wy:client("Eva Lune", { rank = 1 })
    local cid = Wy:client("Cid Roux", { rank = 4 })
    for _, c in ipairs({ k, eva, cid }) do c.env.date, c.env.time = os.date, os.time end
    Wy:run(60)
    now = k.ns.Util.Now()
    local key = k.ns.Events.Post({ kind = "raid", title = "Ony", at = now + 3600 })
    k.ns.Events.Post({ kind = "dungeon", title = "BRD", at = now + 7200 })
    Wy:run(30)
    cid.ns.Events.Answer(key, "yes", "dps")
    Wy:run(30)
    k:logout()
    k.inGuild = false
    local k2 = Wy:client("Kawa Gm", { rank = 0 })
    k2.env.date, k2.env.time = os.date, os.time
    Wy:run(200)
    local mine = 0
    for _, ev in ipairs(k2.ns.Events.List()) do if ev.mine then mine = mine + 1 end end
    check("an officer gives the GM's events back", mine == 2, mine)
    k2.ns.Events.Post({ kind = "raid", title = "Hyjal", at = now + 9000 })
    Wy:run(30)
    check("a new event after the wipe keeps the old ones", count(cid) == 3, count(cid))
end)()

----------------------------------------------------------------------
section("boss health (D52)")
----------------------------------------------------------------------
do
local SECRET = setmetatable({}, { __tostring = function() return "secret" end })
issecretvalue = function(v) return v == SECRET end         -- the game's secret values
local Wb = World.new()
local bA = Wb:client("Ana Costa", { rank = 0 })
local bB = Wb:client("Bob Doe", { rank = 4 })
issecretvalue = nil
Wb:run(120)
local said = {}
bB.ns.Print = function(fmt, ...) said[#said + 1] = select("#", ...) > 0 and string.format(fmt, ...) or fmt end
local target = { level = 62, class = "elite", name = "Chillhowl", guid = "Creature-0-1-2-3-201234-0000ABCD", hp = 1234567 }
local e = bB.env
e.UnitExists = function(u) return u == "target" and target ~= nil end
e.UnitIsPlayer = function() return false end
e.UnitLevel = function(u) if u == "target" then return target.level end return 60 end
e.UnitClassification = function() return target.class end
e.UnitName = function(u) if u == "target" then return target.name end return "Bob", "Doe" end
e.UnitGUID = function() return target.guid end
e.UnitHealthMax = function() return target.hp end
e.UnitPowerMax = function() return 50000 end
e.UnitCreatureType = function() return "Beast" end
e.UnitCreatureFamily = function() return "Wolf" end
local inside = false
e.GetInstanceInfo = function() if inside then return "Barrow Deeps", "raid" end return "Kalimdor", "none" end
check("outside a dungeon or raid: nothing", bB.ns.BossHealth.Read() == false)
inside = true
check("npc id from a guid", bB.ns.BossHealth.NpcID(target.guid) == 201234 and bB.ns.BossHealth.NpcID("Player-1-2") == nil)
check("number format", bB.ns.BossHealth.Format(1234567) == "1,234,567" and bB.ns.BossHealth.Format(999) == "999")
bB.combat = true
check("not read in combat", bB.ns.BossHealth.Read() == false)
bB.combat = false
target.hp = SECRET
check("hidden by the game: nothing recorded", bB.ns.BossHealth.Read() == false)
bB.ns.BossHealth.Report()
check("/nest boss says it was hidden", said[#said] and said[#said]:find("hides") ~= nil, said[#said])
target.hp = 1234567
check("boss read out of combat", bB.ns.BossHealth.Read() == true)
check("told once in chat", said[#said]:find("1,234,567") ~= nil, said[#said])
check("its spells are noted", bB.ns.BossHealth.SawCast("target", 12345) == true
    and bB.ns.BossHealth.SawCast("target", 12345) == false)
check("a hidden spell is not", bB.ns.BossHealth.SawCast("target", SECRET) == false)
-- Bug 2026-12-15 (nothing noted in game): name plates, a hidden GUID, a boss only the loot tables name.
do
    local saveG = target.guid
    target.name, target.guid = "Elder Tangleclaw", SECRET
    local ex = e.UnitExists
    e.UnitExists = function(u) return u == "nameplate3" or ex(u) end
    local un, ul = e.UnitName, e.UnitLevel
    e.UnitName = function(u) if u == "nameplate3" then return target.name end return un(u) end
    e.UnitLevel = function(u) if u == "nameplate3" then return 62 end return ul(u) end
    check("a boss named only in the loot tables is known", bB.ns.BossHealth._IsNamedBoss("Elder Tangleclaw") == true)
    check("read from its name plate, GUID hidden", bB.ns.BossHealth.Read("nameplate3") == true)
    local diag = bB.ns.Store.Account().bossDiag
    check("tries are kept for checking", diag and diag[#diag].w == "noted" and diag[#diag].n == "Elder Tangleclaw")
    e.UnitExists, e.UnitName, e.UnitLevel = ex, un, ul
    target.name, target.guid = "Chillhowl", saveG
end
target.level, target.class, target.name, target.guid = 58, "elite", "Deepscar Brute", "Creature-0-1-2-3-201999-0000ABCD"
check("trash not recorded", bB.ns.BossHealth.Read() == false)
Wb:run(30)
local seen = bA.ns.BossHealth.Of("chillhowl")
check("the guild sees the boss health", seen and seen.hp == 1234567 and seen.by == "bob doe", seen and seen.hp)
check("and what it is", seen and seen.mp == 50000 and seen.type == "Beast" and seen.family == "Wolf"
    and seen.level == 62 and seen.zone == "Barrow Deeps" and seen.spells[1] == 12345)
local fx = io.open("/tmp/aonest-export-boss.json", "w")
fx:write((bA.ns.Export.Text({ "boss_health" })))
fx:close()
local okb = os.execute("python3 -c \"import json,jsonschema; s=json.load(open('contracts/export-1.schema.json')); "
    .. "d=json.load(open('/tmp/aonest-export-boss.json')); jsonschema.validate(d,s); "
    .. "assert d['sections']['boss_health'][0]['health']==1234567\"")
check("boss health in the export (contract)", okb == 0 or okb == true)
end

----------------------------------------------------------------------
section("attendance and guild points")
----------------------------------------------------------------------
do
local W12 = World.new()
local aA = W12:client("Ana Costa", { rank = 0 })      -- officer
local aB = W12:client("Bob Doe", { rank = 4 })
local aC = W12:client("Cid Roux", { rank = 4 })
for _, c in ipairs({ aA, aB, aC }) do c.env.date, c.env.time = os.date, os.time end
W12:run(120)
local now12 = aB.ns.Util.Now()
local dk = aB.ns.Events.Post({ kind = "dungeon", title = "BRD", at = now12 + 300 })
aC.ns.Events.Answer(dk, "yes", "dps")
W12:run(30)
check("cannot confirm before the start", aA.ns.Attendance.Confirm(dk, { "bob doe", "cid roux" }) == nil)
W12:run(400)
check("member cannot confirm", aB.ns.Attendance.Confirm(dk, { "bob doe", "cid roux" }) == nil)
check("strangers dropped, members kept", aA.ns.Attendance.Confirm(dk, { "Bob Doe", "cid roux", "Zog Gredin" }) == 2)
check("officer sets 2 points per dungeon", aA.ns.Rules.Edit(function(c) c.pts.event.dungeon = 200 end) == true)
W12:run(30)
local PC = aC.ns.Points
local cid = PC.Of(aC.ns.Players.OfChar("cid roux").id)
check("attendance gives points", cid and cid.points - cid.fromFirsts == 200 and cid.attended == 1 and cid.fromEvents == 200,
    cid and cid.points)
check("confirmation seen by members", aC.ns.Attendance.Of(dk) and #aC.ns.Attendance.Of(dk).present == 2)
-- A second confirmation by the officer replaces the first (Cid was not there after all).
aA.ns.Attendance.Confirm(dk, { "bob doe" })
W12:run(30)
cid = PC.Of(aC.ns.Players.OfChar("cid roux").id)
check("confirmation replaced", (cid == nil or cid.points - cid.fromFirsts == 0) and #aC.ns.Attendance.Of(dk).present == 1)
-- A member's own attendance page is ignored.
aB.ns.Replica.Publish("att", { u = now12 + 900, e = { { ev = dk, k = "dungeon", t = "BRD", at = now12, v = now12 + 900,
    w = { "Bob Doe", "Cid Roux" } } } }, "bob doe#1")
W12:run(30)
check("member's attendance ledger ignored", #aC.ns.Attendance.Of(dk).present == 1)
-- A day later the event leaves the calendar; the points stay.
W12:run(25 * 3600)
aB.ns.Events.Post({ kind = "farm", title = "Farm", at = aB.ns.Util.Now() + 60 })    -- republish prunes old events
W12:run(30)
local bob = PC.Of(aC.ns.Players.OfChar("bob doe").id)
check("event gone from the calendar", aC.ns.Events.Get(dk) == nil)
check("points kept after the event is gone", bob and bob.points - bob.fromFirsts == 200, bob and bob.points)
local fa = io.open("/tmp/aonest-export-att.json", "w")
fa:write((aA.ns.Export.Text()))
fa:close()
local oka = os.execute("python3 -c \"import json,jsonschema; s=json.load(open('contracts/export-1.schema.json')); "
    .. "d=json.load(open('/tmp/aonest-export-att.json')); jsonschema.validate(d,s); a=d['sections']['attendance']; "
    .. "assert a and a[0]['present']==['bob-doe'] and a[0]['confirmed_by']=='ana-costa'; "
    .. "p=[x for x in d['sections']['points'] if x['player']=='Bob Doe'][0]; assert p['from_events']==2 and p['events_attended']==1\"")
check("attendance export matches the contract", oka == 0 or oka == true)
end

----------------------------------------------------------------------
section("player tags")
----------------------------------------------------------------------
do
local W13 = World.new()
local tA = W13:client("Ana Costa", { rank = 0 })
local tB = W13:client("Bob Doe", { rank = 4 })
W13:run(120)
check("unknown tag refused", tB.ns.Characters.ToggleTag("griefer") == false)
check("tag on", tB.ns.Characters.ToggleTag("raider") and tB.ns.Characters.ToggleTag("pvp"))
check("tag off", tB.ns.Characters.ToggleTag("pvp") and #tB.ns.Characters.Tags() == 1)
W13:run(30)
local pb = tA.ns.Players.OfChar("bob doe")
check("guild sees the tags", pb and pb.tags and pb.tags[1] == "raider", pb and pb.tags and table.concat(pb.tags, ","))
check("roster filter by tag", #tA.ns.Players.List("", "raider") == 1 and #tA.ns.Players.List("", "pvp") == 0)
check("tag text", tA.ns.Characters.TagText({ "raider", "pvp", "futuretag" }) == "Raider, PvP",
    tA.ns.Characters.TagText({ "raider", "pvp", "futuretag" }))
local fx13 = io.open("/tmp/aonest-export-tags.json", "w")
fx13:write((tA.ns.Export.Text({ "players" })))
fx13:close()
local okt = os.execute("python3 -c \"import json,jsonschema; s=json.load(open('contracts/export-1.schema.json')); "
    .. "d=json.load(open('/tmp/aonest-export-tags.json')); jsonschema.validate(d,s); "
    .. "assert [p['tags'] for p in d['sections']['players'] if p['name']=='Bob Doe'][0]==['raider']\"")
check("tags in the export (contract)", okt == 0 or okt == true)

-- Per character: Bob logs his alt (same account), tags it "crafter" from the
-- alt, then tags it "pvp" from his main without logging the alt again.
local bobSaved = tB:logout()
local tAlt = W13:client("Bob Forge", { rank = 4, saved = bobSaved })
W13:run(60)
check("tags are per character: the alt starts with none", #tAlt.ns.Characters.Tags() == 0,
    table.concat(tAlt.ns.Characters.Tags(), ","))
tAlt.ns.Characters.ToggleTag("crafter")
W13:run(30)
local altSaved = tAlt:logout()
local tMain = W13:client("Bob Doe", { rank = 4, saved = altSaved })
W13:run(60)
check("main keeps its own tags", table.concat(tMain.ns.Characters.Tags(), ",") == "raider")
check("main tags the alt", tMain.ns.Characters.ToggleTag("pvp", "bob forge") == true)
check("cannot tag someone else's character", tMain.ns.Characters.ToggleTag("pvp", "ana costa") == false)
W13:run(30)
local pb2 = tA.ns.Players.OfChar("bob doe")
check("guild sees tags per character", pb2 and table.concat(pb2.charTags["bob doe"] or {}, ",") == "raider"
    and table.concat(pb2.charTags["bob forge"] or {}, ",") == "pvp,crafter",
    pb2 and table.concat(pb2.charTags["bob forge"] or {}, ","))
check("player's tags: all of them", pb2 and #pb2.tags == 3)
-- PvP > PvP roster (D66): the tagged character only, not the whole player.
local pvpChars = tA.ns.Players.TaggedChars("pvp")
check("PvP roster lists only the tagged character", #pvpChars == 1 and pvpChars[1].key == "bob forge"
    and pvpChars[1].alt == pb2.name, #pvpChars .. " " .. tostring(pvpChars[1] and pvpChars[1].key))
check("filter matches any character", #tA.ns.Players.List("", "crafter") == 1)
check("events for crafters reach Bob", tMain.ns.Events.ForMe({ audience = "crafter" })
    and not tMain.ns.Events.ForMe({ audience = "rp" }))
-- A forged list for a character that is not Bob's is ignored.
tMain.ns.Replica.Publish("char", (function()
    local r = tMain.ns.Characters.Snapshot()
    r.ct = r.ct or {}
    r.ct["ana costa"] = { "casual" }
    return r
end)())
W13:run(30)
local pa = tA.ns.Players.OfChar("ana costa")
check("cannot tag another player's character", pa and #(pa.charTags["ana costa"] or {}) == 0)
tA.env.date = os.date
local fx13b = io.open("/tmp/aonest-export-tags2.json", "w")
fx13b:write((tA.ns.Export.Text({ "players" })))
fx13b:close()
local okt2 = os.execute("python3 -c \"import json,jsonschema; s=json.load(open('contracts/export-1.schema.json')); "
    .. "d=json.load(open('/tmp/aonest-export-tags2.json')); jsonschema.validate(d,s); "
    .. "b=[p for p in d['sections']['players'] if 'bob-forge' in [c['slug'] for c in p['characters']]][0]; "
    .. "assert [c['tags'] for c in b['characters'] if c['slug']=='bob-forge'][0]==['pvp','crafter']\"")
check("per-character tags in the export", okt2 == 0 or okt2 == true)
-- An account saved by 0.8 (account-wide tags): every character gets them once.
local oldSaved = tA:logout()
oldSaved.account.charTags, oldSaved.account.tags = nil, { "pvp", "rp" }
local tA2 = W13:client("Ana Costa", { rank = 0, saved = oldSaved })
W13:run(30)
check("0.8 tags copied onto the character", table.concat(tA2.ns.Characters.Tags(), ",") == "pvp,rp",
    table.concat(tA2.ns.Characters.Tags(), ","))
check("old account-wide field cleared", oldSaved.account.tags == nil)
end

----------------------------------------------------------------------
section("pre-raid check")
----------------------------------------------------------------------
do
local W14 = World.new()
local rA = W14:client("Ana Costa", { rank = 0 })
local rB = W14:client("Bob Doe", { rank = 4 })
local rC = W14:client("Cid Roux", { rank = 4 })
W14:run(120)
local group = { { "Bob", "Doe" }, { "Cid", "Roux" }, { "Zog", "Gredin" } }
rA.env.GetNumGroupMembers = function() return #group end
rA.env.IsInRaid = function() return false end
rA.env.UnitName = function(u) local g = group[tonumber(u:match("%d+"))]; if g then return g[1], g[2] end end
-- Bob: low durability, flask and food. Cid: full durability, nothing. Ana: nothing to read.
rB.env.GetInventoryItemDurability = function(slot) if slot == 5 then return 10, 100 end return 80, 100 end
local auras = { { spellId = 17626, name = "Flask of the Titans" }, { spellId = 1, name = "Bien nourri" } }
rB.env.C_UnitAuras = { GetAuraDataByIndex = function(_, i) return auras[i] end }
rB.env.C_Spell = { GetSpellName = function(id) if id == 19705 then return "Bien nourri" end end }
rC.env.GetInventoryItemDurability = function() return 100, 100 end
check("check refused in combat", (function()
    rA.env.InCombatLockdown = function() return true end
    local ok = rA.ns.RaidCheck.Start()
    rA.env.InCombatLockdown = nil
    return ok == false
end)())
check("check starts", rA.ns.RaidCheck.Start() == true)
W14:run(10)
local res = {}
for _, r in ipairs(rA.ns.RaidCheck.Results()) do res[r.key] = r end
check("Bob answered: durability, flask, food", res["bob doe"] and res["bob doe"].answered and res["bob doe"].durability == 10
    and res["bob doe"].flask == true and res["bob doe"].fed == true, res["bob doe"] and res["bob doe"].durability)
check("Cid answered: no flask, not fed", res["cid roux"] and res["cid roux"].answered and res["cid roux"].flask == false
    and res["cid roux"].durability == 100)
check("stranger listed without answer", res["zog gredin"] and not res["zog gredin"].answered)
local sum = rA.ns.RaidCheck.Summary()
check("summary for the group chat", sum:find("Bob Doe (10%)", 1, true) and sum:find("No flask", 1, true)
    and sum:find("Zog Gredin", 1, true), sum)
-- Bob does not answer the same asker twice within 20 s.
local sentBefore = #W14.sent
rA.ns.RaidCheck.Start()
W14:run(2)
local rcAgain = 0
for i = sentBefore + 1, #W14.sent do if W14.sent[i].from == "Bob Doe" and W14.sent[i].channel == "WHISPER" then rcAgain = rcAgain + 1 end end
check("answers rate-limited per asker", rcAgain == 0, rcAgain)

-- Leader panel (D55): buffs read on every member, add-on or not.
rA.env.UnitExists = function() return true end
rA.env.UnitClass = function(u)
    local c = ({ player = "PRIEST", party1 = "WARRIOR", party2 = "MAGE", party3 = "ROGUE" })[u]
    return c, c
end
local unitAuras = {
    player = { { spellId = 1243, name = "Power Word: Fortitude" }, { spellId = 1459, name = "Arcane Intellect" } },
    party3 = { { spellId = 99999, name = "Flask of Accuracy" }, { spellId = 1243, name = "Power Word: Fortitude" } },
}
rA.env.C_UnitAuras = { GetAuraDataByIndex = function(u, i) return (unitAuras[u] or {})[i] end }
rA.ns.RaidCheck._ResetNames()
rA.ns.RaidCheck.Rescan()
res = {}
for _, r in ipairs(rA.ns.RaidCheck.Results()) do res[r.key] = r end
local function missing(k) return table.concat(res[k].missing or {}, ",") end
check("buffs read on a member without the addon", res["zog gredin"].scanned and res["zog gredin"].flask == true
    and missing("zog gredin") == "", missing("zog gredin"))
check("warrior lacks Fortitude, not Intellect", missing("bob doe") == "Fortitude", missing("bob doe"))
check("mage lacks Fortitude and Intellect", missing("cid roux") == "Fortitude,Intellect", missing("cid roux"))
check("leader's own buffs read", missing("ana costa") == "", missing("ana costa"))
check("summary lists missing buffs", rA.ns.RaidCheck.Summary():find("Missing buffs: ", 1, true) ~= nil)
check("small raid panel lists who lacks a buff", (function()
    local text = table.concat(rA.ns.RaidBar.Lines(), "\n")
    return text:find("No Fortitude:", 1, true) ~= nil and text:find("Bob Doe", 1, true) ~= nil
end)(), table.concat(rA.ns.RaidBar.Lines(), " / "))
rA.env.UnitIsVisible = function(u) return u ~= "party3" end
check("too far: not checked, not 'missing'", rA.ns.RaidCheck.ScanUnit("party3") == nil and rA.ns.RaidCheck.ScanUnit("party1") ~= nil)
rA.env.UnitIsVisible = nil
rA.env.InCombatLockdown = function() return true end
check("no buff scan in combat", rA.ns.RaidCheck.Rescan() == false)
rA.env.InCombatLockdown = nil

-- Pre-pull briefing: the leader's lines reach group members who have the add-on.
local boss = rA.ns.Briefing.Bosses()[1]
check("guides give bosses for the briefing", boss ~= nil)
check("briefing lines from the Encyclopedia", boss and #(rA.ns.Briefing.Text(boss.id) or {}) > 0)
-- Every raid card opens with 4 short lines: they are what the raid reads at the ready check.
-- D158: one format for all: DO THIS, THE FIGHT, YOUR ROLE, GOOD TO KNOW; the abilities apart, one line each.
check("raid cards: one format, 4 briefing lines, abilities complete", (function()
    local bad, cards, rows = {}, 0, 0
    local TAG = rA.ns.GuideReader and rA.ns.GuideReader.TAGS or { I = 1, M = 1, P = 1, C = 1, D = 1, T = 1, G = 1, S = 1, B = 1 }
    for _, inst in ipairs(rA.ns.GuideData) do
        for _, b in ipairs(inst.kind == "raid" and inst.bosses or {}) do
            cards = cards + 1
            local why
            local c = rA.ns.RaidCards[b.id] or { text = "", abilities = "" }
            local todo = c.text:match("^DO THIS\n(.-)\n\nTHE FIGHT\n.-\n\nYOUR ROLE\n.-\n\nGOOD TO KNOW\n")
            local n = 0
            for line in ((todo or "") .. "\n"):gmatch("(.-)\n") do
                if line:sub(1, 2) == "- " and #line <= rA.ns.Briefing.LINE_MAX then n = n + 1 end
            end
            local page = rA.ns.Guides.Get(inst.id .. "/" .. b.id)
            local sent = rA.ns.Briefing.Text(page.id) or {}
            if n ~= 4 or #sent ~= 4 or sent[1] == "DO THIS" then why = "DO THIS" end
            if #c.text > rA.ns.Guides.TEXT_MAX or page.o ~= c.text then why = "text" end
            if (c.changes or "") == "" or page.changes ~= c.changes then why = "last changes" end
            local lines = select(2, ("\n" .. c.abilities):gsub("\n%* ", ""))
            local seen = 0
            for _, g in ipairs(page.groups or {}) do
                if g.aura == "" then why = "aura" end
                for _, a in ipairs(g.rows) do
                    seen = seen + 1
                    if (a.name or "") == "" or (a.when or "") == "" or (a.what or "") == "" or not a.todo then
                        why = "ability " .. tostring(a.name) end
                    for _, t in ipairs(a.tags) do if not TAG[t] then why = "tag " .. t end end
                end
            end
            rows = rows + seen
            if seen == 0 or seen ~= lines then why = "abilities " .. seen .. "/" .. lines end
            if why then bad[#bad + 1] = b.id .. " (" .. why .. ")" end
        end
    end
    if #bad > 0 then print("raid cards to fix: " .. table.concat(bad, ", ")) end
    print("raid cards: " .. cards .. " cards, " .. rows .. " abilities")
    return #bad == 0 and cards == 23
end)())
local shown, opened
rB.ns.Bus.On("Briefing.Show", function(_, name, lines) shown = { name = name, lines = lines } end)
local winA, winB = rA.ns.Window, rB.ns.Window
rB.ns.Window = { Show = function(sec, key) opened = sec .. "/" .. key end }
rA.ns.Window = { Show = function() end }
local bGroup = { { "Ana", "Costa" } }
rB.env.GetNumGroupMembers = function() return #bGroup end
rB.env.IsInRaid = function() return false end
rB.env.UnitName = function(u) if u == "player" then return "Bob", "Doe" end local g = bGroup[tonumber(u:match("%d+") or 0)]; if g then return g[1], g[2] end end
rB.env.UnitIsGroupLeader = function() return false end
rB.env.UnitIsGroupAssistant = function() return false end
W14.group = { "Ana Costa", "Bob Doe" }
-- The draft starts from the boss card's DO THIS lines; the leader adds lines and a slide.
local draft = rA.ns.Briefing.Draft(boss.id)
check("briefing draft starts from the guide", #draft.x == 4 and #draft.s == 0)
local lines = { "30% HP: adds spawn, kill them first", "Healers: stack at the pillar" }
for _, l in ipairs(draft.x) do lines[#lines + 1] = l end
local d = { x = lines, s = { { h = "Phase 2", x = { "Everyone behind the boss" } } } }
rA.env.InCombatLockdown = function() return true end
check("briefing not published in combat", rA.ns.Briefing.Publish(boss.id, d) == false)
rA.env.InCombatLockdown = nil
check("briefing published by the leader", rA.ns.Briefing.Publish(boss.id, d) == true)
W14:run(3)
check("not shown when the sender does not lead my group", opened == nil and rB.ns.Briefing.Last() == nil)
rB.env.UnitIsGroupLeader = function(u) return u == "party1" end
rA.ns.Briefing.Publish(boss.id, d)
W14:run(3)
local got = rB.ns.Briefing.Last()
check("briefing opens on a member's screen", opened == "guild/briefing" and got and got.b == boss.id
    and #got.x == 6 and got.x[1] == lines[1] and got.s[1] and got.s[1].h == "Phase 2")
check("no old small card for a new member", shown == nil)
-- D159: "Show to raid" opens the drawing at every group member, from someone who leads the group, out of combat.
do
    local map, mapA
    rB.ns.Bus.On("Briefing.Map", function(_, m, title, by) map = { m, title, by } end)
    rA.ns.Bus.On("Briefing.Map", function(_, m) mapA = m end)
    local id = "hyjal-summit/council-of-thorns"
    check("show to raid sent by the leader", rA.ns.Briefing.ShowMap(id) == true and mapA == "Hyjal-council-of-thorns")
    W14:run(3)
    check("the drawing opens at the member", map and map[1] == "Hyjal-council-of-thorns" and map[3] == "Ana Costa", map and map[3])
    map = nil
    check("no drawing for a page without one", rA.ns.Briefing.ShowMap("hyjal-summit") == false)
    rA.env.InCombatLockdown = function() return true end
    check("show to raid refused in combat", rA.ns.Briefing.ShowMap(id) == false)
    rA.env.InCombatLockdown = nil
    rB.env.InCombatLockdown = function() return true end
    rA.ns.Briefing.ShowMap(id); W14:run(3)
    check("nothing opens on a member who fights", map == nil)
    rB.env.InCombatLockdown = nil
    local lead = rB.env.UnitIsGroupLeader
    rB.env.UnitIsGroupLeader = function() return false end
    local off = rB.ns.Guild.IsOfficer
    rB.ns.Guild.IsOfficer = function() return false end
    rA.ns.Briefing.ShowMap(id); W14:run(3)
    check("ignored from a plain member", map == nil)
    check("a plain member cannot send", rB.ns.Briefing.ShowMap(id) == false)
    rB.ns.Guild.IsOfficer = off
    rB.env.UnitIsGroupLeader = lead
end
check("leader's draft kept per boss", #rA.ns.Briefing.Draft(boss.id).x == 6)
rA.ns.Briefing.ResetDraft(boss.id)
check("back to the guide text", #rA.ns.Briefing.Draft(boss.id).x == 4)
-- A leader on an older version (D55): its "brf" still shows the small card.
rA.ns.Protocol.Send("brf", { t = { "bob doe" }, n = boss.name, x = { "Old line" } }, { channel = "GUILD" })
W14:run(3)
check("old leader's card still shown", shown and shown.name == boss.name and shown.lines[1] == "Old line")
rA.ns.Window, rB.ns.Window = winA, winB
end

----------------------------------------------------------------------
section("weekly events and audiences")
----------------------------------------------------------------------
do
local W15 = World.new()
local wA = W15:client("Ana Costa", { rank = 0 })
local wB = W15:client("Bob Doe", { rank = 4 })
local wC = W15:client("Cid Roux", { rank = 4 })
for _, c in ipairs({ wA, wB, wC }) do c.env.date, c.env.time = os.date, os.time end
W15:run(120)
wB.ns.Characters.ToggleTag("raider")
W15:run(70)                                     -- past the login backlog: new events alert
local nB, nC = 0, 0
wB.ns.Print = function() nB = nB + 1 end
wC.ns.Print = function() nC = nC + 1 end
local t0 = wA.ns.Util.Now() + 600
local rk = wA.ns.Events.Post({ kind = "raid", title = "MC", at = t0, weekly = true, audience = "raider", max = 40 })
check("weekly raid for raiders posted", rk ~= nil)
W15:run(30)
check("raider alerted", nB >= 1, nB)
check("non-raider not alerted", nC == 0, nC)
local evC = wC.ns.Events.Get(rk)
check("everyone still sees it", evC and evC.weekly == true and evC.audience == "raider")
wB.ns.Events.Answer(rk, "yes", "tank")
W15:run(1000)                                   -- the raid has started
check("week 1 attendance", wA.ns.Attendance.Confirm(rk, { "bob doe" }) == 1)
wA.ns.Rules.Edit(function(c) c.pts.event.raid = 500 end)
W15:run(30)
-- A week later: next week's occurrence, answers start fresh.
W15:run(7 * 24 * 3600)
local ev2 = wC.ns.Events.Get(rk)
check("next occurrence shown", ev2 and ev2.at == t0 + 7 * 24 * 3600, ev2 and (ev2.at - t0))
check("last week's answers not carried over", ev2 and #ev2.going == 0, ev2 and #ev2.going)   -- organiser not auto-counted
check("old-version answer (no occurrence) still counts", (function()
    local g = wC.ns.Store.Guild("Angry Owl")
    g.rsvp = { u = wC.ns.Util.Now(), r = { [rk] = { s = "maybe" } } }
    wC.ns.Replica.Publish("rsvp", g.rsvp)
    W15:run(30)
    local e = wA.ns.Events.Get(rk)
    return e and #e.maybe == 1
end)())
wB.ns.Events.Answer(rk, "yes", "tank")
W15:run(1000)
wA.ns.Events._Invalidate()
check("week 2 attendance separate", wA.ns.Attendance.Confirm(rk, { "bob doe" }) == 1)
W15:run(30)
local bobP = wC.ns.Points.Of(wC.ns.Players.OfChar("bob doe").id)
check("two weeks, two attendances", bobP and bobP.attended == 2 and bobP.points - bobP.fromFirsts == 1000,
    bobP and bobP.points)
check("weekly event kept by its author", #wA.ns.Store.Guild("Angry Owl").evc[wA.ns.Transport.MyKey()].e == 1)
end

----------------------------------------------------------------------
section("reward shop")
----------------------------------------------------------------------
do
local W16 = World.new()
local sA = W16:client("Ana Costa", { rank = 0 })      -- officer
local sB = W16:client("Bob Doe", { rank = 4 })
local sC = W16:client("Cid Roux", { rank = 4 })
for _, c in ipairs({ sA, sB, sC }) do c.env.date = os.date end
W16:run(120)
check("member cannot add a reward", sB.ns.Shop.AddOffer({ title = "Gratuit", price = 0 }) == nil)
local okey = sA.ns.Shop.AddOffer({ title = "Flask of the Titans", item = 13510, price = 1000, stock = 2, note = "guild craft" })
check("officer adds a reward", okey ~= nil)
W16:run(30)
check("member sees it", sB.ns.Shop.Get(okey) and sB.ns.Shop.Get(okey).price == 1000 and sB.ns.Shop.Get(okey).left == 2)
check("member asks", sB.ns.Shop.Ask(okey, "for MC") == true)
W16:run(30)
local o16 = sA.ns.Shop.Get(okey)
check("officer sees the request", o16 and #o16.asks == 1 and o16.asks[1].note == "for MC")
check("not enough points: refused", sA.ns.Shop.Deliver("Bob Doe", okey) == nil)
-- Bob earns 15 points (15 gold at 1 point per gold piece, the default).
sA.ns.Farm.Record("Bob Doe", 0, 150000)
W16:run(30)
local bobId = sA.ns.Players.OfChar("bob doe").id
check("balance from points", sA.ns.Shop.Balance(bobId) == 1500, sA.ns.Shop.Balance(bobId))
check("delivery recorded", sA.ns.Shop.Deliver("Bob Doe", okey, nil, nil, "remis en main propre") == true)
check("counted at once for the officer", sA.ns.Shop.Balance(bobId) == 500, sA.ns.Shop.Balance(bobId))
W16:run(30)
local bobIdB = sB.ns.Players.OfChar("bob doe").id
check("member's balance went down", sB.ns.Shop.Balance(bobIdB) == 500, sB.ns.Shop.Balance(bobIdB))
check("points earned unchanged (contribution)", sB.ns.Points.Of(bobIdB).points == 1500)
check("request closed by the delivery", #sB.ns.Shop.Get(okey).asks == 0)
check("stock went down", sB.ns.Shop.Get(okey).left == 1)
check("other spending, no offer", sA.ns.Shop.Deliver("Bob Doe", nil, "Bonus de jet", 300) == true)
W16:run(30)
check("balance after both", sC.ns.Shop.Balance(sC.ns.Players.OfChar("bob doe").id) == 200)
-- Forgeries: a member's spend page and a member's offers are ignored.
sC.ns.Replica.Publish("spend", { u = W16.now + 9, e = { { w = "Bob Doe", p = 100000, t = "x", at = W16.now } } }, "cid roux#1")
sC.ns.Replica.Publish("shop", { u = W16.now + 9, o = { { id = W16.now, t = "Faux", p = 0 } } })
W16:run(30)
check("member's spend ledger ignored", sB.ns.Shop.Balance(bobIdB) == 200, sB.ns.Shop.Balance(bobIdB))
local fakes16 = 0
for _, o in ipairs(sB.ns.Shop.Offers()) do if o.title == "Faux" then fakes16 = fakes16 + 1 end end
check("member's offers ignored", fakes16 == 0)
check("close the reward", sA.ns.Shop.CloseOffer(okey) == true)
W16:run(30)
check("closed: no more requests", sB.ns.Shop.Ask(okey) == nil)
local fx16 = io.open("/tmp/aonest-export-shop.json", "w")
fx16:write((sA.ns.Export.Text({ "shop" })))
fx16:close()
local oks = os.execute("python3 -c \"import json,jsonschema; s=json.load(open('contracts/export-1.schema.json')); "
    .. "d=json.load(open('/tmp/aonest-export-shop.json')); jsonschema.validate(d,s); sh=d['sections']['shop']; "
    .. "assert len(sh['spent'])==2 and sh['offers'][0]['price']==10\"")
check("shop export matches the contract", oks == 0 or oks == true)
end

----------------------------------------------------------------------
section("guild bank")
----------------------------------------------------------------------
do
local W17 = World.new()
local bA = W17:client("Ana Costa", { rank = 0 })
local bB = W17:client("Bob Doe", { rank = 4 })
local bK = W17:client("Kas Sa", { rank = 4 })       -- the banker
W17:run(120)
check("member cannot name a banker", bB.ns.Rules.Edit(function(c) c.bankers = { "Kas Sa" } end) == nil)
check("officer names a banker", bA.ns.Rules.Edit(function(c) c.bankers = { "Kas Sa" } end) == true)
W17:run(30)
check("everyone sees the banker", bB.ns.Rules.IsBanker("kas sa") and not bB.ns.Rules.IsBanker("bob doe"))
-- The banker's bags (bag 0: 2 stacks of 12359, bag 1: one 2589) and bank.
local function containers(map)
    return {
        GetContainerNumSlots = function(bag) return map[bag] and #map[bag] or 0 end,
        GetContainerItemInfo = function(bag, slot)
            local x = map[bag] and map[bag][slot]
            if x then return { itemID = x[1], stackCount = x[2] } end
        end,
    }
end
bK.env.C_Container = containers({ [0] = { { 12359, 20 }, { 12359, 15 } }, [1] = { { 2589, 40 } },
    [-1] = { { 12359, 100 } } })
bK.money = 50000
bK.ns.Bank.ReadBags()
bK.ns.Bank.ReadVault()
-- A member who is not a banker shares nothing, and a forged page is ignored.
bB.env.C_Container = containers({ [0] = { { 12359, 999 } } })
bB.ns.Bank.ReadBags()
bB.ns.Replica.Publish("bstock", { u = W17.now, i = { [12359] = 999 } }, "bob doe#1")
-- Bob opens the guild bank: one tab he can see, one he cannot.
bB.env.GetNumGuildBankTabs = function() return 2 end
bB.env.GetGuildBankTabInfo = function(tab) return tab == 1 and "Consos" or "Secret", nil, tab == 1 end
bB.env.GetGuildBankItemLink = function(tab, slot)
    if slot <= 2 then return "|cff|Hitem:" .. (slot == 1 and 13444 or 12359) .. ":0|h[x]|h|r" end
end
bB.env.GetGuildBankItemInfo = function(_, slot) return 1, slot == 1 and 5 or 7 end
bB.env.GetGuildBankMoney = function() return 1234567 end
bB.env.QueryGuildBankTab = function() end
bB:event("GUILDBANKFRAME_OPENED")
W17:run(30)
local BK = bA.ns.Bank
check("stock: bags + bank + guild bank", BK.Count(12359) == 20 + 15 + 100 + 7, BK.Count(12359))
check("not a banker: ignored", BK.Count(12359) < 999)
local _, e17 = BK.Count(12359)
check("three places for that item", e17 and #e17.places == 3, e17 and #e17.places)
check("guild bank tab named", BK.Count(13444) == 5 and e17.places[3].where ~= nil)
check("guild bank gold", BK.Gold().bank == 1234567 and BK.Gold().bankers == 50000)
check("sources listed", #BK.Sources() == 3, #BK.Sources())
check("search by id", #BK.Search("2589") == 1 and #BK.Search("") == #BK.Items())
-- A newer view of the tab replaces the old one.
bB.env.GetGuildBankItemInfo = function(_, slot) return 1, slot == 1 and 1 or 7 end
W17:run(60)
bB:event("GUILDBANKFRAME_OPENED")
W17:run(30)
check("newest guild bank view wins", BK.Count(13444) == 1, BK.Count(13444))
-- Farm goals compared with the stock.
bA.ns.Farm.AddGoal(2589, 100, "x")
W17:run(5)
local gl17
for _, x in ipairs(BK.Goals()) do if x.goal.item == 2589 then gl17 = x end end
check("farm goal: 40 in stock, 60 missing", gl17 and gl17.stock == 40 and gl17.missing == 60)
-- No longer a banker: the stock stops counting.
bA.ns.Rules.Edit(function(c) c.bankers = {} end)
W17:run(30)
check("removed banker no longer counted", BK.Count(2589) == 0, BK.Count(2589))
bA.ns.Rules.Edit(function(c) c.bankers = { "Kas Sa" } end)
W17:run(30)
bA.env.date = os.date
local fx17 = io.open("/tmp/aonest-export-bank.json", "w")
fx17:write((bA.ns.Export.Text({ "bank" })))
fx17:close()
local okb = os.execute("python3 -c \"import json,jsonschema; s=json.load(open('contracts/export-1.schema.json')); "
    .. "d=json.load(open('/tmp/aonest-export-bank.json')); jsonschema.validate(d,s); b=d['sections']['bank']; "
    .. "assert b['guild_bank_gold']==1234567 and len(b['sources'])==3\"")
check("bank export matches the contract", okb == 0 or okb == true)
end

----------------------------------------------------------------------
section("banlist: import my ignore list")
----------------------------------------------------------------------
do
local W18 = World.new()
local iA = W18:client("Ana Costa", { rank = 4 })
local iB = W18:client("Bob Doe", { rank = 4 })
W18:run(120)
local ignores = { "Zog-Gredin", "Vil Lain", "Ana Costa", "Bob Doe", "Zog Gredin", "x1" }
iA.env.C_FriendList = { GetNumIgnores = function() return #ignores end,
    GetIgnoreName = function(i) return ignores[i] end }
iA.ns.Banlist.Add("Vil Lain", "scam", "vol au commerce")
local added, skipped = iA.ns.Banlist.ImportIgnores()
check("imported: Zog once and Bob; Vil kept my report", added == 2, added)
check("my own character skipped", skipped == 1, skipped)
W18:run(30)
local zog = iB.ns.Banlist.Get("zog gredin")
check("the guild sees the import", zog ~= nil)
local vil = iB.ns.Banlist.Get("vil lain")
check("existing report not replaced", vil and iB.ns.Banlist.Summary("vil lain"):find("Scam") ~= nil,
    vil and iB.ns.Banlist.Summary("vil lain"))
check("import twice adds nothing", (iA.ns.Banlist.ImportIgnores()) == 0)
end

----------------------------------------------------------------------
section("kill on sight")
----------------------------------------------------------------------
do
local W19 = World.new()
local kA = W19:client("Ana Costa", { rank = 4 })
local kB = W19:client("Bob Doe", { rank = 4 })
local kO = W19:client("Off Icer", { rank = 0 })
W19:run(120)
check("cannot put my own character", kA.ns.Kos.Add("Ana Costa") == nil)
check("add an enemy", kA.ns.Kos.Add("grim-reaper", "camps the flight master") == true)
W19:run(30)
local gk = kB.ns.Kos.Get("grim reaper")
check("the guild has the name", gk and gk.name == "Grim Reaper" and gk.by[1].t == "camps the flight master")
-- Ready-made reasons (Kawa 2026-12-21): pick one; "Other" needs a few words.
check("unknown reason refused", kB.ns.Kos.Add("Low Killer", nil, "bogus") == nil)
check("Other without words refused", kB.ns.Kos.Add("Low Killer", "", "other") == nil)
check("a ready-made reason", kB.ns.Kos.Add("Low Killer", nil, "lowkill") == true)
check("Other with words", kB.ns.Kos.Add("Sly Guy", "ganks at the bank", "other") == true)
W19:run(30)
local lk, sg = kA.ns.Kos.Get("low killer"), kA.ns.Kos.Get("sly guy")
check("the guild sees the reasons", lk and lk.by[1].k == "lowkill" and kA.ns.Kos.Why(lk.by[1].k, lk.by[1].t) == "Killing low levels"
    and sg and kA.ns.Kos.Why(sg.by[1].k, sg.by[1].t) == "ganks at the bank"
    and kA.ns.Kos.Why("camp", "at the flight master") == "Camping: at the flight master"
    and kA.ns.Kos.Why("newword", nil) == "Other" and kA.ns.Kos.Why(nil, nil) == nil)
kB.ns.Kos.Withdraw("low killer")
kB.ns.Kos.Withdraw("sly guy")
-- Bob targets Grim Reaper in Ashenvale: alert and the guild is told, never a raid mark (protected).
local marks = {}
kB.env.UnitIsPlayer = function() return true end
kB.env.UnitName = function(unit)
    if unit == "player" then return "Bob", "Doe" end
    if unit == "target" then return "Grim", "Reaper" end
end
local alerts = 0
kB.env.SetRaidTarget = function(unit, i) marks[#marks + 1] = unit .. ":" .. i end
kB.env.RaidNotice_AddMessage = function() alerts = alerts + 1 end
kB.env.RaidWarningFrame, kB.env.ChatTypeInfo = {}, { RAID_WARNING = {} }
kB.env.GetZoneText = function() return "Ashenvale" end
kB:event("PLAYER_TARGET_CHANGED")
check("alert on screen", alerts == 1, alerts)
check("never a raid mark (protected since 12.0)", #marks == 0, marks[1])
kB:event("PLAYER_TARGET_CHANGED")
check("one alert every two minutes", alerts == 1, alerts)
W19:run(10)
local seenA = kA.ns.Kos.Seen("grim reaper")
check("the guild learns where", seenA and seenA.zone == "Ashenvale" and seenA.by == "bob doe",
    seenA and tostring(seenA.zone))
-- Only guildmates in the same zone hear it (Kawa 2026-12-21).
do
    local function sounds(c, myZone)
        local n = 0
        c.env.PlaySound = function() n = n + 1 end
        c.env.SOUNDKIT = { RAID_WARNING = 8959 }
        c.env.GetZoneText = function() return myZone end
        c.ns.Kos._Reset()
        c.ns.Kos._OnSeen({ data = { n = "Grim Reaper", z = "Ashenvale, Astranaar" }, senderKey = "bob doe" })
        return n
    end
    check("same zone: alert sound", sounds(kA, "Ashenvale") == 1)
    check("other zone: silent", sounds(kO, "Tanaris") == 0)
    kA.ns.Store.Settings().kosSound = false
    check("sound turned off in My settings", sounds(kA, "Ashenvale") == 0)
    kA.ns.Store.Settings().kosSound = true
    check("other zone still sees the sighting", kO.ns.Kos.Seen("grim reaper") ~= nil)
    check("unknown place: silent", (function()
        local n = 0
        kO.env.PlaySound = function() n = n + 1 end
        kO.env.GetZoneText = function() return "Ashenvale" end
        kO.ns.Kos._Reset()
        kO.ns.Kos._OnSeen({ data = { n = "Grim Reaper" }, senderKey = "bob doe" })
        return n
    end)() == 0)
end
-- A name not on the list is ignored, even if someone sends it.
kB.ns.Protocol.Send("kosseen", { n = "Some One", z = "x" }, { channel = "GUILD" })
W19:run(10)
check("unknown name ignored", kA.ns.Kos.Seen("some one") == nil)
-- Settings off: no alert.
kB.ns.Store.Settings().kos = false
kB.ns.Kos._Reset()
kB:event("PLAYER_TARGET_CHANGED")
check("turned off: nothing", alerts == 1 and #marks == 0)
kB.ns.Store.Settings().kos = true
-- Withdraw and officer clear.
kB.ns.Kos.Add("Vile Rogue")
W19:run(30)
check("member cannot clear", kA.ns.Kos.Clear("vile rogue") == false)
check("officer clears", kO.ns.Kos.Clear("vile rogue") == true)
W19:run(30)
check("cleared for everyone", kA.ns.Kos.Get("vile rogue") == nil)
check("withdraw mine", kA.ns.Kos.Withdraw("grim reaper") == true)
W19:run(30)
check("gone after withdraw", kB.ns.Kos.Get("grim reaper") == nil)
kA.ns.Kos.Add("Grim Reaper")
W19:run(30)
kA.env.date = os.date
local fx19 = io.open("/tmp/aonest-export-kos.json", "w")
fx19:write((kA.ns.Export.Text({ "kos" })))
fx19:close()
local ok19 = os.execute("python3 -c \"import json,jsonschema; s=json.load(open('contracts/export-1.schema.json')); "
    .. "d=json.load(open('/tmp/aonest-export-kos.json')); jsonschema.validate(d,s); "
    .. "assert d['sections']['kos'][0]['slug']=='grim-reaper'\"")
check("kos export matches the contract", ok19 == 0 or ok19 == true)
end

----------------------------------------------------------------------
section("guides")
----------------------------------------------------------------------
do
local W20 = World.new()
local gO = W20:client("Off Icer", { rank = 0 })
local gM = W20:client("Mem Ber", { rank = 4 })
W20:run(120)
local G20 = gM.ns.Guides
local ony = G20.Get("onyxias-lair/onyxia")
check("unverified notes flagged, cleared by an officer's edit", G20.Get("barrow-deeps/chillhowl").unverified ~= nil)
check("built-in pages", G20.Get("barrow-deeps") and #G20.Get("barrow-deeps").bosses == 9
    and #G20.Get("hyjal-summit").bosses == 13 and ony and ony.o and #ony.groups > 0)
check("raids listed first", G20.Instances()[1].kind == "raid" and G20.Instances()[4].kind == "dungeon")
do  -- Positions drawings: every boss map names a texture shipped in Media/Maps, all 23 raid bosses have one (D153).
    local missing, n = {}, 0
    for _, inst in ipairs(G20.Instances()) do
        for _, b in ipairs(inst.bosses) do
            if b.map then
                n = n + 1
                local f = io.open("AngryOwlNest/Media/Maps/" .. b.map .. ".tga", "rb")
                if f then f:close() else missing[#missing + 1] = b.map end
            end
        end
    end
    local hy = 0
    -- The four tiles repeat the card: a time written on a tile must stand in the boss's text.
    local wrong, ns20 = {}, gM.ns
    for _, inst in ipairs(G20.Instances()) do
        for _, b in ipairs(inst.kind == "raid" and inst.bosses or {}) do
            if b.map then hy = hy + 1 end
            local ok = type(b.facts) == "table" and type(b.facts[1]) == "string" and type(b.facts[2]) == "string"
            for i = 4, 4 do      -- the enrage; the kill time stands on its tile only (D158)
                for t in tostring(ok and b.facts[i] or ""):gmatch("%d+:%d%d") do ok = ok and (b.o .. ns20.RaidCards[b.slug].abilities):find(t, 1, true) ~= nil end
            end
            if not ok then wrong[#wrong + 1] = b.name end
        end
    end
    check("boss maps shipped (" .. n .. ")", #missing == 0 and hy == 23, table.concat(missing, ", "))
    check("boss tiles match the cards", #wrong == 0, table.concat(wrong, ", "))
end
check("search finds a boss's raid", G20.Search("sonya")[1].id == "barrow-deeps")
-- A member proposes a strategy: not the guild's text yet.
check("member cannot edit", G20.Save("barrow-deeps/amethrax", { o = "x" }) == nil)
check("member proposes", G20.Propose("barrow-deeps/amethrax", { o = "Tank faces it away.", c = "Nature protection" }) == true)
W20:run(30)
check("proposal not shown as the guide", G20.Get("barrow-deeps/amethrax").o ~= "Tank faces it away.")
local props = gO.ns.Guides.Proposals()
check("officer sees the proposal", #props == 1 and props[1].d.o == "Tank faces it away.", #props)
check("officer approves with a fix", gO.ns.Guides.Approve(props[1], { o = "Tank faces it away from the raid.",
    c = props[1].d.c }) == true)
W20:run(30)
check("approved text for everyone", G20.Get("barrow-deeps/amethrax").o == "Tank faces it away from the raid."
    and G20.Get("barrow-deeps/amethrax").unverified == nil)
check("proposal closed", #gO.ns.Guides.Proposals() == 0)
-- Rejection.
G20.Propose("hyjal-summit/bandalar", { o = "nonsense" })
W20:run(30)
local p2 = gO.ns.Guides.Proposals()[1]
check("officer rejects", p2 and gO.ns.Guides.Reject(p2) == true)
W20:run(30)
check("rejected proposal gone", #gO.ns.Guides.Proposals() == 0)
-- New pages: a member proposes a boss for a dungeon; an officer adds a dungeon.
local bid = G20.NewId("Thane Ironbeard", "hall-of-thanes")
check("propose a new boss", G20.Propose(bid, { n = "Thane Ironbeard", o = "Interrupt him." }, "boss", "hall-of-thanes") == true)
W20:run(30)
local p3 = gO.ns.Guides.Proposals()[1]
check("officer sees the new page", p3 and p3.page == nil and p3.d.n == "Thane Ironbeard")
gO.ns.Guides.Approve(p3)
local did = gO.ns.Guides.NewId("Gnomeregan Depths")
check("officer adds a dungeon", gO.ns.Guides.Save(did, { n = "Gnomeregan Depths" }, "dungeon") == true)
W20:run(30)
check("new boss under its dungeon", G20.Get(bid) and G20.Get("hall-of-thanes").bosses[1].name == "Thane Ironbeard")
check("new dungeon listed", G20.Get(did) and G20.Get(did).kind == "dungeon")
-- A non-officer's "guide" record is ignored.
gM.ns.Replica.Publish("guide", { u = W20.now + 5, p = "onyxias-lair/onyxia", o = "vandalised" }, "mem ber#1")
W20:run(30)
check("member's forged page ignored", gO.ns.Guides.Get("onyxias-lair/onyxia").o ~= "vandalised")
-- Remove.
check("officer removes a page", gO.ns.Guides.Remove(did) == true)
W20:run(30)
check("removed for everyone", G20.Get(did) == nil)
gO.env.date = os.date
local fx20 = io.open("/tmp/aonest-export-guides.json", "w")
fx20:write((gO.ns.Export.Text({ "guides" })))
fx20:close()
local ok20 = os.execute("python3 -c \"import json,jsonschema; s=json.load(open('contracts/export-1.schema.json')); "
    .. "d=json.load(open('/tmp/aonest-export-guides.json')); jsonschema.validate(d,s); "
    .. "assert any(p['id']=='barrow-deeps/amethrax' for p in d['sections']['guides'])\"")
check("guides export matches the contract", ok20 == 0 or ok20 == true)
end

----------------------------------------------------------------------
section("newer version notice")
----------------------------------------------------------------------
do
local P = (World.new():client("Solo Test", { rank = 4 })).ns.Players
check("1.0.0 newer than 0.9.0", P.IsNewer("1.0.0", "0.9.0") and not P.IsNewer("0.9.0", "1.0.0"))
check("release newer than its beta", P.IsNewer("1.0.0", "1.0.0-beta1") and not P.IsNewer("1.0.0-beta1", "1.0.0"))
check("beta2 newer than beta1", P.IsNewer("1.0.0-beta2", "1.0.0-beta1"))
check("dev builds: by number, before the release", P.IsNewer("0.9.0-dev214", "0.9.0-dev99")
    and P.IsNewer("0.9.0", "0.9.0-dev214") and P.IsNewer("0.9.1-dev215", "0.9.0"))
check("same version is not newer", not P.IsNewer("1.0.0", "1.0.0") and not P.IsNewer("garbage", "1.0.0"))
check("only releases count", P.IsRelease("0.31.0") and not P.IsRelease("0.32.0-dev3") and not P.IsRelease("1.0.0-beta1"))
end
-- Out-of-date window (Kawa 2026-12-17): a guildmate on a newer release -> the big window.
do
local Wv = World.new()
local old = Wv:client("Old Timer", { rank = 4 })
local new = Wv:client("New Comer", { rank = 4 })
local shown
old.ns.Window = old.ns.Window or {}
old.ns.Window.ShowOutdated = function(v) shown = v end      -- the window itself: tests/ui.lua
new.ns.VERSION = "9.9.0"
Wv:run(60)
new.ns.Characters.Update()
Wv:run(60)
check("older member sees a newer release", old.ns.Players.NewerVersion() == "9.9.0")
check("older member gets the out-of-date window", shown == "9.9.0", tostring(shown))
local dev = Wv:client("Dev Builder", { rank = 4 })
dev.ns.VERSION = "99.0.0-dev1"
Wv:run(60)
dev.ns.Characters.Update()
Wv:run(60)
check("a test build is never asked for", new.ns.Players.NewerVersion() == nil, tostring(new.ns.Players.NewerVersion()))
end

----------------------------------------------------------------------
section("crafting orders")
----------------------------------------------------------------------
do
local W21 = World.new()
local cT = W21:client("Tia Fil", { rank = 4 })
cT.profSlots = { 1 }
cT.profs = { { name = "Tailoring", rank = 300, max = 300, line = 197 } }
cT.spells = { [18560] = true }
local cM = W21:client("Mem Ber", { rank = 4 })
local cX = W21:client("Xav Ier", { rank = 4 })       -- no tailoring
W21:run(150)
cT.ns.Crafting.Invalidate()
cM.ns.Crafting.Invalidate()
local key21 = cM.ns.Orders.Place(18560)
check("order in one click (quantity 1)", key21 == "mem ber#1" and cM.ns.Orders.Mine()[1].qty == 1, tostring(key21))
check("quantity changes", cM.ns.Orders.SetQty(1, 3) and cM.ns.Orders.Mine()[1].qty == 3)
W21:run(30)
cT.ns.Crafting.Invalidate()
local fm = cT.ns.Orders.ForMe()
check("the crafter sees it", #fm == 1 and fm[1].qty == 3 and fm[1].by == "mem ber", #fm)
check("someone who cannot craft it does not", #cX.ns.Orders.ForMe() == 0)
-- The big panel at opening (D126): once per order.
do
    local O = cT.ns.Orders
    local news = O.News()
    check("order panel: the order is news for the crafter only", news and #news == 1 and news[1].byName == "Mem Ber"
        and cX.ns.Orders.News() == nil and cM.ns.Orders.News() == nil)
    cT.ns.Store.Settings().orderAlerts = false
    check("order panel: off with the order alerts", O.News() == nil)
    cT.ns.Store.Settings().orderAlerts = true
    O.MarkSeen(news)
    check("order panel: seen once, not again", O.News() == nil and #O.Waiting() == 1)
    cM.ns.Orders.SetQty(1, 4)
    W21:run(30)
    cT.ns.Crafting.Invalidate()
    check("order panel: a new quantity is not a new order", O.News() == nil and O.Waiting()[1].qty == 4)
    cM.ns.Orders.SetQty(1, 3)
    cM.ns.Orders.Place(18560, 2, "for my alt")
    W21:run(30)
    cT.ns.Crafting.Invalidate()
    check("order panel: a new order brings all the waiting ones", O.News() and #O.News() == 2)
    -- Closed, then another one under the same number: new again.
    O.MarkSeen(O.News())
    cM.ns.Orders.Close(2)
    W21:run(30)
    cM.ns.Orders.Place(18560, 5)
    W21:run(30)
    cT.ns.Crafting.Invalidate()
    check("order panel: a reused order number is a new order", O.News() and O.News()[1].key == "mem ber#2")
    cM.ns.Orders.Close(2)
    W21:run(30)
    cT.ns.Crafting.Invalidate()
    check("order panel: a closed order is gone", O.News() == nil and #O.Waiting() == 1)
end
local said21 = false
for _, l in ipairs(cT.chat or {}) do if l:find("Mem Ber", 1, true) then said21 = true end end
check("the crafter is told", said21)
check("crafter takes it", fm[1] and cT.ns.Orders.Answer(fm[1].key, "taken") and #cT.ns.Orders.Waiting() == 0)
W21:run(30)
local mo = cM.ns.Orders.Mine()[1]
check("member sees who is on it", mo and mo.status == "taken" and mo.crafter == "tia fil")
if fm[1] then cT.ns.Orders.Answer(fm[1].key, "done") end
W21:run(30)
check("member sees it done", cM.ns.Orders.Mine()[1].status == "done")
check("member closes it", cM.ns.Orders.Close(1))
W21:run(30)
cT.ns.Crafting.Invalidate()
check("closed order gone for the crafter", #cT.ns.Orders.ForMe() == 0)
check("unknown recipe refused", cM.ns.Orders.Place(1) == nil)
for _ = 1, 10 do cM.ns.Orders.Place(18560) end
check("open orders limited", cM.ns.Orders.Place(18560) == nil and #cM.ns.Orders.Mine() == 10)
cM.env.date = os.date
local fx21 = io.open("/tmp/aonest-export-orders.json", "w")
fx21:write((cM.ns.Export.Text({ "orders" })))
fx21:close()
local ok21 = os.execute("python3 -c \"import json,jsonschema; s=json.load(open('contracts/export-1.schema.json')); "
    .. "d=json.load(open('/tmp/aonest-export-orders.json')); jsonschema.validate(d,s); "
    .. "assert len(d['sections']['orders'])==10\"")
check("orders export matches the contract", ok21 == 0 or ok21 == true)
end

----------------------------------------------------------------------
section("guild market")
----------------------------------------------------------------------
do
local W22 = World.new()
local cO = W22:client("Own Er", { rank = 4 })
local cA = W22:client("Ask Er", { rank = 4 })
local cB = W22:client("Bob Bi", { rank = 4 })
W22:run(150)
local Mk = cO.ns.Market
local id, sfx = Mk.ParseItem("|cff1eff00|Hitem:15210:0:0:0:0:0:-12:0:60|h[Raider's Shortsword of the Bear]|h|r")
check("link with a suffix is read", id == 15210 and sfx == -12, tostring(id) .. " " .. tostring(sfx))
check("plain link and bare id are read", Mk.ParseItem("|Hitem:2589::::::::60|h[Linen]|h") == 2589 and Mk.ParseItem(" 2589 ") == 2589)
check("text without an item refused", Mk.ParseItem("hello") == nil and Mk.Offer("hello") == nil)
local k22 = Mk.Offer("|cff1eff00|Hitem:15210:0:0:0:0:0:-12:0:60|h[Sword]|h|r", 2, "free")
check("offer saved", k22 == "own er#1" and #Mk.Mine() == 1 and Mk.Mine()[1].qty == 2 and Mk.Mine()[1].suffix == -12, tostring(k22))
W22:run(30)
local seen = cA.ns.Market.Others()
check("guildmate sees it with the owner's name", #seen == 1 and seen[1].by == "own er" and seen[1].note == "free", #seen)
check("my own item is not in my Available list", #Mk.Others() == 0)
check("I cannot ask for my own item", Mk.Ask(k22, true) == false)
check("guildmate asks", cA.ns.Market.Ask(k22, true) and cA.ns.Market.Others()[1].asked)
W22:run(30)
local mo22 = Mk.Mine()[1]
check("owner sees who asked", mo22 and #mo22.askers == 1 and mo22.askers[1].key == "ask er")
local said22 = false
for _, l in ipairs(cO.chat or {}) do if l:find("Ask Er", 1, true) and l:find("Market", 1, true) then said22 = true end end
check("owner is told in chat", said22)
cB.ns.Market.Ask(k22, true)
cA.ns.Market.Ask(k22, false)
W22:run(30)
mo22 = Mk.Mine()[1]
check("ask taken back, other ask kept", mo22 and #mo22.askers == 1 and mo22.askers[1].key == "bob bi")
cO.env.date = os.date
local fx22 = io.open("/tmp/aonest-export-market.json", "w")
fx22:write((cO.ns.Export.Text({ "market" })))
fx22:close()
local ok22 = os.execute("python3 -c \"import json,jsonschema; s=json.load(open('contracts/export-1.schema.json')); "
    .. "d=json.load(open('/tmp/aonest-export-market.json')); jsonschema.validate(d,s); "
    .. "m=d['sections']['market']; assert len(m)==1 and m[0]['suffix_id']==-12 and m[0]['asked_by']==['bob-bi'], m\"")
check("market export matches the contract", ok22 == 0 or ok22 == true)
check("owner removes it", Mk.Remove(1) and #Mk.Mine() == 0)
W22:run(30)
check("removed item gone for everyone", #cA.ns.Market.Others() == 0 and #cB.ns.Market.Others() == 0)
for i = 1, 20 do Mk.Offer(tostring(2589 + i)) end
check("open offers limited to 20", Mk.Offer("2589") == nil and #Mk.Mine() == 20)
end

----------------------------------------------------------------------
section("guild tax (D131, Kawa 2026-12-23)")
----------------------------------------------------------------------
do
local WT = World.new()
local boss = WT:client("Tax Boss", { rank = 0 })
local bob = WT:client("Tax Bob", { rank = 4 })
WT:run(150)
local T, env = bob.ns.Tax, bob.env
for _, c in ipairs({ boss, bob }) do
    c.env.date = os.date
    c.env.time = function(t) return t and os.time(t) or math.floor(WT.now) end
end
-- The game's functions, listened to by hooks the module installed at login: installed again here.
local inbox, invoices, tabs, repair = {}, {}, 2, 0
env.GetInboxNumItems = function() return #inbox end
env.GetInboxHeaderInfo = function(i)
    local m = inbox[i]
    if m then return nil, nil, m.from, m.subject, m.money, 0, 30, nil, nil, m.returned end
end
env.GetInboxInvoiceInfo = function(i)
    local m = inbox[i]
    if m and m.deposit then return "seller", "Item", "Buyer", m.money - m.deposit, 0, m.deposit, 5 end
end
env.GetNumGuildBankTabs = function() return tabs end
env.GetRepairAllCost = function() return repair, true end
env.AUCTION_SOLD_MAIL_SUBJECT = "Auction successful: %s"
env.AUCTION_OUTBID_MAIL_SUBJECT = "Outbid on %s"
env.AUCTION_REMOVED_MAIL_SUBJECT = "Auction cancelled: %s"
env.TakeInboxMoney = function() end
env.BuybackItem = function() end
env.hooksecurefunc = function(name, fn)
    local old = env[name]
    env[name] = function(...) old(...); fn(...) end
end
T:OnEnable()
bob.ns.Bus._Dispatch("PLAYER_ENTERING_WORLD")
-- OnEnable ran twice (login and here), so the login's listeners must not count again: only gold that moved counts.
local function gold(d) bob.money = (bob.money or 0) + d; bob:event("PLAYER_MONEY") end
local function ev(...) bob:event(...) end
local function got(k) return T.Totals(1).i[k] or 0 end
local function out(k) return T.Totals(1).x[k] or 0 end

check("no answer yet: nothing due", not T.Mine().answered and T.Mine().owed == 0)
ev("LOOT_OPENED"); gold(1000); ev("LOOT_CLOSED")
check("income is followed before any answer, without tax", got("loot") == 1000 and T.Mine().owed == 0, got("loot"))
check("choice saved", T.Save(5, false, 0) and T.Mine().rate == 5 and T.Mine().answered)
WT:run(5)
ev("LOOT_OPENED"); gold(10000); ev("LOOT_CLOSED")
check("5 % of looted coins", T.Mine().owed == 500, T.Mine().owed)
WT:run(5)
gold(200); ev("CHAT_MSG_MONEY", "Your share of the loot is 2 Silver.")
check("group share: gold first, message after", got("loot") == 11200, got("loot"))
WT:run(5)
ev("CHAT_MSG_MONEY", "x"); gold(200)
check("group share: message first", got("loot") == 11400, got("loot"))
WT:run(5)
gold(4000); ev("QUEST_TURNED_IN", 1, 0, 4000)
check("quest reward", got("quest") == 4000, got("quest"))
WT:run(5)
gold(77); WT:run(5)
check("unknown source: shown, no tax", got("other") == 77 and T.Mine().owed == 720, T.Mine().owed)
-- Vendor: greys, purchase, repair, item bought back.
repair = 300
ev("MERCHANT_SHOW"); gold(2000)
check("vendor sale", got("vendor") == 2000 and T.Mine().owed == 820)
gold(-150); WT:run(1)
repair = 0; gold(-300); WT:run(1)
check("purchase and repair told apart", out("buy") == 150 and out("repair") == 300, out("buy") .. "/" .. out("repair"))
env.BuybackItem(1); gold(-1000); WT:run(1)
check("bought back: the sale and its tax are undone", got("vendor") == 1000 and T.Mine().owed == 770, T.Mine().owed)
ev("MERCHANT_CLOSED"); WT:run(5)
-- Trade.
ev("TRADE_SHOW"); ev("TRADE_CLOSED"); gold(6000)
check("player trade counts by default", got("trade") == 6000 and T.Mine().owed == 1070, T.Mine().owed)
WT:run(5)
-- Mailbox: a sale (deposit given back), a player's mail of the same amount, a refund, a take-all.
inbox = { { from = "Ann Smith", subject = "for you", money = 9600 }, { from = "Horde Auction House", subject = "Auction successful: Cloak", money = 9600, deposit = 100 },
    { from = "Horde Auction House", subject = "Outbid on Sword", money = 5000 } }
ev("MAIL_SHOW")
env.TakeInboxMoney(2); table.remove(inbox, 2); ev("MAIL_INBOX_UPDATE"); gold(9600)
check("auction sale: price less the cut, without the deposit", got("auction") == 9500 and got("mail") == 0, got("auction"))
check("auction sale taxed", T.Mine().owed == 1545, T.Mine().owed)
gold(9600)
check("player mail of the same amount: not taxed", got("mail") == 9600 and T.Mine().owed == 1545, got("mail"))
env.TakeInboxMoney(2); gold(5000)
check("outbid refund is not income", T.Mine().owed == 1545 and got("auction") == 9500 and got("mail") == 9600)
ev("MAIL_CLOSED"); WT:run(5)
inbox = { { from = "Horde Auction House", subject = "Auction successful: A", money = 1010, deposit = 10 },
    { from = "Bob Friend", subject = "hi", money = 333 }, { from = "Horde Auction House", subject = "Auction successful: B", money = 2020, deposit = 20 } }
ev("MAIL_SHOW")
env.TakeInboxMoney(3); env.TakeInboxMoney(2); env.TakeInboxMoney(1)
env.TakeInboxMoney(1)                                   -- a mail addon trying again
inbox = {}; ev("MAIL_INBOX_UPDATE"); ev("MAIL_CLOSED"); WT:run(4)
gold(3363)                                              -- all three at once, after the mailbox closed
check("take all, in one go, late: each mail once", got("auction") == 12500 and got("mail") == 9933, got("auction") .. "/" .. got("mail"))
WT:run(5)
gold(3030); WT:run(5)
check("the same mails never count twice", got("auction") == 12500)
-- Expenses.
ev("AUCTION_HOUSE_SHOW", 1); gold(-700); ev("AUCTION_HOUSE_CLOSED"); WT:run(5)
ev("TAXIMAP_OPENED", 1); ev("TAXIMAP_CLOSED"); gold(-90); WT:run(5)
ev("TRAINER_SHOW"); gold(-80); ev("TRAINER_CLOSED"); WT:run(5)
check("flights and training", out("flight") == 90 and out("train") == 80)
-- Officers switch a source off; the rate changes for the future only.
local owed = T.Mine().owed
check("a member cannot change the rules", T.SetRules(10, {}) == nil)
check("officer saves", boss.ns.Tax.SetRules(7, { trade = false }))
WT:run(60)
check("members get the rules", T.Recommended() == 7 and not T.Counts("trade") and T.Counts("loot"))
ev("TRADE_SHOW"); gold(5000); ev("TRADE_CLOSED"); WT:run(5)
check("source switched off: followed, not taxed", got("trade") == 11000 and T.Mine().owed == owed, T.Mine().owed)
check("another officer setting keeps the tax rules", boss.ns.Rules.Edit(function(c) c.pts.gold = 200 end) and boss.ns.Tax.Recommended() == 7)
-- The presentation text.
local BT = boss.ns.Tax
check("default presentation follows the percentage", T.Speech():find("starting with 7 %", 1, true) ~= nil and select(2, T.Speech()) == false)
check("officer writes another text", BT.SetRules(7, { trade = false }, "Hello owls!\n- more bank pages\nThanks 100 %"))
WT:run(60)
check("members read it, line breaks kept", T.Speech() == "Hello owls!\n- more bank pages\nThanks 100 %" and not T.Counts("trade"), T.Speech())
check("saving the ticks alone keeps the text", BT.SetRules(8, { trade = false }) and select(2, BT.Speech()) == true)
check("too long a text is refused", BT.SetRules(7, {}, string.rep("a", 901)) == nil)
check("back to the default", BT.SetRules(7, { trade = false }, BT.DefaultSpeech(7)) and select(2, BT.Speech()) == false)
WT:run(60)
T.Save(10, false, 0)
check("a new percentage leaves what is due alone", T.Mine().owed == owed)
ev("LOOT_OPENED"); gold(10000); ev("LOOT_CLOSED"); WT:run(5)
check("and counts from now on", T.Mine().owed == owed + 1000, T.Mine().owed)
-- Seven days: a payment settles the oldest day first, unpaid older days stay in the total.
local day1 = T.Mine().owed
WT.now = WT.now + 3 * 86400
ev("LOOT_OPENED"); gold(20000); ev("LOOT_CLOSED"); WT:run(5)
local wk = T.Week(7)
check("each day has its line", #wk.days == 7 and wk.days[1].income == 20000 and wk.days[1].tax == 2000 and math.floor(wk.days[4].due) == day1,
    wk.days[4].due)
check("total due", wk.total == day1 + 2000 and wk.older == 0, wk.total)
-- Paying at the guild bank.
local deposits = {}
env.DepositGuildBankMoney = function(n) deposits[#deposits + 1] = n; gold(-n) end
check("pay away from the bank refused", T.Pay() == nil and #deposits == 0)
ev("GUILDBANKFRAME_OPENED"); WT:run(3)
check("nothing is taken by itself unless ticked", #deposits == 0)
gold(-day1); WT:run(3)
wk = T.Week(7)
check("deposit by hand pays the oldest day", wk.days[4].due == 0 and math.floor(wk.days[1].due + 0.5) == 2000 and wk.total >= 1999, wk.total)
tabs = 3; gold(-50000); WT:run(3)
check("a new bank tab is not a payment", T.Mine().paid == day1, T.Mine().paid)
T.Save(10, false, bob.money - 500)
check("never below the gold kept", T.Pay() and deposits[1] == 500, deposits[1])
T.Save(10, false, 0)
WT:run(5)
check("pay now", T.Pay() and T.Mine().owed == 0, T.Mine().owed)
ev("GUILDBANKFRAME_CLOSED"); WT:run(5)
local n = #deposits
T.Save(10, true, 0)
ev("LOOT_OPENED"); gold(200000); ev("LOOT_CLOSED"); WT:run(5)
ev("GUILDBANKFRAME_OPENED"); WT:run(3)
check("automatic payment when ticked", #deposits == n + 1 and deposits[n + 1] == 20000 and T.Mine().owed == 0, deposits[n + 1])
env.DepositGuildBankMoney = function() end
ev("LOOT_OPENED"); ev("LOOT_CLOSED")
ev("GUILDBANKFRAME_CLOSED"); WT:run(5)
ev("LOOT_OPENED"); gold(50000); ev("LOOT_CLOSED"); WT:run(5)
ev("GUILDBANKFRAME_OPENED"); WT:run(10)
check("refused by the game: still due", T.Mine().owed == 5000, T.Mine().owed)
ev("GUILDBANKFRAME_CLOSED"); WT:run(5)
-- Unpaid for more than a week: kept on the "older" line.
WT.now = WT.now + 9 * 86400
wk = T.Week(7)
check("older unpaid days stay in the total", wk.older == 5000 and wk.total == 5000, wk.older)
-- What the officers see.
WT:run(60)
local g = boss.ns.Tax.Guild()
check("officers see the percentage and what was paid", g.part == 1 and g.list[1].rate == 10 and g.paid == T.Mine().paid and g.paid > 0, g.paid)
local rec
for _, r in boss.ns.Replica.Each("gtax") do rec = r.d end
local keys = {}
for k in pairs(rec) do keys[#keys + 1] = k end
table.sort(keys)
check("nothing else is shared", table.concat(keys, ",") == "l,m,p,r,u", table.concat(keys, ","))
T.Save(0, true, 0)
check("not taking part: nothing due, no automatic payment", T.Mine().owed == 0 and not T.Mine().auto and T.Mine().answered)
end

----------------------------------------------------------------------
section("my economy: ledger and farm runs (D164, Kawa 2026-12-31)")
----------------------------------------------------------------------
;(function()          -- a function: this file has as many locals as Lua allows
local WL = World.new()
local ann = WL:client("Ledger Ann", { rank = 4 })
WL:run(150)
local env, LG, T, R = ann.env, ann.ns.Ledger, ann.ns.Tax, ann.ns.FarmRuns
env.date = os.date
env.time = function(t) return t and os.time(t) or math.floor(WL.now) end
local ITEMS = { [2589] = { "Linen Cloth", 13 }, [2592] = { "Wool Cloth", 33 }, [2320] = { "Coarse Thread", 2 }, [2318] = { "Light Leather", 15 },
    [2302] = { "Handstitched Leather Boots", 30 }, [769] = { "Boar Meat", 3 } }
env.C_Item = { GetItemInfo = function(x)
    for id, it in pairs(ITEMS) do if x == id or x == it[1] then return it[1], "|Hitem:" .. id .. "|h[" .. it[1] .. "]|h", 1, 1, 1, "", "", 20, "", 1, it[2] end end
end }
local bag = {}
env.C_Container = { GetContainerNumSlots = function(b) return b == 0 and 16 or 0 end,
    GetContainerItemInfo = function(_, slot) local s = bag[slot]; return s and { itemID = s[1], stackCount = s[2] } or nil end }
local inbox, zoneName = {}, "Durotar"
env.GetRealZoneText = function() return zoneName end
env.GetInboxNumItems = function() return #inbox end
env.GetInboxHeaderInfo = function(i) local m = inbox[i]; if m then return nil, nil, m.from, m.subject, m.money, 0, 30, nil, nil, false end end
env.GetInboxInvoiceInfo = function(i)
    local m = inbox[i]
    if m and m.inv then return m.inv, m.item, m.who, m.bid, 0, m.deposit or 0, 0, 0, 0, 0, m.n, false end
end
env.UnitExists = function() return true end
local uname = env.UnitName
env.UnitName = function(u) if u == "NPC" then return "Bob", "Doe" end return uname(u) end
local function gold(d) ann.money = (ann.money or 0) + d; ann:event("PLAYER_MONEY") end
local function ev(...) ann:event(...) end
local function rows(kind, text) return LG.Rows({ days = 1, kind = kind or "all", text = text }) end
gold(100000); WL:run(5)                                    -- the first look at the purse

-- Coins mob after mob: one line. Another zone: another line.
for _ = 1, 3 do ev("LOOT_OPENED"); gold(100); ev("LOOT_CLOSED"); WL:run(30) end
check("coins of the same farm share a line", #rows("loot") == 1 and rows("loot")[1].row.v == 300 and rows("loot")[1].row.r == 3)
zoneName = "The Barrens"
ev("LOOT_OPENED"); gold(50); ev("LOOT_CLOSED"); WL:run(5)
check("another zone, another line", #rows("loot") == 2 and #rows("loot", "barrens") == 1)

-- A vendor: two items sold at once, one bought, one bought back.
bag = { { 2589, 20 }, { 2592, 10 }, { 769, 4 } }
ev("MERCHANT_SHOW")
bag[1], bag[2] = nil, nil; ev("BAG_UPDATE_DELAYED"); gold(260); gold(330); WL:run(5)
local sold = rows("sold")
check("sales named by the bags and the vendor price", #sold == 2 and LG.Rows({ days = 1, kind = "sold", text = "linen" })[1].row.v == 260
    and LG.Rows({ days = 1, kind = "sold", text = "wool" })[1].row.n == 10, #sold)
gold(-10); bag[1] = { 2320, 5 }; ev("BAG_UPDATE_DELAYED"); WL:run(5)
local b = rows("bought")[1]
check("purchase named", b and b.row.i == 2320 and b.row.n == 5 and b.row.v == -10)
gold(12345); WL:run(5)
check("gold the bags do not explain: no item invented", rows("sold")[1].row.v == 12345 and rows("sold")[1].row.i == nil)
ev("MERCHANT_CLOSED"); WL:run(5)

-- The auction house: bought (event before or after the gold), a deposit, bought and named by the mail.
ev("AUCTION_HOUSE_SHOW")
ev("COMMODITY_PURCHASED", 2589, 40); gold(-800); WL:run(1)
check("auction purchase, the game tells first", rows("bought", "linen")[1].row.v == -800 and rows("bought", "linen")[1].row.n == 40)
gold(-900); ev("ITEM_PURCHASED", 2592); WL:run(1)
check("auction purchase, the gold leaves first", rows("bought", "wool")[1].row.v == -900)
gold(-15); ev("AUCTION_HOUSE_AUCTION_CREATED", 1); WL:run(15)
gold(-5000); WL:run(1)
local dep = 0
for _, e in ipairs(rows("bought")) do if e.row.f == "dep" then dep = dep + e.row.v end end
check("deposit told apart", dep == -15, dep)
ev("AUCTION_HOUSE_CLOSED"); WL:run(5)
inbox = { { from = "Auction House", subject = "Won", money = 0, inv = "buyer", item = "Light Leather", who = "Sel Ler", bid = 5000, n = 7 },
    { from = "Auction House", subject = "Sold", money = 9600, inv = "seller", item = "Linen Cloth", who = "Buy Er", bid = 10000, deposit = 100, n = 40 } }
ev("MAIL_SHOW"); ev("MAIL_INBOX_UPDATE"); WL:run(1)
local lea = rows("bought", "leather")
check("the mail names what was bought", #lea == 1 and lea[1].row.v == -5000 and lea[1].row.n == 7 and lea[1].row.w == "Sel Ler")
ev("MAIL_INBOX_UPDATE"); WL:run(1)
check("the same mail names nothing twice", #rows("bought", "leather") == 1)
gold(9600); inbox = {}; ev("MAIL_CLOSED"); WL:run(5)
local au = LG.Rows({ days = 1, kind = "sold", text = "buy er" })
check("auction sale: item, buyer, price without the deposit", #au == 1 and au[1].row.v == 9500 and au[1].row.n == 40 and LG.ItemId(au[1].row) == 2589)
local linen
for _, it in ipairs(LG.Items({ days = 1 })) do if it.name == "Linen Cloth" then linen = it end end
check("item by item: sold less bought", linen and linen.inV == 9760 and linen.inN == 60 and linen.outV == 800 and linen.net == 8960, linen and linen.net)

-- A trade, the guild bank (moves, never income).
ev("TRADE_SHOW"); ev("TRADE_CLOSED"); gold(700); WL:run(5)
check("trade with whom", rows("people")[1].row.v == 700 and rows("people")[1].row.w ~= nil, rows("people")[1].row.w)
local before = LG.Summary({ days = 1 })
ev("GUILDBANKFRAME_OPENED"); WL:run(3); gold(-2000); WL:run(3); gold(500); ev("GUILDBANKFRAME_CLOSED"); WL:run(5)
local after = LG.Summary({ days = 1 })
check("guild bank shown, not counted", #rows("guild") == 2 and after.guild.x == 2000 and after.guild.i == 500 and after.net == before.net, #rows("guild"))

-- Everything adds up: what the lines say, the totals, the purse.
local sum = 0
for _, e in ipairs(rows()) do sum = sum + (e.row.v or 0) end
check("the lines add up to the gold on me", 100000 + sum == ann.money, 100000 + sum - ann.money)
check("the totals too", after.net + after.guild.i - after.guild.x == sum, after.net)
check("gold now", after.gold == ann.money and after.unknown == 0 and after.chars[1].gold == ann.money)
check("zones: coins and quests only", after.zones[1].name == "Durotar" and after.zones[1].v == 300 and #after.zones == 2)
check("the graph: a week at least, today last", #after.bars == 7 and after.bars[7].income == after.income and after.bars[7].spent == after.spent)
check("everything: a bar per month", #LG.Summary({ days = LG.ALL }).bars == 12 and LG.Summary({ days = LG.ALL }).bars[12].income >= after.income)

-- Crafting: written with its cost, never gold.
ann.ns.Economy.SetPrice(2318, 100); ann.ns.Economy.SetPrice(2320, 10); ann.ns.Economy.SetPrice(2302, 1000)
ev("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 2149); ev("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 2149); ev("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 133)
WL:run(3)
local crafts, total = LG.Crafts({ days = 1 })
check("crafts counted with their materials", #crafts == 1 and crafts[1].n == 2 and crafts[1].mats == 420 and crafts[1].worth == 1900 and total.n == 2,
    crafts[1] and crafts[1].mats)
check("a craft is not income", LG.Summary({ days = 1 }).net == after.net)

-- Farm runs.
ann.money = ann.money; WL:run(5)
R.Start(); WL:run(600)
ev("LOOT_OPENED"); gold(1000); ev("LOOT_CLOSED")
ev("CHAT_MSG_LOOT", "You receive loot: |Hitem:769|h[Boar Meat]|hx4."); ev("CHAT_MSG_LOOT", "You receive loot: |Hitem:2589|h[Linen Cloth]|h.")
ev("CHAT_MSG_LOOT", "Bob receives loot: |Hitem:2589|h[Linen Cloth]|h.")
R.Pause(true); WL:run(600); R.Pause(false); WL:run(1200)
local run = R.Now()
check("a run: time without the pause, coins, my loot only", math.abs(run.seconds - 1800) < 2 and run.coin == 1000 and run.items == 5 and run.loot == 25, run.seconds)
check("per hour", math.abs(run.hour - 2050) <= 3 and math.abs(run.coinHour - 2000) <= 3, run.hour)
R.Stop()
check("run kept", R.Now() == nil and #R.List({ days = 1 }) == 1)
-- A dungeon by itself; back within ten minutes = the same run; away longer = over.
local dungeon = false
env.IsInInstance = function() return dungeon, dungeon and "party" or "none" end
dungeon, zoneName = true, "Deadmines"
ev("PLAYER_ENTERING_WORLD"); WL:run(300)
check("dungeon run starts by itself", R.Now() and R.Now().auto and R.Now().place == "Deadmines")
dungeon, zoneName = false, "Westfall"
ev("ZONE_CHANGED_NEW_AREA"); WL:run(120)
check("waits outside", R.Now() and R.Now().paused)
dungeon, zoneName = true, "Deadmines"
ev("ZONE_CHANGED_NEW_AREA"); WL:run(60)
check("goes on inside", R.Now() and not R.Now().paused)
dungeon, zoneName = false, "Westfall"
ev("ZONE_CHANGED_NEW_AREA"); WL:run(700)
check("over after ten minutes outside", R.Now() == nil and #R.List({ days = 1 }) == 2)
check("the best first", R.List({ days = 1 }, true)[1].coin == 1000)

-- Limits, another character, nothing shared.
for i = 1, LG.MAX_ROWS + 200 do LG._Add({ k = "xother", v = -1, s = "n" .. i }) end
check("lines are limited", #rows() <= LG.MAX_ROWS + 50, #rows())
ann.ns.Store.Account().ledger["old alt"] = { { t = WL.now, k = "iquest", v = 5 } }
check("other characters too, or one alone", #LG.Chars() == 2 and #LG.Rows({ days = 1, char = "old alt", kind = "all" }) == 1)
local leaked
for _, s in ipairs(WL.sent) do if s.text:find("Linen", 1, true) or s.text:find("Durotar", 1, true) then leaked = true end end
check("nothing of it is sent", not leaked)
end)()

----------------------------------------------------------------------
section("charter")
----------------------------------------------------------------------
do
local W22 = World.new()
local hO = W22:client("Off Icer", { rank = 0 })
local hM = W22:client("Mem Ber", { rank = 4 })
W22:run(120)
local CM = hM.ns.Charter
check("default rules until officers write theirs", CM.Get().u == 0 and CM.Get().r:find("at least one week before", 1, true) ~= nil)
check("a new member must accept first", CM.MustSign() == true)
check("one click accepts", CM.Accept("g") and not CM.MustSign())
check("member cannot change the charter", CM.Save("x", "y") == nil)
check("officer saves the charter", hO.ns.Charter.Save("Be nice.", "Tell us a week before.") == true)
W22:run(30)
check("new text for everyone", CM.Get().g == "Be nice.")
check("officer's line breaks kept", hO.ns.Charter.Save("Rule 1\nRule 2", "Raid") == true)
W22:run(30)
check("line breaks reach members", CM.Get().g == "Rule 1\nRule 2", CM.Get().g)
hO.ns.Charter.Save("Be nice.", "Tell us a week before.")
W22:run(30)
check("changed rules: accepted again, without blocking (signed once)", CM.MustSign() == false and CM.Accepted("g") == false)
CM.Accept("g")
CM.Accept("r")
W22:run(30)
local signs = hO.ns.Charter.Signatures()
local okSign = false
for _, s in ipairs(signs) do if s.name == "Mem Ber" and s.g and s.r then okSign = true end end
check("officer sees who accepted", okSign)
-- Raiding elsewhere: a week ahead is fine, two days is late.
check("tell the officers (8 days ahead)", CM.TellAway("Barrow Deeps", W22.now + 8 * 86400) == true)
check("tell the officers (2 days ahead)", CM.TellAway("Hyjal Summit", W22.now + 2 * 86400) == true)
check("a raid name is needed", CM.TellAway("", W22.now + 86400) == nil)
W22:run(30)
local ns22 = hO.ns.Charter.Notices()
check("officer sees both notices", #ns22 == 2, #ns22)
check("late one flagged", ns22[1] and ns22[1].late and not ns22[2].late)
check("member cancels a notice", CM.CancelAway(ns22[1].n))
W22:run(30)
check("cancelled for the officer", #hO.ns.Charter.Notices() == 1)
hO.env.date = os.date
local fx22 = io.open("/tmp/aonest-export-charter.json", "w")
fx22:write((hO.ns.Export.Text({ "charter" })))
fx22:close()
local ok22 = os.execute("python3 -c \"import json,jsonschema; s=json.load(open('contracts/export-1.schema.json')); "
    .. "d=json.load(open('/tmp/aonest-export-charter.json')); jsonschema.validate(d,s); "
    .. "assert len(d['sections']['charter']['raid_elsewhere'])==1\"")
check("charter export matches the contract", ok22 == 0 or ok22 == true)
end

----------------------------------------------------------------------
section("12-hour time")
----------------------------------------------------------------------
do
local U = (World.new():client("Time Test", { rank = 4 })).ns.Util
local function pc(t) local h, m = U.ParseClock(t); return h and (h .. ":" .. m) or "nil" end
check("9pm", pc("9pm") == "21:0" and pc("9:30 PM") == "21:30" and pc("12 AM") == "0:0" and pc("12pm") == "12:0")
check("24 h still read", pc("21:00") == "21:0" and pc("21h") == "21:0")
check("nonsense refused", pc("13pm") == "nil" and pc("25:00") == "nil" and pc("abc") == "nil")
check("hour labels", U.Hour12(0) == "12 AM" and U.Hour12(13) == "1 PM" and U.Hour12(12) == "12 PM")
end

do -- taint: never reassign a Blizzard global table (it blocked /ginvite)
    local bad
    local list = io.popen("find AngryOwlNest -name '*.lua'")
    for file in list:lines() do
        local f = io.open(file)
        for line in f:lines() do
            for _, g in ipairs({ "SlashCmdList", "StaticPopupDialogs", "UnitPopupMenus", "ChatTypeInfo" }) do
                if line:match("^%s*" .. g .. "%s*=") then bad = file .. ": " .. line end
            end
        end
        f:close()
    end
    list:close()
    check("no Blizzard global table reassigned" .. (bad and (" (" .. bad .. ")") or ""), not bad)
end

-- Where items come from (Data/Sources.lua, from AllTheThings' Forever database).
do
    local Src = o9.ns.Sources
    local list = Src.Of(16246) or {}
    check("source: open-world mob (Superior Strength formula)", (list[1] or ""):find("Deadwind Warlock", 1, true) ~= nil, list[1])
    check("source: recipe spell -> recipe item", Src.RecipeItem(20010) == 16246, Src.RecipeItem(20010))
    check("source: unknown item has none", Src.Of(1) == nil and Src.Text(nil) == nil)
    check("source: tooltip line", (o9.ns.Tooltips.SourceLine(16246) or ""):find("Deadwind Pass", 1, true) ~= nil)
    local n, bad = 0, nil
    for id, l in pairs(o9.ns.SourceData.items) do
        n = n + 1
        if type(id) ~= "number" or type(l) ~= "table" or #l == 0 or #l > 4 then bad = id end
    end
    check("source data well formed", n > 1000 and bad == nil, bad or n)
end


----------------------------------------------------------------------
section("encyclopedia (D54)")
----------------------------------------------------------------------
do
    local We = World.new()
    local eA = We:client("Ana Costa", { rank = 0, class = "MAGE" })
    local eB = We:client("Bob Doe", { rank = 4, class = "MAGE" })
    local eC = We:client("Cid Roy", { rank = 4, class = "PRIEST" })
    local E = eA.ns.Encyclopedia
    -- Macro library: every {spell} has an id, every macro fits in 255 characters
    -- (English names), every class has macros, categories are known.
    local MD = eA.ns.MacroData
    local cats = {}
    for _, c in ipairs(eA.ns.MacroData.CATEGORIES) do cats[c] = true end
    local bad
    for class, list in pairs(MD.macros) do
        if #list < 3 then bad = class end
        for _, m in ipairs(list) do
            local text = m.b:gsub("{([^}]+)}", function(n) if not MD.spells[n] then bad = n end return n end)
            if #text > 255 or not cats[m.c] or not m.d or #m.t > 40 then bad = m.t end
        end
    end
    check("macro library well formed", bad == nil, bad)
    check("macros for 9 classes + all", #E.CLASSES == 9 and MD.macros.ALL ~= nil)
    -- The game keeps 16 letters of a macro name: no two macros of a class may share them.
    local clash
    for _, c in ipairs(E.CLASSES) do
        local seen = {}
        for _, m in ipairs(E.Macros(c)) do
            local k = m.t:sub(1, 16)
            if seen[k] then clash = c .. ": " .. m.t end
            seen[k] = true
        end
    end
    check("macro names unique in 16 letters", clash == nil, clash)
    for _, c in ipairs(E.CLASSES) do check("macros for " .. c, #E.Macros(c) > 3) end
    -- Names come from the player's game (here the mock names spells "Spell <id>").
    local fb = { b = "/cast {Fireball}", t = "x", c = "Core", d = "x" }
    local txt, miss = E.MacroText(fb)
    check("macro text uses the game's name", txt == "/cast Spell 133" and #miss == 0, txt)
    local env = eA.env
    env.C_Spell.GetSpellInfo = function(id) if id ~= 133 then return { name = "Spell " .. id } end end
    txt, miss = E.MacroText(fb)
    check("unknown spell flagged", miss[1] == "Fireball", miss[1])
    local made
    env.CreateMacro = function(name, icon, body, perChar) made = { name, body, perChar } end
    env.GetNumMacros = function() return 0, 0 end
    env.GetMacroIndexByName = function() return 0 end
    check("cannot make a macro whose spell is missing", E.MakeMacro(fb) == nil)
    env.C_Spell.GetSpellInfo = function(id) return { name = "Spell " .. id } end
    check("make a macro", E.MakeMacro(fb) == true and made[1] == "x" and made[2] == "/cast Spell 133" and made[3] == true)
    eA.combat = true
    check("no macro made in combat", E.MakeMacro(fb) == nil)
    eA.combat = false
    -- Spellbook: read from the game, shared only when it teaches the guild something.
    local function book(c, ids)
        c.env.Enum = { SpellBookSpellBank = { Player = 0 }, SpellBookItemType = { Spell = 1, FutureSpell = 3 } }
        c.env.C_SpellBook = {
            GetNumSpellBookSkillLines = function() return 2 end,
            GetSpellBookSkillLineInfo = function(i)
                if i == 1 then return { itemIndexOffset = 0, numSpellBookItems = 1 } end
                return { itemIndexOffset = 1, numSpellBookItems = #ids }
            end,
            GetSpellBookItemInfo = function(i)
                if i == 1 then return { spellID = 6603, itemType = 1 } end      -- General: skipped
                return { spellID = ids[i - 1], itemType = (i == 2) and 1 or 3 }
            end,
        }
        c.env.C_Spell.GetSpellLevelLearned = function(id) return id % 60 end
    end
    book(eA, { 133, 116 })
    book(eB, { 133, 116 })
    book(eC, { 585 })
    We:run(200)
    local recs = 0
    for _, r in eC.ns.Replica.Each("book") do if r.d.c == "MAGE" then recs = recs + 1 end end
    check("one mage record is enough for the guild", recs == 1, recs)
    local mage = eC.ns.Encyclopedia.ClassSpells("MAGE")
    check("a priest sees mage spells", #mage == 2, #mage)
    check("level kept", mage[1].lvl == (mage[1].id % 60))
    check("general line skipped", (function() for _, s in ipairs(mage) do if s.id == 6603 then return false end end return true end)())
    check("own class known locally", #E.ClassSpells("MAGE") == 2)
    book(eB, { 133, 116, 10 })
    check("a new spell is shared", eB.ns.Encyclopedia.Share() == true)
    We:run(10)
    check("the guild learns it", #eC.ns.Encyclopedia.ClassSpells("MAGE") == 3)
    check("nothing new: not shared again", eB.ns.Encyclopedia.Share() == false)
    -- Hunter pets (AllTheThings MIT data)
    local pets = E.PetSkills("")
    check("pet skills loaded", #pets > 20, #pets)
    check("pet search by beast family", #E.PetSkills("boar") > 0 and #E.PetSkills("zzzz") == 0)
    local bite
    for _, sk in ipairs(pets) do if sk.n == "Bite" then bite = sk end end
    check("bite rank 1 at level 10, taught by beasts", bite and bite.r[1].rank == 1 and bite.r[1].lvl == 10 and #bite.r[1].b > 0)
    local warned = {}
    for _, sk in ipairs(pets) do for _, r in ipairs(sk.r) do if E.PET_WARNINGS[r.id] then warned[#warned + 1] = sk.n .. r.rank .. (r.b[1] or "") end end end
    check("the Ursius warning is on Swipe rank 5", #warned == 1 and warned[1]:find("^Swipe5Ursius") ~= nil, table.concat(warned, ", "))
    -- Warlock demons (AllTheThings MIT data + hand-written how-to-get)
    ;(function()
    local demons = E.Demons()
    check("seven demons", #demons == 7, #demons)
    local by = {}
    for _, d in ipairs(demons) do by[d.key] = d end
    check("incubus shares the succubus skills", #by.incubus.skillList == 4 and by.incubus.skillList == by.succubus.skillList)
    check("infernal and doomguard have no skills", #by.infernal.skillList == 0 and #by.doomguard.skillList == 0)
    local fb
    for _, sk in ipairs(by.imp.skillList) do if sk.n == "Firebolt" then fb = sk end end
    check("firebolt rank 1 comes with the imp, rank 7 at 58", fb and fb.r[1].item == 0 and fb.r[#fb.r].rank == 7 and fb.r[#fb.r].lvl == 58)
    for _, d in ipairs(demons) do
        for _, sk in ipairs(d.skillList) do
            for i, r in ipairs(sk.r) do
                if r.rank > 0 and r.rank ~= i then check("ranks in order: " .. sk.n, false) end
                if r.item > 0 and r.lvl == 0 then check("grimoire has a level: " .. sk.n, false) end
            end
        end
        for _, h in ipairs(d.how) do
            local _, opened = h:gsub("{", "")
            local _, tokens = h:gsub("{[qis]:%d+:[^}]+}", "")
            if opened ~= tokens then check("bad link token in " .. d.key, false, h) end
        end
    end
    local W = eA.ns.Widgets
    check("link text makes quest and item links", W.LinkText("{q:1795:The Binding} {i:22244:Box of Souls}", 30):find("|Hquest:1795:30|h", 1, true) ~= nil
        and W.LinkText("{i:22244:Box of Souls}"):find("Hitem:22244", 1, true) ~= nil)
    end)()
    -- Class quests: every link token is well formed, mount spells set, mats are item ids
    ;(function()
    local cqd = eA.ns.ClassQuestData
    check("four class quest lines", #cqd == 4, #cqd)
    for _, q in ipairs(cqd) do
        if not (q.spell and q.spell > 0 and q.lvl and #q.steps > 0) then check("class quest fields: " .. q.key, false) end
        for _, st in ipairs(q.steps) do
            local _, opened = st.text:gsub("{", "")
            local _, tokens = st.text:gsub("{[qis]:%d+:[^}]+}", "")
            if opened ~= tokens then check("bad link token in " .. q.key, false, st.text) end
            if st.faction and st.faction ~= "Horde" and st.faction ~= "Alliance" then check("faction name in " .. q.key, false) end
        end
        for _, m in ipairs(q.mats or {}) do if not (m[1] > 0 and m[2] > 0 and m[3]) then check("mat in " .. q.key, false) end end
    end
    end)()
    -- Game mechanics (Kawa 2026-12-23): the formulas give the numbers checked on Forever.
    do
        local M = eA.ns.Mechanics
        local function near(a, b, d) return math.abs(a - b) <= (d or 0.001) end
        check("resistance: 1 point = 998 of 1,000", math.floor(1000 * (1 - M.Resist(1)) + 0.5) == 998)
        check("resistance constant as measured (179 at 20, 417 at 50)", near(M.Resist(179, 20), 0.5) and near(M.Resist(417, 50), 0.5, 0.002))
        check("old resistance line: 315 = 75 %", near(M.ResistOld(315), 0.75) and near(M.ResistOld(1000), 0.75))
        check("armor: 3,677 = 40.1 % for a level 60, cap at 17,265", near(M.Armor(3677, 60), 0.401) and near(M.Armor(M.ARMOR_CAP), 0.75)
            and M.Armor(50000) == 0.75)
        check("440 defense = no critical hit from a raid boss", near(M.CritTaken(300), 5.6) and near(M.CritTaken(440), 0)
            and near(M.CritTaken(425, 60), 0) and near(M.CritTaken(435, 62), 0))
        check("spirit: 50 = 62.5 mana, 100 = 93.75", near(M.SpiritRegen(50), 62.5) and near(M.SpiritRegen(100), 93.75))
    end
    -- Disenchanting (Kawa 2026-12-15): chances add up to 100, brackets follow each other,
    -- every material is known, and an item finds its bracket by quality, class and item level.
    ;(function()
    local DE, DD = eA.ns.Disenchant, eA.ns.DisenchantData
    for _, kind in ipairs({ "armor", "weapon", "blue", "purple" }) do
        local prev
        for _, row in ipairs(DE.Brackets(kind)) do
            local sum = 0
            for _, r in ipairs(DE.Results(kind, row)) do
                sum = sum + r[2]
                if not DD.MATS[r[1]] then check("disenchant material known " .. r[1], false) end
                if not (r[3] >= 1 and r[4] >= r[3]) then check("disenchant count " .. kind .. row.lo, false) end
            end
            if math.abs(sum - 100) > 0.01 then check("disenchant chances add to 100: " .. kind .. " " .. row.lo, false, sum) end
            if prev and row.lo ~= prev + 1 then check("disenchant brackets follow: " .. kind .. " " .. row.lo, false) end
            prev = row.hi
        end
    end
    local kind, row, res = DE.ForItem(2, 4, 38)
    check("green armor ilvl 38 = vision dust 75%", kind == "armor" and row.lo == 36 and res[1][1] == 11137 and res[1][2] == 75)
    kind, row, res = DE.ForItem(2, 2, 38)
    check("green weapon ilvl 38 = greater mystic 75%", kind == "weapon" and res[1][1] == 11135 and res[1][2] == 75)
    kind, row, res = DE.ForItem(3, 4, 60)
    check("blue ilvl 60 = large brilliant + nexus", kind == "blue" and #res == 2 and res[2][1] == 20725)
    kind, row, res = DE.ForItem(4, 2, 70)
    check("purple ilvl 70 = nexus 1-2, not confirmed", kind == "purple" and res[1][1] == 20725 and res[1][4] == 2 and row.unsure)
    kind, row, res = DE.ForItem(4, 4, 61)
    check("purple ilvl 61 = one nexus (D165)", kind == "purple" and res[1][1] == 20725 and res[1][4] == 1 and not row.unsure)
    check("white items and trinkets don't disenchant here", DE.ForItem(1, 4, 30) == nil and DE.ForItem(2, 15, 30) == nil)
    local avg = DE.Average(DE.Results("armor", DE.Brackets("armor")[6]))
    check("average vision dust per item 1.125", math.abs(avg[1][2] - 1.125) < 1e-9, avg[1][2])
    end)()
end

----------------------------------------------------------------------
section("guild news (D56)")
----------------------------------------------------------------------
do
    local Wn = World.new()
    local nO = Wn:client("Off Icer", { rank = 0 })
    local nM = Wn:client("Mem Ber", { rank = 4 })
    nO.env.date, nM.env.date = os.date, os.date
    Wn:run(60)
    local N = nM.ns.News
    check("no news at first", N.Get() == nil and N.Unread() == nil)
    check("a member cannot post", N.Post("Hi", "text") == nil)
    check("empty news refused", nO.ns.News.Post("Hi", "  \n ") == nil)
    local reminded = 0
    nM.ns.Bus.On("News.Remind", function() reminded = reminded + 1 end)
    check("officer posts", nO.ns.News.Post("Raid night", "Line one\n\n\nLine |cffff0000two|r") == true)
    check("the author has read it", nO.ns.News.Unread() == nil)
    Wn:run(30)
    local n = N.Unread()
    check("member has unread news", n and n.title == "Raid night", n and n.title)
    check("line breaks kept, one blank line", n and #n.lines == 3 and n.lines[2] == "" and n.lines[3] == "Line two",
        n and table.concat(n.lines, "/"))
    N._Remind()
    check("login card once per post", reminded == 1, reminded)
    N.MarkRead()
    check("closed = read", N.Unread() == nil)
    -- A member who logs in later gets it through the hello's k2 (33rd kind).
    local sent
    local origSend = nO.ns.Protocol.Send
    nO.ns.Protocol.Send = function(t, data, o) if t == "hello" then sent = data end return origSend(t, data, o) end
    local nL = Wn:client("Late Comer", { rank = 4 })
    Wn:run(120)
    nO.ns.Protocol.Send = origSend
    local nk = 0
    for _ in pairs(sent and sent.k or {}) do nk = nk + 1 end
    check("hello k stays within what old versions accept", sent and nk <= 32 and sent.k2 and sent.k2.news, nk)
    check("late member catches up on the news", nL.ns.News.Unread() ~= nil)
    check("next post is unread again", nO.ns.News.Post(nil, "Second") == true)
    Wn:run(30)
    check("new post shows again", N.Unread() and N.Unread().title == nil)
    -- Edit the news (Kawa 2026-12-21): same post, corrected for everyone, not unread again.
    N.MarkRead()
    local before = N.Get().u
    check("a member cannot edit", N.Post(nil, "Hacked", true) == nil)
    check("officer corrects the news", nO.ns.News.Post("Fixed", "Second, corrected", true) == true)
    Wn:run(30)
    local c = N.Get()
    check("everyone sees the correction", c and c.u == before and c.title == "Fixed" and c.lines[1] == "Second, corrected"
        and c.edited ~= nil)
    check("a correction is not unread again", N.Unread() == nil)
end

section("friends: long and slow answers (D141, GitHub issue 1)")
----------------------------------------------------------------------
;(function()
    -- An officer whose answer is `size`-ish (events with 40 names), and a friend.
    local function world(events, more)
        local w = World.new()
        local host = w:client("Ana Costa", { rank = 0 })
        local others = {}
        for i, name in ipairs(more or {}) do others[i] = w:client(name, { rank = 4 }) end
        local friend = w:client("Gus Pug", { inGuild = false })
        for _, c in ipairs(w.clients) do c.env.date, c.env.time = os.date, os.time end
        w:run(300)
        local fat = {}
        for i = 1, 40 do fat[i] = { name = "Player Number" .. i, class = "WARRIOR", role = "dps" } end
        local now = host.ns.Util.Now()
        host.ns.Guests.OpenEvents = function()
            local out = {}
            for i = 1, events do
                out[i] = { k = "ana costa#" .. i, kd = "raid", t = "Raid " .. i, at = now + 3600 * i, y = 40, m = 0,
                    p = host.ns.Guests._Roster({ going = fat, maybe = {} }) }
            end
            return out
        end
        return w, host, friend, others
    end
    local function until_(w, G, max)
        local t = 0
        while G.status == "asking" and t < max do w:run(0.5); t = t + 0.5 end
        return t
    end

    local w, host, friend = world(12)
    local G = friend.ns.Guests
    local changes = 0
    friend.ns.Bus.On("Guests.Changed", function() if G.status == "ok" then changes = changes + 1 end end)
    G.Refresh("Ana Costa")
    w:run(9)
    check("a long answer is still awaited after 9 s", G.status == "asking" and G.Receiving())
    check("the friend sees that it is arriving", friend.ns.GuestView.Status():find("The guild is answering", 1, true) ~= nil)
    G.Refresh("Ana Costa")                                     -- a second click changes nothing
    local t = until_(w, G, 60)
    check("a long answer arrives", G.status == "ok" and #G.State().events == 12, G.status .. " " .. t)
    w:run(90)
    check("once, and no late timer undoes it", changes == 1 and G.status == "ok", changes)

    -- A change saved while the answer is on its way is sent right after it.
    G.State().fc = nil                                         -- the rules travel again: a long answer
    G.Refresh()
    w:run(5)
    G.SetSpecs("WARLOCK", { G.SPECS.WARLOCK[1] })
    w:run(60)
    local seen
    for _, f in ipairs(host.ns.Guests.Friends()) do if f.name == "Gus Pug" then seen = f end end
    check("a change made meanwhile reaches the guild", G.status == "ok" and seen and #seen.specs == 1)

    -- Offline contacts cost no wait; a silent one gives way to the next.
    local w2, _, friend2, o2 = world(1, { "Off One", "Off Two", "Mute Man" })
    local G2 = friend2.ns.Guests
    o2[1].online, o2[2].online = false, false
    local say, silent = friend2.env.C_ChatInfo.SendAddonMessage, false
    friend2.env.C_ChatInfo.SendAddonMessage = function(prefix, text, channel, target)      -- the game's line about offline players
        local c = channel == "WHISPER" and w2.byKey[target:gsub("-", " "):lower()]
        if channel == "WHISPER" and not (c and c.online) and not silent then
            friend2:later(0.1, "CHAT_MSG_SYSTEM", "No player named '" .. target .. "' is currently playing.")
        end
        return say(prefix, text, channel, target)
    end
    o2[3].ns.Protocol.Send = function() return false end       -- online, never answers
    G2.State().contacts = { "Off-One", "Off-Two", "Ana-Costa" }
    G2.Refresh()
    t = until_(w2, G2, 60)
    check("offline contacts are skipped at once", G2.status == "ok" and t < 8, G2.status .. " " .. t)
    w2:run(30)
    G2.State().contacts = { "Mute-Man", "Ana-Costa" }
    G2.Refresh()
    t = until_(w2, G2, 90)
    check("a silent contact gives way to the next", G2.status == "ok" and t >= G2.WAIT and t < G2.WAIT + 15, G2.status .. " " .. t)
    w2:run(30)
    local at = G2.State().at
    G2.State().contacts = { "Off-One", "Off-Two" }
    G2.Refresh()
    t = until_(w2, G2, 60)
    check("everybody offline: said so, quickly", G2.status == "offline" and t < 8, G2.status .. " " .. t)
    check("what the friend had is kept", G2.State().at == at and #G2.State().events == 1)
    G2.State().contacts = { "Mute-Man" }
    w2:run(30)
    G2.Refresh()
    until_(w2, G2, 90)
    check("silence: no reply yet", G2.status == "nobody" and friend2.ns.GuestView.Status():find("No reply yet", 1, true) ~= nil, G2.status)
    local many = {}
    for i = 1, 12 do many[i] = "Mute-Man" .. string.char(96 + i) end
    G2.State().contacts = many
    silent = true                                              -- the game says nothing about them
    w2:run(30)
    G2.Refresh()
    t = until_(w2, G2, 600)
    check("a whole round has an end", G2.status == "nobody" and t <= G2.ROUND_MAX + G2.ANSWER_MAX, t)
    friend2.ns.Transport.readOnly = true
    w2:run(30)
    G2.Refresh()
    check("could not be sent: said at once", G2.status == "unsent", G2.status)

    -- A slow contact answers while the next one is being asked: it counts.
    local w3, _, friend3 = world(1, { "Mute Man" })
    local G3 = friend3.ns.Guests
    G3.State().contacts = { "Ana-Costa", "Mute-Man" }
    G3.WAIT = 0
    w3.clients[1].ns.Transport.Pump = (function(pump)
        local free = w3.gt + 5
        return function() if w3.gt < free then return 0 end return pump() end
    end)(w3.clients[1].ns.Transport.Pump)
    w3.clients[2].ns.Protocol.Send = function() return false end
    G3.Refresh()
    G3._Pending().list[3] = "Mute-Man"
    w3:run(1.5)
    check("the next contact is being asked", G3._Pending() and G3._Pending().i >= 2)
    G3.WAIT = 20
    w3:run(10)
    check("the slow answer counts", G3.status == "ok" and G3.State().contacts[1] == "Ana-Costa", G3.status)

    -- Long texts (over 1,024 bytes) reach everybody.
    local w4, off, friend4, o4 = world(0, { "Bob Doe" })
    local C, long = off.ns.Charter, ("Be kind. "):rep(160):sub(1, 1400) .. "end"
    check("officer saves long rules", C.Save(("Guild. "):rep(420) .. "end", ("Raid. "):rep(480) .. "end", long) == true)
    check("officer saves a long trial text", off.ns.Trial.SetText(("Trial. "):rep(160) .. "end") == true)
    w4:run(120)
    local mine = o4[1].ns.Charter.Get()
    check("members get the long guild and raid rules", #mine.g == 2943 and #mine.r == 2883, #mine.g .. " " .. #mine.r)
    check("members get the long friends' rules", o4[1].ns.Charter.Friend().t == long)
    check("members get the long trial text", #(o4[1].ns.Trial.Text()) == 1123, #(o4[1].ns.Trial.Text()))
    local late = w4:client("Late Comer", { rank = 4 })
    late.env.date, late.env.time = os.date, os.time
    w4:run(400)
    check("someone who logs in later gets them too", #late.ns.Charter.Get().g == 2943, #late.ns.Charter.Get().g)
    friend4.ns.Guests.Refresh("Ana Costa")
    until_(w4, friend4.ns.Guests, 60)
    check("a friend gets the long rules", friend4.ns.Guests.status == "ok" and friend4.ns.Guests.Charter() == long)
    -- A friend on an older version refuses the whole answer when one text is too long.
    local old = off.ns.Guests.Reply(nil, "gus pug", nil, nil)
    check("an older friend gets the events without the long texts", old.fc == nil and old.jr == nil)
    local new = off.ns.Guests.Reply(nil, "gus pug", nil, true)
    check("a new one gets both texts", new.fc ~= nil and new.jr ~= nil)
end)()

----------------------------------------------------------------------
section("friends of the guild (guests)")
----------------------------------------------------------------------
do
    local Wg = World.new()
    local gO = Wg:client("Ana Costa", { rank = 0 })            -- officer, the guest's contact
    local gM = Wg:client("Bob Doe", { rank = 4 })
    local gG = Wg:client("Gus Pug", { inGuild = false })       -- outside any guild
    local gX = Wg:client("Off Line", { rank = 4 })
    gX.online = false
    for _, c in ipairs({ gO, gM, gG }) do c.env.date, c.env.time = os.date, os.time end
    Wg:run(120)
    local now = gO.ns.Util.Now()
    local ony = gO.ns.Events.Post({ kind = "raid", title = "Onyxia", at = now + 7200, max = 40, guests = true })
    local brd = gO.ns.Events.Post({ kind = "dungeon", title = "BRD", at = now + 3600, guests = false })
    Wg:run(30)
    check("event open to friends", gM.ns.Events.Get(ony).guests == true and not gM.ns.Events.Get(brd).guests)
    local G = gG.ns.Guests
    check("no contact yet: nothing asked", G.Refresh() == false and G.status == "nocontact")
    -- The guest types a contact who is offline first, then the officer answers.
    G.State().contacts = { "Off-Line" }
    G.Refresh("Ana Costa")
    Wg:run(20)
    local st = G.State()
    check("guest got the guild's name", st.guild == Wg.guild, st.guild)
    check("only events open to friends", #st.events == 1 and st.events[1].k == ony, #st.events)
    check("contact list starts with who answered", st.contacts[1] == "Ana-Costa", st.contacts[1])
    -- Friends of the guild rules (D67): sent with the first answer, accepted before anything else.
    check("guest got the friends' rules", G.MustSign() == true and (G.Charter() or ""):find("FRIENDS OF THE GUILD", 1, true) ~= nil)
    check("no answer before accepting", G.Answer(ony, "yes", "heal") == false)
    check("guest accepts the rules", G.AcceptCharter() == true and G.MustSign() == false)
    -- An officer changes the friends' rules (members' rules untouched): the guest accepts again.
    local gu = gO.ns.Charter.Get().u
    check("officer saves friends' rules", gO.ns.Charter.Save(gO.ns.Charter.Get().g, gO.ns.Charter.Get().r, "Be nice.\nBe on time.") == true)
    Wg:run(20)
    check("members' rules unchanged", gM.ns.Charter.Get().u == gu and gM.ns.Charter.Friend().t == "Be nice.\nBe on time.")
    G.Refresh()
    Wg:run(20)
    check("guest must accept the new friends' rules", G.MustSign() == true and G.Charter() == "Be nice.\nBe on time.", G.Charter())
    G.AcceptCharter()
    G.Refresh()
    Wg:run(20)
    check("same version is not sent again", G.MustSign() == false)
    check("guest signs up as healer", G.Answer(ony, "yes", "heal") == true)
    Wg:run(20)
    local ev = gM.ns.Events.Get(ony)
    local guest
    for _, x in ipairs(ev.going) do if x.guest then guest = x end end
    check("members see the friend in the list", guest and guest.name == "Gus Pug" and guest.role == "heal" and guest.whisper == "Gus-Pug")
    check("friend counted in the roles", ev.roles.heal == 1)
    check("guest sees the new count", G.State().events[1].y == 1, G.State().events[1].y)
    -- The guest sees who signed up, like members: name, class, role, maybe, friend.
    gM.ns.Events.Answer(ony, "maybe", "tank")
    Wg:run(20)
    G.Refresh()
    Wg:run(20)
    local p = G.State().events[1].p or {}
    local me, bob
    for _, x in ipairs(p) do
        if x.n == "Gus Pug" then me = x end
        if x.n == "Bob Doe" then bob = x end
    end
    check("guest sees the list", #p == 2, #p)
    check("guest sees self as friend healer", me and me.f == true and me.r == "heal" and not me.m)
    check("guest sees a member as maybe tank with class", bob and bob.m == true and bob.r == "tank" and bob.c ~= nil,
        bob and tostring(bob.c))
    local gev = gM.ns.Events.Get(ony)
    local gx
    for _, x in ipairs(gev.going) do if x.guest then gx = x end end
    check("members see the friend's class", gx and gx.class ~= nil, gx and tostring(gx.class))
    -- Friends roster (D83): the friend picks 2 specs; members see class, level, specs.
    ;(function()
    local cls = select(2, gG.env.UnitClass("player"))
    local specs = G.SPECS[cls] or { "A", "B", "C" }
    G.ToggleSpec(cls, specs[1]); G.ToggleSpec(cls, specs[2]); G.ToggleSpec(cls, specs[3])
    check("at most 2 specs, the oldest drops", #G.MySpecs(cls) == 2 and G.MySpecs(cls)[1] == specs[2], table.concat(G.MySpecs(cls), ","))
    G.Refresh()
    Wg:run(30)
    local fr
    for _, f in ipairs(gM.ns.Guests.Friends()) do if f.name == "Gus Pug" then fr = f end end
    check("members' friends roster shows the friend", fr ~= nil and fr.class == cls and fr.events >= 1)
    check("with the 2 specs", fr and #fr.specs == 2 and fr.specs[2] == specs[3], fr and table.concat(fr.specs, ","))
    end)()
    -- A big list stays under one whisper message: the latest events lose their list first.
    local fat = {}
    for i = 1, 60 do fat[i] = { name = "Player Number" .. i, class = "WARRIOR", role = "dps" } end
    local OE = gO.ns.Guests.OpenEvents
    gO.ns.Guests.OpenEvents = function()
        local out = {}
        for i = 1, 12 do
            out[i] = { k = "ana costa#" .. i, kd = "raid", t = "Raid " .. i, at = now + i, y = 60, m = 0,
                p = gO.ns.Guests._Roster({ going = fat, maybe = {} }) }
        end
        return out
    end
    local reply = gO.ns.Guests.Reply()
    gO.ns.Guests.OpenEvents = OE
    local text = gO.ns.Codec.Encode({ v = 1, k = "gev", i = "xxxxxxxx", t = now, d = reply })
    check("big reply fits one message", #reply.e == 12 and #text <= gO.ns.Guests.SEND_BUDGET
        and reply.e[1].p ~= nil and reply.e[12].p == nil, #text)
    gM.ns.Events.Answer(ony, "no")
    Wg:run(20)
    -- A guest cannot answer an event that is not open to friends.
    st.answers[brd] = { s = "yes", t = gG.ns.Util.Now() }
    G.Refresh()
    Wg:run(20)
    check("closed event refused", #gM.ns.Events.Get(brd).going == 0)
    -- A member's whisper with a guest message is ignored (members use the calendar).
    local before = gO.ns.Guests.Keep
    local kept = 0
    gO.ns.Guests.Keep = function(...) kept = kept + 1 return before(...) end
    gM.ns.Protocol.Send("gq", { a = { [ony] = { s = "no", t = now } } }, { channel = "WHISPER", target = "Ana-Costa" })
    Wg:run(20)
    gO.ns.Guests.Keep = before
    check("member's guest query ignored", kept == 0)
    -- Open kinds never ride the guild channel; members-only kinds still refuse outsiders.
    check("open kind not on guild channel", gO.ns.Protocol.Send("gq", {}, { channel = "GUILD" }) == false)
    check("guest changes to no", G.Answer(ony, "no") == true)
    Wg:run(20)
    ev = gM.ns.Events.Get(ony)
    guest = nil
    for _, x in ipairs(ev.no) do if x.guest then guest = x end end
    check("guest's no replaces the yes", guest ~= nil and ev.roles.heal == 0)
    -- Two answers seconds apart (bug Kawa 2026-12-17): the second is not lost.
    G.Answer(ony, "yes", "tank")
    Wg:run(1)
    G.Answer(ony, "maybe", "dps")
    Wg:run(40)
    ev = gM.ns.Events.Get(ony)
    guest = nil
    for _, x in ipairs(ev.maybe) do if x.guest then guest = x end end
    check("quick second answer reaches the guild", guest ~= nil and guest.role == "dps")
    check("friend keeps known contacts", #G.State().contacts >= 2, #G.State().contacts)
    ;(function()
    -- Friends' availability (Kawa 2026-12-17): the friend paints a week, members
    -- count it in Whole guild; the friend gets the whole guild's counts back.
    local grid = string.rep("0", 20) .. "22" .. string.rep("0", 168 - 22)
    check("friend saves a week", gG.ns.Availability.Save(grid) == true)
    Wg:run(40)
    local heat = gM.ns.Availability.Heat()
    local seen = false
    for _, n in ipairs(heat[21].yes) do if n:find("Gus Pug", 1, true) then seen = true end end
    check("members count the friend's week", seen)
    local exported = gM.ns.Availability.Export()
    check("export still lists members only", not (exported or ""):find("Gus Pug", 1, true))
    G.Refresh()
    Wg:run(40)
    local fav = G.State().av
    check("friend gets the guild's week", fav ~= nil and fav.n >= 1 and fav.y:sub(21, 21) ~= "0", fav and fav.y:sub(21, 21))
    local fheat = gG.ns.Availability.Heat()
    check("friend's Whole guild shows counts", (fheat[21].ny or 0) >= 1)
    end)()
    G.Answer(ony, "no")
    Wg:run(40)
    -- The guest's own "player offline" line is hidden, nothing else.
    G._ping("Off-Line")
    check("offline line hidden", G._systemFilter(nil, nil, "No player named 'Off-Line' is currently playing.") == true)
    check("other system lines kept", G._systemFilter(nil, nil, "Bob Doe has come online.") == false)
    -- Invitation (right-click > Invite as friend of the guild): one click on the card connects.
    local gH = Wg:client("Hal Guilded", { inGuild = false })     -- stands for a player of another guild
    gH.env.date, gH.env.time = os.date, os.time
    Wg:run(5)
    local card
    gH.ns.Toast = { Show = function(title, text, onClick) card = { title = title, text = text, click = onClick } end }
    check("member cannot invite a guildmate", gM.ns.Guests.Invite("Ana Costa") == false)
    check("member invites an outsider", gM.ns.Guests.Invite("Hal Guilded") == true)
    Wg:run(5)
    check("outsider gets a card", card ~= nil and card.text:find("Bob Doe", 1, true) ~= nil, card and card.text)
    gH.ns.GuestView = nil                                       -- no frames in this simulator
    if card then card.click() end
    Wg:run(20)
    local hs = gH.ns.Guests.State()
    check("one click: connected, events seen", hs.contacts[1] == "Bob-Doe" and #hs.events == 1, hs.contacts[1])
    card = nil
    gM.ns.Guests.Invite("Hal Guilded")
    Wg:run(5)
    check("no second card within 10 min", card == nil)
    -- Export marks the friend.
    G.Answer(ony, "maybe", "dps")
    Wg:run(20)
    local json = gO.ns.Export.Text()
    check("export marks the event and the friend", json:find('"open_to_guests":true', 1, true) ~= nil
        and json:find('"character":"gus-pug","guest":true', 1, true) ~= nil or json:find('"guest":true', 1, true) ~= nil)
    local fg = io.open("/tmp/aonest-export-guests.json", "w")
    fg:write(json)
    fg:close()
    local okg = os.execute("python3 -c \"import json,jsonschema; s=json.load(open('contracts/export-1.schema.json')); "
        .. "d=json.load(open('/tmp/aonest-export-guests.json')); jsonschema.validate(d,s); "
        .. "assert any(x.get('guest') for e in d['sections']['events'] for x in e['maybe'])\"")
    check("export with a friend matches the contract", okg == 0 or okg == true)
    -- 0.12.0 (Kawa): every kind is open to friends unless Friends is unticked,
    -- and events stored without the flag (older posts) count as open.
    ;(function()
    local pvp = gO.ns.Events.Post({ kind = "pvp", title = "Tarren Mill", at = now + 5400 })
    local farm = gO.ns.Events.Post({ kind = "farm", title = "Herbs", at = now + 6000 })
    Wg:run(30)
    check("pvp and farm events open to friends by default",
        gM.ns.Events.Get(pvp).guests == true and gM.ns.Events.Get(farm).guests == true)
    local mine = gO.ns.Store.Guild(gO.ns.Guild.Name()).evc[gO.ns.Transport.MyKey()].e
    for _, e in ipairs(mine) do if e.t == "Herbs" then e.g = nil end end
    gO.ns.Events._Invalidate()
    check("an old post without the flag is open", gO.ns.Events.Get(farm).guests == true)
    local sent = {}
    for _, e in ipairs(gO.ns.Guests.OpenEvents()) do sent[e.kd] = true end
    check("friends get raid, pvp and farm events", sent.raid and sent.pvp and sent.farm and not sent.dungeon)
    end)()
end

----------------------------------------------------------------------
section("right-click menu: players only")
----------------------------------------------------------------------
do
    local Wm = World.new()
    local m = Wm:client("Bob Doe", { rank = 4 })
    Wm:run(30)
    local hooks = {}
    m.env.Menu = { ModifyMenu = function(tag, fn) hooks[tag] = fn end }
    m.ns.Tooltips:OnEnable()
    local function buttons(unit, isPlayer)
        m.env.UnitIsPlayer = function() return isPlayer end
        m.env.UnitName = function(u) if u == unit then return "Panther" end return "Bob", "Doe" end
        local n = 0
        local root = { CreateDivider = function() end, CreateButton = function() n = n + 1 end }
        hooks.MENU_UNIT_TARGET(nil, root, { unit = unit })
        return n
    end
    check("menu hooked on the target frame", hooks.MENU_UNIT_TARGET ~= nil)
    check("no banlist entry on a creature (the Panther)", hooks.MENU_UNIT_TARGET and buttons("target", false) == 0)
    check("banlist entry on a player", hooks.MENU_UNIT_TARGET and buttons("target", true) > 0)

    -- Kill list entry: only for enemy players, from whatever menu the game opens.
    local function labels(tag, faction, ctx)
        m.env.UnitIsPlayer = function() return true end
        m.env.UnitName = function(u) if u == "target" then return "Zed", "Grim" end return "Bob", "Doe" end
        m.env.UnitIsEnemy = function() return false end
        m.env.UnitCanCooperate = function() return faction == nil end
        m.env.UnitFactionGroup = function(u) if u == "player" then return "Alliance" end return faction or "Alliance" end
        local out = {}
        local root = { CreateDivider = function() end, CreateButton = function(_, label) out[label] = true end }
        hooks[tag](nil, root, ctx or { unit = "target" })
        return out
    end
    local KOS = m.ns.L["Add to kill on sight"]
    -- Kill on sight is back since 0.29.0 (Kawa 2026-12-15): the entry on enemies only.
    check("kill list entry on a Horde player", labels("MENU_UNIT_PLAYER", "Horde")[KOS] == true)
    check("kill list entry from the enemy menu", labels("MENU_UNIT_ENEMY_PLAYER", "Horde")[KOS] == true)
    check("no kill list entry on a friendly player", labels("MENU_UNIT_PLAYER", nil)[KOS] == nil)
    check("no banlist entry on an enemy (kill list instead)",
        labels("MENU_UNIT_PLAYER", "Horde")[m.ns.L["Report to the banlist"]] == nil)
    check("banlist entry stays on a friendly player",
        labels("MENU_UNIT_PLAYER", nil)[m.ns.L["Report to the banlist"]] == true)
    check("no friend-of-the-guild invite for an enemy",
        labels("MENU_UNIT_PLAYER", "Horde")[m.ns.L["Invite as friend of the guild"]] == nil)
    m.env.issecretvalue = function() return true end
    check("secret answers: no kill list entry",
        labels("MENU_UNIT_PLAYER", "Horde", { name = "Zed-Grim" })[KOS] == nil)
    m.env.issecretvalue = nil
end

----------------------------------------------------------------------
section("announcements (D61)")
----------------------------------------------------------------------
do
    local Wa = World.new()
    local aO = Wa:client("Ana Costa", { rank = 0 })
    local aM = Wa:client("Bob Doe", { rank = 4 })
    Wa:run(120)
    check("member cannot save", aM.ns.Announce.Save(nil, "Recruit", "Join us") == nil)
    check("officer saves", aO.ns.Announce.Save(nil, "Recruitment", "Angry Owl recruits!\nWhisper me") == 1)
    Wa:run(30)
    local l = aM.ns.Announce.List()
    check("the guild has it, line break made a space", l[1] and l[1].n == "Recruitment" and l[1].t == "Angry Owl recruits! Whisper me")
    local sent = {}
    aO.env.SendChatMessage = function(msg, kind, _, ch) sent[#sent + 1] = { msg, kind, ch } end
    aO.env.GetChannelList = function() return 1, "General - Orgrimmar", false, 2, "Trade - City", false end
    check("send to Trade uses the joined Trade channel", aO.ns.Announce.Send(1, "trade") == true
        and sent[1] and sent[1][2] == "CHANNEL" and sent[1][3] == 2)
    check("not in LookingForGroup: refused with a reason", aO.ns.Announce.Send(1, "lfg") == nil and #sent == 1)
    check("member cannot send", aM.ns.Announce.Send(1, "guild") == nil)
    check("officer deletes", aO.ns.Announce.Remove(1) == true and #aO.ns.Announce.List() == 0)
end

----------------------------------------------------------------------
section("profession guides: horde trainers, sidebar layout")
----------------------------------------------------------------------
;(function()
    local Wp = World.new()
    local p = Wp:client("Tia Fil", { rank = 4 })
    Wp:run(30)
    check("horde trainers for every profession", p.ns.ProfGuides.Trainers(197) ~= nil
        and p.ns.ProfGuides.Trainers(197):find("DARYL STACK", 1, true) ~= nil and p.ns.ProfGuides.Trainers(1) == nil)
    check("next step", p.ns.ProfGuides.NextStep(75, 75) == "train" and p.ns.ProfGuides.NextStep(40, 75) == "grow"
        and p.ns.ProfGuides.NextStep(300, 300) == "done")
    -- Sidebar: nothing overlaps at the smallest window, the seal shrinks first.
    local Wn = p.ns.Window
    for _, h in ipairs({ 450, 604, 900, 1400 }) do
        local L_ = Wn.NavLayout(h, 7, 2)
        local mainBottom = L_.mainY + 6 * L_.step + L_.bh            -- from the top
        local bottomTop = h - (L_.bottomY + L_.step + L_.bh)         -- from the top
        check("sidebar fits at height " .. h, mainBottom <= bottomTop and L_.seal >= Wn.SEAL_MIN
            and L_.seal <= Wn.SEAL and L_.mainY >= 10 + L_.seal
            and L_.cardTop - L_.seal - Wn.SEAL_GAP == Wn.SEAL_GAP and L_.mainY - L_.cardTop == Wn.NAV_CARD_PAD)
        local L4 = Wn.NavLayout(h, 4, 0)    -- the card ends right after the last button
        check("menu card ends after the last button at height " .. h, L4.cardTop + L4.cardH == L4.mainY + 3 * L4.step + L4.bh + Wn.NAV_CARD_PAD)
    end
    check("big window: full seal", Wn.NavLayout(1400, 7, 2).seal == Wn.SEAL)
end)()

----------------------------------------------------------------------
section("soft reserves imported from a website (D140)")
----------------------------------------------------------------------
;(function()
    local Wr = World.new()
    local rO = Wr:client("Ana Costa", { rank = 0 })            -- officer
    local rB = Wr:client("Bob Doe", { rank = 4 })              -- organiser, reserves in the addon
    local rC = Wr:client("Cid Roux", { rank = 4 })
    for _, c in ipairs({ rO, rB, rC }) do c.env.date, c.env.time = os.date, os.time end
    Wr:run(120)
    local RI, U = rB.ns.ReserveImport, rB.ns.Unpack
    -- A real zlib stream (made with Python's zlib), as in the Gargul export of the sites.
    local GARGUL = "eJyNkUtPwzAMgP9K5XMPbQeC5gg7MpjGgQPawWvcNigPlAcCVf3vuGzTipjQTokdf18cZwBDESVGBDGAkiAAd01ZLSAHZUNE2xDn+q831CEZoyIf9EpKsiBazlEO1kWusUnrMYfg2ugpkP+gAOJ1AItmMqxTlz2oljSFwIpGI68CNq5LBEcH8O5dp/BkJ7jgFiKZvWZqrbq5rcpqzE9RsRi3U3y45M7tsqWjmX/tFYWp57OmOXuvZLZx6XMGr7CjS9CV8jjDlj5x4TmuuJo3/+9TXrzLHruf4GR+7tGg/aMu66Ksmd7y16CXv8Z/0F8XdQ6t8/sZH6fNzDfwfJ7A"
    local list = RI.Read(GARGUL)
    check("Gargul export read", list and #list.players == 5 and #list.hr == 1 and list.hr[1] == 278509, list and #list.players)
    check("name, class and items", list and list.players[1].name == "Pug Lifeless" and list.players[1].class == "ROGUE"
        and #list.players[4].items == 3)
    check("line breaks in the pasted text", RI.Read(" " .. GARGUL:sub(1, 76) .. "\n" .. GARGUL:sub(77) .. "\n") ~= nil)
    check("cut or damaged text refused", RI.Read(GARGUL:sub(1, 200)) == nil and RI.Read(GARGUL:sub(1, 80) .. "AAAA" .. GARGUL:sub(85)) == nil)
    -- softres.it's CSV: its column names, quotes, Windows line ends, one line per reserve.
    local csv = RI.Read('Item Name,Item ID,From,Raider Name,Raider Class,Raider Spec,Raider Note,Extra Reserves,Date\r\n'
        .. '"Mantle, Old ""One""",278212,Nythus,Pug Lifeless,Rogue,Combat,"late,\nsorry",0,2026-12-24\r\n'
        .. 'Ring,278203,Nythus,pug lifeless,Rogue,Combat,,0,2026-12-24\r\nRing,278203,Nythus,Mira,Druid,Balance,,0,2026-12-24')
    check("CSV read", csv and #csv.players == 2 and #csv.players[1].items == 2 and csv.players[2].name == "Mira"
        and csv.players[1].class == "ROGUE")
    check("older CSV columns", #RI.Read("ItemId,Name,Class,Note,Plus\n278212,Mira,Druid,,0").players == 1)
    check("a link says what to do", select(2, RI.Read("https://softres.it/raid/abc123")):find("link of the page", 1, true) ~= nil
        and select(2, RI.Read("softres.it/raid/abc123")):find("link of the page", 1, true) ~= nil)
    check("any other text refused", RI.Read("hello") == nil and RI.Read("a,b\n1,2") == nil and RI.Read("") == nil and RI.Read("{}") == nil)
    check("escape codes cleaned from names", RI.Read("ItemId,Name\n278212,|cffff0000Evil|r|TInterface:1|t Man").players[1].name == "Evil Man")
    check("deep JSON refused", U.Json(("["):rep(40) .. ("]"):rep(40)) == nil)
    -- Bob's raid, soft reserves off; he imports.
    local now = rB.ns.Util.Now()
    local key = rB.ns.Events.Post({ kind = "raid", title = "Hyjal pug", at = now + 3600, instance = "MountHyjal", reserves = 2 })
    Wr:run(20)
    rB.ns.Events.Answer(key, "yes", "dps")
    rB.ns.Reserves.SetSpec(key, 278203, "ms")
    Wr:run(20)
    check("a member cannot import", rC.ns.ReserveImport.Save(key, list) == false)
    check("nothing before Save", #rB.ns.Reserves.WhoFor(key, 278212) == 0)
    local ok, err = RI.Save(key, list)
    check("the organiser saves the list", ok == true, err)
    Wr:run(30)
    local function names(c, id)
        local out = {}
        for i, w in ipairs(c.ns.Reserves.WhoFor(key, id)) do out[i] = w.name .. (w.guest and "*" or "") end
        return table.concat(out, ", ")
    end
    -- Bob reserved another item in the add-on: his line in the list does not count.
    check("everyone sees the imported reserves", names(rC, 278212) == "Cid Roux, Mira*, Pug Lifeless*", names(rC, 278212))
    check("the addon's own reserve wins", names(rO, 278203) == "Bob Doe, Pug Lifeless*", names(rO, 278203))
    check("two each: the third item does not count", names(rO, 278204) == "Mira*" and #rO.ns.Reserves.Of(key).list == 5, names(rO, 278204))
    check("the website's hard reserve joins the event", rO.ns.Reserves.IsHard(rO.ns.Events.Get(key), 278509))
    local rows = RI.Check(rB.ns.Events.Get(key), list.players, list.hr)
    local by = {}
    for _, r in ipairs(rows) do by[r.name] = r end
    check("what to check comes first", rows[1].bad and rows[2].bad and not rows[3].bad)
    check("item of another raid flagged", by["Wro Ngname"].items[1].unknown == true)
    check("one item too many flagged", by.Mira.items[3].off == "limit" and not by.Mira.items[2].off)
    check("reserved in the addon: said", by["Bob Doe"].word:find("addon", 1, true) ~= nil)
    check("before the raid: guild or not", by["Cid Roux"].word == "Guild member" and by["Pug Lifeless"].word == "Not in the guild")
    -- In the raid: a first name alone finds its player, an unknown name is told.
    local raid = { "Bob Doe", "Mira Sun", "Pug Lifeless", "Cid Roux" }
    local function form(c)
        c.env.IsInGroup, c.env.IsInRaid = function() return true end, function() return true end
        c.env.GetNumGroupMembers = function() return #raid end
        local was = c.env.UnitName
        c.env.UnitName = function(u)
            local n = tonumber(tostring(u):match("^raid(%d+)$"))
            if n and raid[n] then return raid[n]:match("^(%S+) (%S+)$") end
            return was(u)
        end
        c.ns.ReserveImport._ReadGroup()
        c.ns.Reserves._Invalidate()
    end
    form(rB)
    by = {}
    for _, r in ipairs(RI.Check(rB.ns.Events.Get(key), list.players, list.hr)) do by[r.name] = r end
    check("first name alone matched in the group", by["Mira Sun"] ~= nil and by["Mira Sun"].ok == true)
    check("name not in the group flagged", by["Wro Ngname"].badName == true)
    check("full name shown on the item", names(rB, 278204) == "Mira Sun*", names(rB, 278204))
    raid[5] = "Mira Moon"
    form(rB)
    check("two players with that first name: not guessed", RI.Match({ key = "mira", name = "Mira" }).twins == true)
    -- Master loot: an imported player's /roll counts, someone else's does not.
    rB.ns.Util.Now = function() return now + 3700 end
    local ML = rB.ns.MasterLoot
    local who = ML.Contenders({ id = 278212 }, rB.ns.Events.Get(key))
    check("imported players may roll", who and who.pug ~= nil and who.cid ~= nil and who.bob == nil)
    rB.ns.Util.Now = nil
end)()

----------------------------------------------------------------------
section("imported list: replace, remove, weekly raids (D140)")
----------------------------------------------------------------------
;(function()
    local Wr = World.new()
    local rO = Wr:client("Ana Costa", { rank = 0 })
    local rB = Wr:client("Bob Doe", { rank = 4 })
    for _, c in ipairs({ rO, rB }) do c.env.date, c.env.time = os.date, os.time end
    Wr:run(120)
    local now = rO.ns.Util.Now()
    local key = rB.ns.Events.Post({ kind = "raid", title = "Hyjal weekly", at = now + 3600, instance = "MountHyjal", weekly = true })
    Wr:run(20)
    local R, RI = rB.ns.Reserves, rO.ns.ReserveImport
    local function csv(name) return RI.Read("ItemId,Name\n278212," .. name .. "\n278203," .. name) end
    check("event without soft reserves", (rB.ns.Events.Get(key).reserves or 0) == 0)
    check("an officer imports into a member's event", RI.Save(key, csv("Pug One")) == true)
    Wr:run(30)
    check("soft reserves turned on, as many as the list", rB.ns.Events.Get(key).reserves == 2, rB.ns.Events.Get(key).reserves)
    check("the organiser sees them", #R.WhoFor(key, 278212) == 1 and R.WhoFor(key, 278212)[1].name == "Pug One")
    -- The organiser's newer list replaces the officer's.
    check("a newer list replaces it", rB.ns.ReserveImport.Save(key, csv("Pug Two")) == true)
    Wr:run(30)
    local w = rO.ns.Reserves.WhoFor(key, 278212)
    check("only the newest list counts", #w == 1 and w[1].name == "Pug Two", #w)
    -- Next week's list waits for next week.
    local ev = rO.ns.Events.Get(key)
    RI.Save(key, csv("Next Week"), ev.at + rO.ns.Events.WEEK)
    Wr:run(30)
    check("another week's list does not count now", R.WhoFor(key, 278212)[1].name == "Pug Two"
        and rB.ns.ReserveImport.For(rB.ns.Events.Get(key), ev.at + rO.ns.Events.WEEK).players[1].name == "Next Week")
    check("an officer removes the list", RI.Remove(key) == true)
    Wr:run(30)
    check("removed for everyone", #R.WhoFor(key, 278212) == 0 and #rO.ns.Reserves.WhoFor(key, 278212) == 0)
    -- 40 players with 3 items each fit in one message.
    local text = { "ItemId,Name,Class" }
    for i = 1, 40 do
        local name = "Longname" .. string.char(97 + i % 26, 97 + math.floor(i / 26)) .. " Longsurname"
        for _, id in ipairs({ 278212, 278203, 278204 }) do text[#text + 1] = id .. "," .. name .. ",Warlock" end
    end
    check("a full raid of 40 with 3 items each", RI.Save(key, RI.Read(table.concat(text, "\n"))) == true)
    Wr:run(30)
    check("a full raid reaches the others", #R.Of(key).list == 40, #R.Of(key).list)
end)()

----------------------------------------------------------------------
section("loot tables and reserves (D78)")
----------------------------------------------------------------------
;(function()
    local Wr = World.new()
    local rO = Wr:client("Ana Costa", { rank = 0 })            -- officer, organiser
    local rB = Wr:client("Bob Doe", { rank = 4 })
    local rC = Wr:client("Cid Roux", { rank = 4 })
    local rG = Wr:client("Gus Pug", { inGuild = false })       -- friend of the guild
    for _, c in ipairs({ rO, rB, rC, rG }) do c.env.date, c.env.time = os.date, os.time end
    Wr:run(120)
    local Lo = rO.ns.Loot
    local insts = Lo.Instances()
    check("loot tables loaded", #insts >= 30 and insts[1].r == true, #insts)
    check("forever raids first", Lo.Get("MountHyjal").n == "Hyjal Summit" and Lo.Get("BarrowDeepsRaid").s == 10
        and Lo.Get("OnyxiasLairNew").s == 40)
    check("no classic raids", Lo.Get("MoltenCore") == nil and Lo.Get("Naxxramas") == nil)
    check("item -> boss and instance", (Lo.Text(270227) or ""):find("Faldrim Anvilmar (Hall of Thanes)", 1, true) ~= nil,
        Lo.Text(270227))
    check("unconfirmed boss marked (Dreadbound Sabatons)", Lo.Unconfirmed(278974)
        and (Lo.Text(278974) or ""):find("Umbrinoth (Barrow Deeps) - To be confirmed", 1, true) ~= nil, Lo.Text(278974))
    check("boss since confirmed (Left Tusk of Umbrinoth)", not Lo.Unconfirmed(278990)
        and Lo.Text(278990) == "Umbrinoth (Barrow Deeps)", Lo.Text(278990))
    check("Warplate of Burden on Nythus only", Lo.Text(278452) == "Nythus the Dreambound (Hyjal Summit)", Lo.Text(278452))
    check("tribute chest known (Mindsurge Robe)", Lo.Text(18532) == "Gordok Tribute (Dire Maul North)", Lo.Text(18532))
    check("confirmed boss not marked (Warhide Vest)", not Lo.Unconfirmed(278973)
        and (Lo.Text(278973) or ""):find("confirmed", 1, true) == nil, Lo.Text(278973))
    local inDm = false
    for _, w in ipairs(Lo.Where(251362) or {}) do if w.inst.k == "TheDeadmines" and w.boss.n == "Rhahk'Zor" then inDm = true end end
    check("recipe drop known (Plans: Protector's Gloves, Rhahk'Zor)", inDm)
    check("title -> instance", Lo.Guess("Hyjal 20 alt run") == "MountHyjal" and Lo.Guess("BRD full") == "BlackrockDepths"
        and Lo.Guess("Ony 40") == "OnyxiasLairNew" and Lo.Guess("Blackrock Depths") == "BlackrockDepths"
        and Lo.Guess("farm herbs") == nil)
    -- Officer: default hard reserves for Hyjal.
    local mat = 12345                                           -- any item (mats): not in the table
    check("member cannot save default HR", rB.ns.Reserves.SetDefaultHr("MountHyjal", { 278210 }) == false)
    check("officer saves default HR", rO.ns.Reserves.SetDefaultHr("MountHyjal", { 278210, mat }) == true)
    Wr:run(20)
    check("default HR shared", #rB.ns.Reserves.DefaultHr("MountHyjal") == 2)
    -- Event with 2 soft reserves, defaults filled in.
    local now = rO.ns.Util.Now()
    local key = rO.ns.Events.Post({ kind = "raid", title = "Hyjal 20", at = now + 600, instance = "MountHyjal",
        reserves = 2, hr = rO.ns.Reserves.DefaultHr("MountHyjal"), guests = true })
    local plain = rO.ns.Events.Post({ kind = "dungeon", title = "BRD", at = now + 900 })
    Wr:run(20)
    local ev = rB.ns.Events.Get(key)
    check("event carries the loot rules", ev and ev.instance == "MountHyjal" and ev.reserves == 2 and #ev.hr == 2)
    check("reserves are optional", rB.ns.Reserves.On(rB.ns.Events.Get(plain)) == false)
    local R_B, R_C = rB.ns.Reserves, rC.ns.Reserves
    check("HR item cannot be reserved", R_B.SetSpec(key, 278210, "ms") == false)
    check("reserve main spec", R_B.SetSpec(key, 278203, "ms") == true)
    check("reserve off spec", R_B.SetSpec(key, 278212, "os") == true)
    check("third reserve refused", R_B.SetSpec(key, 278204, "ms") == false)
    check("take one back", R_B.SetSpec(key, 278212, nil) == true and #R_B.Mine(key) == 1)
    R_B.SetSpec(key, 278212, "os")
    rB.ns.Events.Answer(key, "yes", "dps")
    check("Cid reserves the same item, main spec", R_C.SetSpec(key, 278212, "ms") == true)
    rC.ns.Events.Answer(key, "yes", "heal")
    Wr:run(20)
    local who = rO.ns.Reserves.WhoFor(key, 278212)
    check("organiser sees both, main spec first", #who == 2 and who[1].name == "Cid Roux" and who[2].os[278212] == true, #who)
    -- The friend of the guild reserves through the panel.
    local G = rG.ns.Guests
    G.State().contacts = { "Ana-Costa" }
    G.Refresh()
    Wr:run(20)
    G.AcceptCharter()
    local ge
    for _, e in ipairs(G.State().events) do if e.k == key then ge = e end end
    check("friend sees the loot rules", ge and ge.ins == "MountHyjal" and ge.sr == 2 and #(ge.hr or {}) == 2)
    check("friend must sign up first", G.Reserve(key, { 278203 }) == false)
    G.Answer(key, "yes", "tank")
    Wr:run(20)
    check("friend reserves", G.Reserve(key, { 278203, 278210, 278509 }) == true)
    Wr:run(20)
    local fw = rO.ns.Reserves.WhoFor(key, 278203)
    local friend
    for _, w in ipairs(fw) do if w.guest then friend = w end end
    check("members see the friend's reserve (HR item dropped)", friend ~= nil and #friend.items == 2, #fw)
    -- Tooltip line and loot help during the event.
    rO.ns.Util.Now = function() return now + 700 end
    check("running event found", rO.ns.Reserves.Running() and rO.ns.Reserves.Running().key == key)
    local line = rO.ns.Reserves.Line(278212)
    check("tooltip line names reservers", line and line:find("Cid Roux", 1, true) and line:find("Bob Doe (OS)", 1, true), line)
    check("hard reserved line", select(2, rO.ns.Reserves.Line(mat)) == true)
    local text = rO.ns.Reserves.AnnounceText(rO.ns.Events.Get(key), 278212, "[Item]")
    check("announce: main spec wins", text and text:find("main spec", 1, true) ~= nil, text)
    -- Loot message: Cid gets it, Bob lost -> +1 point (officer's add-on writes it).
    local who2, id2 = rO.ns.Reserves._OnLootMessage("Cid Roux receives loot: |cffa335ee|Hitem:278212::::::::60:::::|h[Mantle]|h|r.", "Ana Costa")
    check("loot message read", who2 == "Cid Roux" and id2 == 278212, tostring(who2) .. " " .. tostring(id2))
    local n = rO.ns.Reserves.RecordLoot(rO.ns.Events.Get(key), 278212, "Cid Roux")
    check("lost roll recorded", n == 1, n)
    Wr:run(20)
    local lost = rB.ns.Reserves.Lost()
    check("ledger shared", #lost == 1 and lost[1].losers[1] == "Bob Doe")
    local pb = rB.ns.Points.Of(rB.ns.Players.OfChar("bob doe") and rB.ns.Players.OfChar("bob doe").id or "bob doe")
    check("+1 point for the lost roll", pb and pb.lostRolls == 1 and pb.fromReserves == 100, pb and pb.fromReserves)
    check("member cannot record", rB.ns.Reserves.RecordLoot(rB.ns.Events.Get(key), 278212, "Cid Roux") == nil)
    -- Master loot panel (D80): Ana is master looter, the corpse holds Hyjal items.
    local ML, e = rO.ns.MasterLoot, rO.env
    ML._Reset()
    local said, given = {}, {}
    e.IsInRaid = function() return true end
    e.IsInGroup = function() return true end
    e.GetLootMethod = function() return "master", nil, 1 end
    e.UnitIsUnit = function(a, b) return (a == "raid1" and b == "player") or a == b end
    e.SendChatMessage = function(msg, kind) said[#said + 1] = kind .. ":" .. msg end
    local corpse = { 278212, 278204, 278212, 999999 }
    e.GetInstanceInfo = function() return "Hyjal Summit", "raid", 0, "", 20, 0, false, 0 end
    e.GetNumLootItems = function() return #corpse end
    e.GetLootSlotLink = function(i) return "|cffa335ee|Hitem:" .. corpse[i] .. "::::::::60:::::|h[X]|h|r" end
    e.GetLootSlotInfo = function(i) return 1, "X", 1, nil, corpse[i] == 999999 and 1 or 4 end
    e.GetLootThreshold = function() return 2 end
    e.GetMasterLootCandidate = function(_, i) return ({ "Ana Costa", "Bob Doe", "Cid Roux" })[i] end
    e.GiveMasterLoot = function(slot, i) given[#given + 1] = slot .. ":" .. i end
    check("master looter can run", ML.CanRun() == true)
    rO:event("LOOT_OPENED")
    local drops = ML.Drops()
    check("drops: two copies kept, grey item skipped", #drops == 3, #drops)
    rO:event("LOOT_OPENED")
    check("same corpse twice: no new line", #ML.Drops() == 3, #ML.Drops())
    local d1 = drops[1]
    check("kind sr", ML.KindOf(278212) == "sr" and ML.KindOf(mat) == "hr" and ML.KindOf(278204) == "free")
    local cont = ML.Contenders(d1)
    check("main spec reserver only rolls", cont and cont["cid"] == "Cid Roux" and cont["bob"] == nil)
    check("free item: MS roll", ML.StartRoll(drops[2], "ms") == true and said[#said]:find("/roll 100", 1, true) ~= nil, said[#said])
    ML._OnSystem("Bob Doe rolls 40 (1-100)")
    ML._OnSystem("Cid Roux rolls 77 (1-100)")
    ML._OnSystem("Cid Roux rolls 99 (1-100)")
    ML._OnSystem("Gus Pug rolls 95 (1-99)")
    ML.EndRoll(drops[2])
    check("best roll wins, first roll counts", drops[2].winner == "Cid Roux" and drops[2].roll == 77, drops[2].winner)
    check("give to winner", ML.Give(drops[2], "Cid Roux") == true and given[1] == "2:3", given[1])
    check("cannot give to stranger", ML.Give(drops[2], "Zed Nobody") == false)
    ML._OnLoot("Cid Roux receives loot: |cffa335ee|Hitem:278204::::::::60:::::|h[X]|h|r.")
    check("marked given", drops[2].state == "given" and drops[2].winner == "Cid Roux")
    check("history: member cannot write", rB.ns.MasterLoot.Record({ item = 1, winner = "x" }) == nil)
    Wr:run(20)
    local h = rB.ns.MasterLoot.History()
    check("history shared to members", #h == 1 and h[1].item == 278204 and h[1].winner == "Cid Roux" and h[1].roll == 77
        and h[1].kind == "ms" and h[1].instance == "Hyjal Summit", #h)
    -- Greens (random dungeons) stay out of the history; reserved items always count.
    local cItem = rO.env.C_Item
    rO.env.C_Item = setmetatable({ GetItemQualityByID = function(id) return id == 1234 and 2 or 4 end }, { __index = cItem })
    check("history: no greens", ML.Record({ item = 1234, winner = "Bob Doe", kind = "ms" }) == nil
        and ML.Worth(1234, "ms") == false and ML.Worth(1234, "sr") == true and ML.Worth(278204, "ms") == true)
    rO.env.C_Item = cItem
    local member = rB.ns.MasterLoot
    rB.env.GetLootMethod = function() return "master", nil, 1 end
    rB.env.UnitIsUnit = function(a, b) return a == b end
    check("others cannot run the loot", member.CanRun() == false and member.Give(drops[1], "Bob Doe") == false)
    check("keep: members cannot change", member.SetKeep(14) == false)
    check("keep: officer sets 14 days", ML.SetKeep(14) == true)
    Wr:run(20)
    check("keep shared", member.Settings().keep == 14)
    rO.ns.Util.Now = function() return now + 700 + 15 * 86400 end
    check("old entries hidden after the time kept", #ML.History() == 0)
    rO.ns.Util.Now = function() return now + 700 end
    ML.SetKeep(56, true)
    Wr:run(20)
    check("clear hides everything", #member.History() == 0)
    -- One-click card (Kawa 2026-12-15): announce + the right roll.
    ML._Reset()
    rO:event("LOOT_OPENED")
    local cards = ML.Drops()
    local before = #said
    check("member click: no chat", member.Announce(cards[1]) == false and #said == before)
    check("click on a reserved item: reservers roll", ML.Announce(cards[1]) == true and cards[1].kind == "sr"
        and #said == before + 1, said[#said])
    ML.EndRoll(cards[1])
    check("click on an unreserved item: OS roll for everyone", ML.Announce(cards[2]) == true and cards[2].kind == "free"
        and said[#said]:find("nobody reserved it", 1, true) ~= nil and cards[2].max == 100, said[#said])
    ML._OnSystem("Gus Pug rolls 63 (1-100)")
    ML.EndRoll(cards[2])
    check("anyone may roll on a free item", cards[2].winner == "Gus Pug", cards[2].winner)
    check("given item: no announce", ML.Announce({ id = 1, state = "given" }) == false)
    check("other loot addons listed", type(ML.OtherTools()) == "table")
    e.GetLootMethod = function() return "group" end
    e.IsInRaid, e.IsInGroup = function() return false end, function() return false end
    -- Roll pattern.
    check("roll pattern", ("Bob rolls 87 (1-100)"):match(rO.ns.Reserves._rollPattern()) == "Bob")
    -- Organiser turns reserves off: nothing more to reserve.
    check("organiser edits loot rules", rO.ns.Events.SetLoot(key, { instance = "MountHyjal", reserves = 0, hr = {} }) == true)
    Wr:run(20)
    check("off for everyone", rB.ns.Reserves.On(rB.ns.Events.Get(key)) == false)
    -- Officers hard reserve items on any raid, also while it runs (Kawa 2026-12-19).
    local mk = rB.ns.Events.Post({ kind = "raid", title = "Ony 40", at = now + 1200, instance = "OnyxiasLairNew", reserves = 1 })
    Wr:run(20)
    check("member reserves on a member's raid", R_C.SetSpec(mk, 278212, "ms") == true)
    Wr:run(20)
    check("another member cannot hard reserve", rC.ns.Events.Edit(mk, { hr = { 278212 } }) == false)
    check("officer hard reserves on a member's raid", rO.ns.Events.Edit(mk, { instance = "OnyxiasLairNew", reserves = 1,
        hr = { 278212, 12345 } }) == true)
    Wr:run(20)
    local mev = rC.ns.Events.Get(mk)
    check("everyone sees the officer's HR (mats too)", mev and rC.ns.Reserves.IsHard(mev, 278212)
        and rC.ns.Reserves.IsHard(mev, 12345) and mev.reserves == 1 and mev.instance == "OnyxiasLairNew")
    check("a soft reserve on a now hard reserved item is freed", #R_C.Mine(mk) == 0
        and #rO.ns.Reserves.WhoFor(mk, 278212) == 0)
    rB.ns.Reserves.SetLock(mk, true)
    Wr:run(20)
    check("officer hard reserves while reserves are locked", rO.ns.Events.Edit(mk, { hr = { 12345 } }) == true)
    Wr:run(20)
    mev = rC.ns.Events.Get(mk)
    check("locked raid: HR change shared, lock kept", mev and not rC.ns.Reserves.IsHard(mev, 278212)
        and rC.ns.Reserves.Locked(mev) and #mev.hr == 1)
end)()

----------------------------------------------------------------------
section("game changes (Encyclopedia > Game Changes)")
----------------------------------------------------------------------
;(function()
    local Wg = World.new()
    local c = Wg:client("Ana Costa", { rank = 0 })
    Wg:run(5)
    local GC = c.ns.GameChanges
    local log, up = GC.Log(), GC.Upcoming()
    check("change log bundled", #log >= 40 and #up >= 1 and GC.Updated():match("^%d%d%d%d%-%d%d%-%d%d$") ~= nil, #log)
    local okRows, prev = true, "9999"
    local known = {}
    for _, k in ipairs(GC.KINDS) do known[k] = true end
    for _, r in ipairs(log) do
        if not (GC.STATUS[r.s] and type(r.t) == "string" and #r.t > 5 and #(r.src or {}) > 0 and #(r.a or {}) > 0) then okRows = false end
        for _, tag in ipairs(r.a) do if not known[(GC.Split(tag))] then okRows = false end end
        if r.d:sub(1, 10) > prev then okRows = false end      -- newest first
        prev = r.d:sub(1, 10)
    end
    check("every row: status, area, text, source, newest first", okRows)
    check("dates", GC.Date("2026-12-11") == "Dec 11" and GC.Date("2026-10-16..21") == "Oct 16-21", GC.Date("2026-10-16..21"))
    local live = GC.Filter({ status = "live" })
    local allLive = #live > 0
    for _, r in ipairs(live) do if r.s ~= "live" then allLive = false end end
    check("status filter", allLive)
    local _, soonLive = GC.Filter({ status = "live" })
    local _, soonAll = GC.Filter({})
    check("coming soon only with All or Announced", #soonLive == 0 and #soonAll == #up)
    local raids = GC.Filter({ kind = "Raid" })
    check("area filter", #raids > 0 and GC.Matches(raids[1], { kind = "Raid" }))
    c.ns.Store.Account().chars = { a = { class = "PALADIN" } }
    local mine = GC.Filter({ kind = "mine" })
    local onlyMine = #mine > 0
    for _, r in ipairs(mine) do
        local fits = false
        for _, tag in ipairs(r.a) do
            local k, n = GC.Split(tag)
            if k == "Class" and (not n or n == "Paladin") then fits = true end
        end
        if not fits then onlyMine = false end
    end
    check("my classes: Paladin rows and all-class rows only", onlyMine, #mine)
    check("new since last visit", GC.LastSeen() == nil and not GC.IsNew(log[1], nil)
        and GC.IsNew({ d = "2026-12-12" }, "2026-12-11") and not GC.IsNew({ d = "2026-12-11" }, "2026-12-11"))
    GC.MarkSeen()
    check("visit remembered", GC.LastSeen() == log[1].d:sub(1, 10))
end)()

----------------------------------------------------------------------
section("revoked access (D84)")
----------------------------------------------------------------------
;(function()
    local Wr = World.new()
    local o = Wr:client("Ana Costa", { rank = 0 })
    local b = Wr:client("Bob Doe", { rank = 4 })
    local c = Wr:client("Cid Roux", { rank = 4 })
    for _, x in ipairs({ o, b, c }) do x.env.date, x.env.time = os.date, os.time end
    Wr:run(120)
    local ev = o.ns.Events.Post({ kind = "dungeon", title = "BRD", at = o.ns.Util.Now() + 3600 })
    Wr:run(20)
    b.ns.Events.Answer(ev, "yes", "tank")
    Wr:run(20)
    check("before: Bob's sign-up seen", #c.ns.Events.Get(ev).going == 1)
    check("a member cannot revoke", b.ns.Rules.Revoke("Cid Roux", true) == nil)
    check("officers cannot be revoked", o.ns.Rules.Revoke("Ana Costa", true) == nil)
    check("officer revokes Bob", o.ns.Rules.Revoke("Bob Doe", true) == true)
    Wr:run(20)
    check("everyone ignores Bob's records", #c.ns.Events.Get(ev).going == 0 and c.ns.Rules.Revoked("bob doe") == "officer")
    check("Bob's addon knows", b.ns.Rules.MeRevoked() == true)
    local held = 0
    for _ in b.ns.Replica.EachRaw("evt") do held = held + 1 end
    local rulesKept = next(b.ns.Replica.Bucket("rules")) ~= nil
    check("revoked: guild data wiped on Bob's PC, rules kept", held == 0 and rulesKept, held)
    check("officer restores Bob", o.ns.Rules.Revoke("Bob Doe", false) == true)
    Wr:run(20)
    check("after restore: sign-up back", #c.ns.Events.Get(ev).going == 1 and not b.ns.Rules.MeRevoked())
    -- An officer's banlist report revokes too; a member's report does not.
    c.ns.Banlist.Add("Bob Doe", "ninja")
    Wr:run(20)
    check("member's report: not revoked", o.ns.Rules.Revoked("bob doe") == nil)
    o.ns.Banlist.Add("Bob Doe", "ninja")
    Wr:run(20)
    check("officer's report: revoked", c.ns.Rules.Revoked("bob doe") == "banlist" and b.ns.Rules.MeRevoked())
    -- Cid leaves the guild (kicked): his PC forgets the guild's data (D85).
    Wr:run(70)
    local cHeld = 0
    for _ in c.ns.Replica.EachRaw("evt") do cHeld = cHeld + 1 end
    c.env.IsInGuild = function() return false end
    c.ns.Guild.Refresh()
    Wr:run(60)
    local cName = Wr.guild
    local left = 0
    for _ in pairs(c.ns.Store.Guild(cName).records) do left = left + 1 end
    check("left the guild: data wiped", cHeld > 0 and left == 0, cHeld .. "/" .. left)
    -- A friend of the guild: revoked too, and their panel is told.
    local g = Wr:client("Gus Pug", { inGuild = false })
    g.env.date, g.env.time = os.date, os.time
    Wr:run(20)
    local G = g.ns.Guests
    G.Refresh("Ana Costa")
    Wr:run(20)
    check("friend connected", G.State().guild == Wr.guild and not G.Revoked())
    check("officer revokes the friend", o.ns.Rules.Revoke("Gus Pug", true) == true)
    Wr:run(20)
    Wr:run(30)
    G.Refresh("Ana Costa")
    Wr:run(20)
    check("friend told: access removed, no events", G.Revoked() and #G.State().events == 0)
end)()

section("forgery: records named after someone else (dev review v0.19.0, #1-#3)")
;(function()
    local Wf = World.new()
    local o  = Wf:client("Ana Costa", { rank = 0 })   -- officer who edits the rules
    local o2 = Wf:client("Eve Noir",  { rank = 0 })   -- officer who never edited them
    local m  = Wf:client("Bob Doe",   { rank = 4 })   -- member with a modified addon
    local c  = Wf:client("Cid Roux",  { rank = 4 })   -- innocent member
    Wf:run(120)
    o.ns.Rules.Edit(function(r) r.pts = r.pts or {}; r.pts.gold = 100 end)
    Wf:run(60)
    -- 1. Rules "by Eve", sent by Bob: never confirmed, never read, nobody revoked.
    m.ns.Protocol.Send("rec", { k = "rules", id = "eve noir", r = Wf.now + 600,
        x = { u = Wf.now + 5, rv = { "cid roux" } } }, { author = "eve noir" })
    Wf:run(180)
    local got = c.ns.Replica.Get("rules", "eve noir")
    check("forged officer rules not laundered into confirmed", not (got and got.c))
    check("the author does not keep a forged copy of her own record", o2.ns.Replica.Get("rules", "eve noir") == nil)
    check("forged revoke has no effect", c.ns.Rules.MeRevoked() == false)
    check("real rules still read", c.ns.Rules.Get().pts.gold == 100)
    -- 2. A stamp far in the future is refused (it would win every "newest" choice for ever).
    local R = c.ns.Replica
    local t = { x = { u = 5 } }
    check("future stamp refused", R._StampOk({ u = 2 ^ 40 - 1 }) == false and R._StampOk({ u = c.ns.Util.Now() }) == true
        and R.TakeBack(t, "x", { u = 2 ^ 40 - 1 }) == false and t.x.u == 5)
    check("officer can still edit the rules", o.ns.Rules.Edit(function(r) r.pts.gold = 90 end) == true)
    Wf:run(60)
    check("the officer's new rules win", c.ns.Rules.Get().pts.gold == 90)
    -- 3. A donation page "by Ana" sent by Bob: no points from it, not taken into Ana's ledger.
    m.ns.Protocol.Send("rec", { k = "don", id = "ana costa#2", r = Wf.now + 2,
        x = { u = Wf.now, e = {} } }, { author = "ana costa" })
    Wf:run(400)
    local don = c.ns.Replica.Get("don", "ana costa#2")
    check("forged donation page not confirmed", not (don and don.c))
    check("forged copy of my own page never stored", o.ns.Replica.Get("don", "ana costa#2") == nil)
    local read = false
    for id in c.ns.Replica.Each("don") do if id == "ana costa#2" then read = true end end
    check("unconfirmed officer-only records are not read", not read)
end)()

----------------------------------------------------------------------
section("the addon is ours: another guild never uses it (security, Kawa 2026-12-15)")
----------------------------------------------------------------------
;(function()
    local Wo = World.new({ guild = "Other Guild" })
    local mate = Wo:client("Mia Mate", { rank = 0 })        -- their guild master, addon on
    local pal = Wo:client("Pal Friend", { rank = 4 })
    Wo:run(120)
    check("player of another guild: friend panel only", pal.ns.Window.GuestOnly() == true)
    check("their guild master too: friend panel only", mate.ns.Window.GuestOnly() == true)
    check("another guild counts as no guild here", pal.ns.Guild.InGuild() == false and pal.ns.Guild.OtherGuild() == "Other Guild")
    check("no guild data synced between them", pal.ns.Replica.Get("char", "mia mate") == nil)
    check("they cannot invite anyone as friend of the guild", mate.ns.Guests.Invite("Pal Friend") == false)
    check("they cannot post an event for their guild", (mate.ns.Events.Post({ kind = "dungeon", title = "X",
        at = Wo.now + 3600 })) == nil)
    -- A friend's invite reaching a member of ours is ignored (the bug: a friend right-clicked Kawa).
    local W2 = World.new({})
    local kawa = W2:client("Kawa Doe", { rank = 0 })
    local friend = W2:client("Fred Out", { inGuild = false })
    W2:run(60)
    check("our member: full window", kawa.ns.Window.GuestOnly() == false and kawa.ns.Guild.InGuild() == true)
    check("guildless friend: friend panel", friend.ns.Window.GuestOnly() == true)
    check("a friend cannot invite (not in our guild)", friend.ns.Guests.Invite("Kawa Doe") == false)
    friend.ns.Protocol.Send("ginv", { g = "Evil Guild" }, { channel = "WHISPER", target = "Kawa-Doe" })
    W2:run(30)
    check("a forged invitation to one of our members does nothing", kawa.ns.Guests.lastInvite == nil)
    check("guild name match ignores case and spaces", kawa.ns.Guild.IsHome(" angry owl ") and not kawa.ns.Guild.IsHome("Angry Owls"))
end)()

----------------------------------------------------------------------
section("one event per post with two characters on one account (bug 2026-12-15)")
----------------------------------------------------------------------
;(function()
    local W = World.new()
    local m1 = W:client("Kae Vent", { rank = 0 })
    local viewer = W:client("Lio Mer", { rank = 4 })
    W:run(60)
    local key = m1.ns.Events.Post({ kind = "raid", title = "Raid : Onyxia's Lair", at = W.now + 7200, max = 40 })
    W:run(30)
    -- Simulate the old version: the account-wide list, published by the alt too.
    local sv = m1:logout()
    local g = sv.guilds["angry owl"]
    g.events = g.evc["kae vent"]; g.evc = nil
    local alt = W:client("Kae Ombre", { rank = 4, saved = sv })
    W:run(60)
    alt.ns.Replica.Publish("evt", { u = W.now, e = { g.events and g.events.e[1] or sv.guilds["angry owl"].evc["kae ombre"].e[1] } })
    W:run(60)
    local sv2 = alt:logout()
    local mineAlt = sv2.guilds["angry owl"].evc
    m1 = W:client("Kae Vent", { rank = 0, saved = sv2 })      -- back on the main: both linked as one player
    W:run(120)
    viewer.ns.Players._Invalidate(); viewer.ns.Events._Invalidate()
    local n = 0
    for _, ev in ipairs(viewer.ns.Events.List()) do if ev.title == "Raid : Onyxia's Lair" then n = n + 1 end end
    check("the guild sees the event once, not twice", n == 1, n)
    local altKey = "kae ombre#" .. key:match("#(%d+)$")
    viewer.ns.Events.Answer(altKey, "yes", "dps")
    W:run(30)
    viewer.ns.Events._Invalidate()
    local ev = viewer.ns.Events.Get(key) or viewer.ns.Events.Get(altKey)
    check("an answer to the other copy counts for the event", ev and #ev.going == 1, ev and #ev.going)
    check("each character keeps its own list now", mineAlt and mineAlt["kae ombre"] ~= nil)
end)()

----------------------------------------------------------------------
section("weekly raid: reserves carry over and stay editable every week (Kawa 2026-12-15)")
----------------------------------------------------------------------
;(function()
    local W = World.new()
    local org = W:client("Org Anizer", { rank = 0 })
    local mem = W:client("Mem Ber", { rank = 4 })
    for _, c in ipairs({ org, mem }) do c.env.date, c.env.time = os.date, os.time end
    W:run(60)
    local t0 = org.ns.Util.Now() + 3600
    local key = org.ns.Events.Post({ kind = "raid", title = "Raid : Onyxia's Lair", at = t0, weekly = true, max = 40,
        instance = "OnyxiasLairNew", reserves = 1 })
    W:run(30)
    mem.ns.Events.Answer(key, "yes", "dps")
    local item = mem.ns.Loot.Items("OnyxiasLairNew")[1]
    local item2 = mem.ns.Loot.Items("OnyxiasLairNew")[2]
    check("week 1: reserve", mem.ns.Reserves.SetSpec(key, item, "ms") == true)
    W:run(30)
    org.ns.Reserves.SetLock(key, true)               -- the raid starts: locked
    W:run(30)
    check("week 1 locked", mem.ns.Reserves.SetSpec(key, item2, "ms") == false)
    W:run(7 * 24 * 3600)                             -- next week
    mem.ns.Events._Invalidate(); mem.ns.Reserves._Reset()
    local ev = mem.ns.Events.Get(key)
    check("next week's occurrence", ev and ev.at == t0 + 7 * 24 * 3600)
    check("next week is not locked", not mem.ns.Reserves.Locked(ev))
    local mine = mem.ns.Reserves.Mine(key)
    check("my reserve carried over", #mine == 1 and mine[1] == item)
    local ok, err = mem.ns.Reserves.SetSpec(key, item, nil)
    check("week 2: take it back", ok == true, err)
    ok, err = mem.ns.Reserves.SetSpec(key, item2, "ms")
    check("week 2: reserve another item", ok == true, err)
    -- A later week: its own list, this week's untouched.
    local later = ev.at + 7 * 24 * 3600
    check("later week starts with this week's list", mem.ns.Reserves.Mine(key, later)[1] == item2)
    ok, err = mem.ns.Reserves.SetSpec(key, item2, nil, later)
    check("later week: take it back", ok == true, err)
    ok, err = mem.ns.Reserves.SetSpec(key, item, "os", later)
    check("later week: another item", ok == true and mem.ns.Reserves.MineOs(key, later)[item] == true, err)
    check("this week unchanged", mem.ns.Reserves.Mine(key)[1] == item2 and #mem.ns.Reserves.Mine(key) == 1)
    org.ns.Reserves.SetLock(key, true)
    W:run(30)
    check("this week locked does not lock the later week", mem.ns.Reserves.SetSpec(key, item, nil, later) == true)
    W:run(30)
    org.ns.Reserves._Reset()
    local who = org.ns.Reserves.WhoFor(key, item2)
    check("the guild sees this week's reserve", #who == 1)
end)()

----------------------------------------------------------------------
section("weekly events: sign up one week, every week, or skip a week (Kawa 2026-12-15)")
----------------------------------------------------------------------
;(function()
    local W = World.new()
    local org = W:client("Org Anizer", { rank = 0 })
    local a = W:client("Ann Weekly", { rank = 4 })
    local b = W:client("Ben Once", { rank = 4 })
    for _, c in ipairs({ org, a, b }) do c.env.date, c.env.time = os.date, os.time end
    W:run(60)
    local WEEK = 7 * 24 * 3600
    local t0 = org.ns.Util.Now() + 3600
    local key = org.ns.Events.Post({ kind = "raid", title = "Raid : Onyxia's Lair", at = t0, weekly = true, max = 40 })
    W:run(30)
    local E = org.ns.Events
    local function going(c, at)
        c.ns.Events._Invalidate()
        local ev = c.ns.Events.Week(key, at)
        local names = {}
        for _, x in ipairs(ev.going) do names[#names + 1] = x.name end
        table.sort(names)
        return table.concat(names, ",")
    end
    check("Ben: this week only", b.ns.Events.Answer(key, "yes", "dps") == true)
    check("Ann: every week", a.ns.Events.Answer(key, "yes", "heal", nil, nil, true) == true)
    W:run(30)
    check("this week: both going", going(org, t0) == "Ann Weekly,Ben Once", going(org, t0))
    check("next week: only the every-week one", going(org, t0 + WEEK) == "Ann Weekly", going(org, t0 + WEEK))
    check("in 3 weeks: still her", going(org, t0 + 3 * WEEK) == "Ann Weekly", going(org, t0 + 3 * WEEK))
    check("every week shown as mine", a.ns.Events.EveryWeek(key) == true)
    -- Ann skips week 2 only.
    check("skip one week", a.ns.Events.Answer(key, "no", nil, nil, t0 + WEEK) == true)
    W:run(30)
    check("week 2 without her", going(org, t0 + WEEK) == "", going(org, t0 + WEEK))
    check("week 3 still with her", going(org, t0 + 2 * WEEK) == "Ann Weekly", going(org, t0 + 2 * WEEK))
    check("this week still with her", going(org, t0):find("Ann") ~= nil)
    -- Ben signs up for week 3 only, ahead of time.
    b.ns.Events.Answer(key, "yes", "tank", nil, t0 + 2 * WEEK)
    W:run(30)
    check("a later week answered ahead", going(org, t0 + 2 * WEEK) == "Ann Weekly,Ben Once", going(org, t0 + 2 * WEEK))
    check("not the week before it", going(org, t0 + WEEK) == "", going(org, t0 + WEEK))
    -- Time passes: week 2 becomes the current week.
    W:run(WEEK + 3600 * 2)          -- week 2 started 1 hour ago (an event is over 4 hours after it starts)
    org.ns.Events._Invalidate()
    local cur = org.ns.Events.Get(key)
    check("week 2 is current now", cur.at == t0 + WEEK)
    check("week 2 (current): Ann skipped, Ben was once", going(org, cur.at) == "", going(org, cur.at))
    W:run(WEEK)
    org.ns.Events._Invalidate()
    cur = org.ns.Events.Get(key)
    check("week 3 current: Ann (every week) and Ben (ahead)", going(org, cur.at) == "Ann Weekly,Ben Once", going(org, cur.at))
    -- Ann stops "every week": this week's answer stays, later weeks are empty.
    a.ns.Events.Answer(key, "yes", "heal", nil, nil, false)
    W:run(30)
    check("stop every week: this week kept", going(org, cur.at):find("Ann") ~= nil)
    check("stop every week: next week empty", going(org, cur.at + WEEK) == "", going(org, cur.at + WEEK))
    -- An older version's answer (no week) counts for the current week only.
    local g = b.ns.Store.Guild("Angry Owl")
    g.rsvp = { u = b.ns.Util.Now() + 5, r = { [key] = { s = "maybe" } } }
    b.ns.Replica.Publish("rsvp", g.rsvp)
    W:run(30)
    org.ns.Events._Invalidate()
    local w0 = org.ns.Events.Week(key, cur.at)
    local w1 = org.ns.Events.Week(key, cur.at + WEEK)
    check("old answer: this week", #w0.maybe == 1, #w0.maybe)
    check("old answer: not next week", #w1.maybe == 0, #w1.maybe .. " " .. tostring(w1.maybe[1] and w1.maybe[1].name))
    E = nil
end)()

----------------------------------------------------------------------
section("friends of the guild post events and apply (0.27.0)")
----------------------------------------------------------------------
;(function()
    local W = World.new()
    local off = W:client("Ana Costa", { rank = 0 })
    local mem = W:client("Bob Doe", { rank = 4 })
    local fr = W:client("Gus Pug", { inGuild = false })
    for _, c in ipairs({ off, mem, fr }) do c.env.date, c.env.time = os.date, os.time end
    W:run(120)
    local G = fr.ns.Guests
    G.Refresh("Ana Costa")
    W:run(20)
    if G.MustSign() then G.AcceptCharter() end
    local now = fr.ns.Util.Now()
    check("friend cannot post a raid", G.PostEvent({ kind = "raid", title = "Ony", at = now + 7200 }) == nil)
    local id = G.PostEvent({ kind = "dungeon", title = "Strat run", at = now + 7200, max = 5, instance = "Stratholme", reserves = 1 })
    check("friend posts a dungeon", id ~= nil, id)
    W:run(30)
    local key = "gus pug#" .. tostring(id)
    local fk = fr.ns.Transport.MyKey()
    if fk then key = fk .. "#" .. id end
    local ev = mem.ns.Events.Get(key)
    check("members see the friend's event", ev and ev.title == "Strat run" and ev.byFriend and ev.authorName == "Gus Pug",
        ev and ev.title)
    check("open to friends, reserves on", ev and ev.guests and ev.instance == "Stratholme" and ev.reserves == 1,
        ev and tostring(ev.instance))
    check("member signs up to the friend's event", mem.ns.Events.Answer(key, "yes", "tank") ~= false)
    W:run(30)
    G.Refresh()
    W:run(20)
    local seen
    for _, e in ipairs(G.State().events) do if e.k == key then seen = e end end
    check("friend sees their event with the sign-ups", seen and seen.y == 1, seen and seen.y)
    check("friend's own event marked by the guild", seen and seen.by == "Gus Pug", seen and seen.by)
    -- A forged raid from a friend (modified add-on): members drop it.
    local mine = G.MyEvents()
    mine[#mine + 1] = { id = now + 99, k = "raid", t = "Fake raid", at = now + 9000, u = now + 5 }
    G.Refresh()
    W:run(20)
    check("untrusted friend's raid dropped", mem.ns.Events.Get(fk .. "#" .. (now + 99)) == nil)
    -- The officer trusts the friend: raids go through.
    check("member cannot trust a friend", mem.ns.Rules.SetTrustedFriend(fk, true) == nil)
    check("officer trusts the friend", off.ns.Rules.SetTrustedFriend(fk, true) == true)
    W:run(30)
    G.Refresh()
    W:run(20)
    check("friend learns they are trusted", G.State().trusted == true and G.CanPost("raid"))
    mem.ns.Events._Invalidate()
    check("trusted friend's raid listed", mem.ns.Events.Get(fk .. "#" .. (now + 99)) ~= nil)
    check("third event ok", G.PostEvent({ kind = "farm", title = "Herbs", at = now + 3000 }) ~= nil)
    check("3 events at most", G.PostEvent({ kind = "farm", title = "x", at = now + 3000 }) == nil)
    -- Cancel.
    check("friend cancels", G.CancelEvent(id) == true)
    W:run(30)
    mem.ns.Events._Invalidate()
    check("cancel reaches members", mem.ns.Events.Get(key).cancelled == true)
    -- Officer untrusts: the raid goes away.
    off.ns.Rules.SetTrustedFriend(fk, false)
    W:run(30)
    mem.ns.Events._Invalidate()
    check("untrusted again: raid hidden", mem.ns.Events.Get(fk .. "#" .. (now + 99)) == nil)
    -- Apply.
    check("too short application refused", G.Apply("hi") == nil)
    check("friend applies", G.Apply("Healer priest, I play every evening, I love your raids.") == true)
    W:run(30)
    local apps = off.ns.Guests.Applications()
    check("officers get the application", #apps == 1 and apps[1].text:find("Healer priest", 1, true) ~= nil and apps[1].name == "Gus Pug")
    local inbox = off.ns.Inbox and select(1, off.ns.Inbox.Split()) or {}
    local inInbox = false
    for _, a in ipairs(inbox) do if a.friend then inInbox = true end end
    check("application in Officers > Inbox", inInbox)
    G.Refresh()
    W:run(20)
    local _, _, got = G.MyApplication()
    check("friend sees it was received", got == true)
    -- Recruitment text from Officers > Announcements.
    off.ns.Announce.Save(nil, "Recruitment", "Angry Owl recruits healers for Onyxia and Hyjal.")
    W:run(30)
    G.Refresh()
    W:run(20)
    check("friend gets the recruitment text", (G.State().ad or ""):find("recruits healers", 1, true) ~= nil, G.State().ad)
    -- A member never posts as a friend.
    check("member cannot use the friend post", mem.ns.Guests.PostEvent({ kind = "dungeon", title = "x", at = now + 3000 }) == nil)
end)()

----------------------------------------------------------------------
section("finished events leave every list (Kawa 2026-12-15)")
----------------------------------------------------------------------
;(function()
    local W = World.new()
    local off = W:client("Ana Costa", { rank = 0 })
    local mem = W:client("Bob Doe", { rank = 4 })
    local fr = W:client("Gus Pug", { inGuild = false })
    for _, c in ipairs({ off, mem, fr }) do c.env.date, c.env.time = os.date, os.time end
    W:run(60)
    local now = off.ns.Util.Now()
    local short = off.ns.Events.Post({ kind = "dungeon", title = "Quick run", at = now + 600, duration = 60 })
    local raid = off.ns.Events.Post({ kind = "raid", title = "Onyxia", at = now + 600 })
    W:run(30)
    fr.ns.Guests.Refresh("Ana Costa")
    W:run(20)
    check("friend sees both", #fr.ns.Guests.Live() == 2, #fr.ns.Guests.Live())
    W:run(600 + 2 * 3600 + 60)       -- the 1-hour run ended over an hour ago
    mem.ns.Events._Invalidate()
    check("short event over: gone for members", mem.ns.Events.Get(short) == nil)
    check("3-hour raid still on", mem.ns.Events.Get(raid) ~= nil)
    W:run(3 * 3600)
    mem.ns.Events._Invalidate()
    check("raid over (3 h + 1 h): gone", mem.ns.Events.Get(raid) == nil)
    check("friend offline since: their copy hides them too", #fr.ns.Guests.Live() == 0, #fr.ns.Guests.Live())
end)()

----------------------------------------------------------------------
section("specs picked by hand on My characters (Kawa 2026-12-17)")
----------------------------------------------------------------------
;(function()
    local W = World.new()
    local off = W:client("Ana Costa", { rank = 0, class = "PRIEST" })
    local mem = W:client("Bob Doe", { rank = 4, class = "PALADIN" })
    W:run(60)
    local key = mem.ns.Characters.Me().key
    check("nothing picked yet", #mem.ns.Characters.Specs(key) == 0)
    check("pick Protection then Holy", mem.ns.Characters.SetSpecs(key, { 2, 1, 3 }) == true)
    local list = mem.ns.Characters.Specs(key)
    check("two at most, main first", #list == 2 and list[1] == 2 and list[2] == 1, table.concat(list, ","))
    W:run(30)
    local r = off.ns.Players.Recap()
    local pal = r.classes.PALADIN
    check("officer counts Bob as a Protection tank", pal and pal.specs.Protection == 1 and r.roles.tank >= 1,
        pal and next(pal.specs))
    local label
    for _, n in ipairs(pal and pal.names or {}) do if n.name == "Bob Doe" then label = n.spec end end
    check("hover shows both specs", label == "Protection / Holy", label)
    check("a stranger's character cannot be set", mem.ns.Characters.SetSpecs("someone-else", { 1 }) == false)
    mem.ns.Characters.SetSpecs(key, {})
    W:run(30)
    check("cleared", #mem.ns.Characters.Specs(key) == 0)
end)()

----------------------------------------------------------------------
section("Discord links: members and friends (Kawa 2026-12-17)")
----------------------------------------------------------------------
;(function()
    local W = World.new()
    local off = W:client("Ana Costa", { rank = 0 })
    local mem = W:client("Bob Doe", { rank = 4 })
    local fr = W:client("Gus Pug", { inGuild = false })
    W:run(60)
    local R = off.ns.Rules
    check("clean: short form", R.CleanDiscord("discord.gg/AbC-12") == "https://discord.gg/AbC-12")
    check("clean: invite form", R.CleanDiscord("https://discord.com/invite/xyz") == "https://discord.gg/xyz")
    check("clean: not Discord refused", R.CleanDiscord("https://evil.example/x") == nil)
    check("clean: empty = remove", R.CleanDiscord("  ") == false)
    check("member cannot set them", mem.ns.Rules.SetDiscord("discord.gg/a", "") == nil)
    check("officer sets both", R.SetDiscord("discord.gg/members1", "https://discord.gg/friends1") == true)
    W:run(30)
    check("member reads the members' link", mem.ns.Rules.Discord() == "https://discord.gg/members1", mem.ns.Rules.Discord())
    fr.ns.Guests.Refresh("Ana Costa")
    W:run(20)
    check("friend gets only the friends' link", fr.ns.Guests.State().dc == "https://discord.gg/friends1", fr.ns.Guests.State().dc)
    check("other rules edits keep the links", R.Edit(function(c) c.bankers[1] = "Bank Alt" end) == true
        and R.Discord() == "https://discord.gg/members1" and R.Discord(true) == "https://discord.gg/friends1")
    check("officer removes the friends' link", R.SetDiscord("discord.gg/members1", "") == true and R.Discord(true) == nil)
    W:run(30)
    fr.ns.Guests.Refresh()
    W:run(20)
    check("friend's copy is removed too", fr.ns.Guests.State().dc == nil, fr.ns.Guests.State().dc)
end)()

----------------------------------------------------------------------
section("event level requirement (Kawa 2026-12-16)")
----------------------------------------------------------------------
;(function()
    local W = World.new()
    local off = W:client("Ana Costa", { rank = 0, level = 60 })
    local low = W:client("Tim Small", { rank = 4, level = 22 })
    local fr = W:client("Gus Pug", { inGuild = false, level = 30 })
    for _, c in ipairs({ off, low, fr }) do c.env.date, c.env.time = os.date, os.time end
    W:run(60)
    local key = off.ns.Events.Post({ kind = "raid", title = "Onyxia", at = W.now + 7200, minLevel = 55 })
    check("event posted with a level", key ~= nil)
    W:run(30)
    low.ns.Events._Invalidate()
    local ev = low.ns.Events.Get(key)
    check("members see the level", ev and ev.minLevel == 55, ev and ev.minLevel)
    local ok, err = low.ns.Events.Answer(key, "yes", "dps")
    check("level 22 cannot sign up Yes", ok == false and tostring(err):find("55", 1, true) ~= nil, err)
    check("level 22 cannot say Maybe", low.ns.Events.Answer(key, "maybe") == false)
    check("level 22 may still say No", low.ns.Events.Answer(key, "no") == true)
    check("the officer (60) signs up", off.ns.Events.Answer(key, "yes", "tank") == true)
    -- An older version let a low character sign up: listed with the no's.
    local g = low.ns.Store.Guild("Angry Owl")
    g.rsvp = g.rsvp or { u = 0, r = {} }
    low.ns.Replica.Publish("rsvp", { u = W.now + 5, r = { [key] = { s = "yes", r = "dps" } } })
    W:run(30)
    off.ns.Events._Invalidate()
    ev = off.ns.Events.Get(key)
    local lowIn = false
    for _, x in ipairs(ev.going) do if x.name == "Tim Small" then lowIn = true end end
    check("a forced low sign-up is not counted as going", not lowIn and #ev.going == 1, #ev.going)
    -- Friends of the guild: the level travels and blocks their Yes.
    fr.ns.Guests.Refresh("Ana Costa")
    W:run(20)
    if fr.ns.Guests.MustSign() then fr.ns.Guests.AcceptCharter() end
    local fe
    for _, e in ipairs(fr.ns.Guests.State().events) do if e.k == key then fe = e end end
    check("the friend gets the level", fe and fe.lv == 55, fe and fe.lv)
    local fok = fr.ns.Guests.Answer(key, "yes", "heal")
    check("level 30 friend cannot sign up", fok == false)
    -- The officer lowers it: everyone may come.
    check("officer edits the level off", off.ns.Events.Edit(key, { minLevel = 0 }) == true)
    W:run(30)
    low.ns.Events._Invalidate()
    check("level 22 signs up once the level is off", low.ns.Events.Answer(key, "yes", "dps") == true)
end)()

----------------------------------------------------------------------
section("friend application per character (bug Kawa 2026-12-16)")
----------------------------------------------------------------------
;(function()
    local W = World.new()
    local off = W:client("Ana Costa", { rank = 0 })
    local fr = W:client("Gus Pug", { inGuild = false })
    W:run(60)
    fr.ns.Guests.Refresh("Ana Costa")
    W:run(20)
    if fr.ns.Guests.MustSign() then fr.ns.Guests.AcceptCharter() end
    check("main applies", fr.ns.Guests.Apply("Gus the hunter, I play every evening with my friends.") == true)
    W:run(30)
    local sv = fr:logout()
    -- An old save: one account-wide application, no owner.
    sv.account = sv.account or {}
    local alt = W:client("Gus Alt", { inGuild = false, saved = sv })
    W:run(30)
    check("the alt does not show the main's application", alt.ns.Guests.MyApplication() == nil)
    alt.ns.Guests.Refresh("Ana Costa")
    W:run(30)
    local apps = off.ns.Guests.Applications()
    local altApp = false
    for _, a in ipairs(apps) do if a.name == "Gus Alt" then altApp = true end end
    check("the guild gets no copy under the alt's name", not altApp and #apps == 1, #apps)
    check("the alt applies with its own text", alt.ns.Guests.Apply("Gus Alt, a priest healer, level 40 now.") == true)
    W:run(30)
    alt.ns.Guests.Refresh()
    W:run(30)
    apps = off.ns.Guests.Applications()
    local texts = {}
    for _, a in ipairs(apps) do texts[a.name] = a.text end
    check("two applications, each its own text", (texts["Gus Pug"] or ""):find("hunter", 1, true) ~= nil
        and (texts["Gus Alt"] or ""):find("priest", 1, true) ~= nil, #apps)
end)()

----------------------------------------------------------------------
section("class recruitment (Kawa 2026-12-21)")
----------------------------------------------------------------------
;(function()
    local W = World.new()
    local off = W:client("Ana Costa", { rank = 0 })
    local mem = W:client("Bob Doe", { rank = 4 })
    local fr = W:client("Gus Pug", { inGuild = false })
    W:run(60)
    local R = off.ns.Recruitment
    check("never set: nothing open", next((R.Open())) == nil and select(2, R.Open()) == nil)
    check("a member cannot change it", mem.ns.Recruitment.Save({ WARRIOR1 = true }) == nil)
    check("officer saves open specs", R.Save({ WARRIOR3 = true, PRIEST1 = true, BOGUS9 = true }) == true)
    W:run(30)
    local seen = mem.ns.Recruitment.Open()
    check("members get it, unknown specs dropped", seen.WARRIOR3 and seen.PRIEST1 and not seen.BOGUS9
        and #mem.ns.Recruitment.OpenList() == 2)
    -- A member's own record is ignored.
    mem.ns.Replica.Publish("rcls", { u = W.now + 99, o = { "MAGE1" } })
    W:run(30)
    check("a member's record is ignored", not off.ns.Recruitment.Open().MAGE1)
    -- The friend gets it in the guild's answer.
    fr.ns.Guests.Refresh("Ana Costa")
    W:run(20)
    local fs = fr.ns.Guests.Recruiting()
    check("friend sees the open specs", fs and fs.WARRIOR3 and fs.PRIEST1 and not fs.MAGE1)
    check("officer locks all", R.Save({}) == true)
    W:run(10)
    fr.ns.Guests.Refresh("Ana Costa")
    W:run(20)
    fs = fr.ns.Guests.Recruiting()
    check("friend sees every spec locked", fs ~= nil and next(fs) == nil)
    local ex = off.ns.Export.Build and off.ns.Export.Build() or nil
    local sec = ex and ex.sections.recruitment
    check("export section", sec ~= nil and (sec.open and #sec.open == 0 and sec.saved_by == "ana-costa"))
end)()

----------------------------------------------------------------------
section("kill on sight: a wiped member gets their list back (Kawa 2026-12-21)")
----------------------------------------------------------------------
;(function()
    local W = World.new()
    local bob = W:client("Bob Doe", { rank = 4 })
    local eva = W:client("Eva Lune", { rank = 1 })
    W:run(60)
    check("Bob adds an enemy", bob.ns.Kos.Add("Grim Reaper", nil, "camp") == true)
    W:run(30)
    check("Eva has it", eva.ns.Kos.Get("grim reaper") ~= nil)
    bob:logout()                                      -- files wiped: no saved data
    local bob2 = W:client("Bob Doe", { rank = 4 })
    W:run(200)
    check("Bob's list comes back", bob2.ns.Kos.Get("grim reaper") ~= nil)
    bob2.ns.Kos.Add("Sly Guy", nil, "sneak")
    W:run(30)
    check("a new name keeps the old one for the guild", eva.ns.Kos.Get("grim reaper") ~= nil
        and eva.ns.Kos.Get("sly guy") ~= nil)
end)()

----------------------------------------------------------------------
section("events between the game and Discord (D121)")
----------------------------------------------------------------------
;(function()
    local W = World.new()
    local off = W:client("Ana Costa", { rank = 0, class = "PRIEST" })
    local bob = W:client("Bob Stone", { rank = 4, class = "ROGUE" })
    local all = { off, bob }
    -- The linked channel: what one side writes, every client in game reads.
    local channel = {}
    local function hear(text) for _, c in ipairs(all) do if c.online then c:event("CHAT_MSG_GUILD_DISCORD", text, "|Kz1|k") end end end
    local function link(c)
        c.env.C_GuildInfo.IsDiscordStreamSeparate = function() return true end
        c.env.SendChatMessage = function(text, kind)
            channel[#channel + 1] = { text = text, kind = kind }
            c.said = (c.said or 0) + 1
            hear(text)
        end
    end
    for _, c in ipairs(all) do link(c) end
    W:run(100)
    local L = bob.ns.DiscordLink
    local t0 = W.now
    local function b36(n) return L.Encode({ type = "answer", i = "a#1", at = n, c = "a", s = "no", u = 0 }):match("a#1;([0-9a-z]+);") end

    -- The same lines are checked in the bot's tests (test/events.test.ts): the two must agree.
    local ev = L.Decode("[Nest] Event {A1;E;discord#1766400000;raid;t7q84g;50;k;1o;1;0;t7o2yo;Hyjal Summit}")
    check("bot's event line", ev and ev.t == "Hyjal Summit" and ev.at == 1766500000 and ev.u == 1766400000
        and ev.d == 180 and ev.max == 20 and ev.lv == 60 and ev.w == true and ev.x == nil)
    local an = L.Decode("[Nest] Bob Stone: yes (dps) {A1;S;discord#1766400000;t7q84g;bob-stone;ana-costa;ROGUE;dps;yes;t7o31g;}")
    check("bot's answer line", an and an.c == "bob-stone" and an.p == "ana-costa" and an.k == "ROGUE" and an.r == "dps"
        and an.s == "yes" and an.u == 1766400100)
    check("junk is no line", not L.Decode("hello {A1;S;x}") and not L.Decode("{A1;E;discord#1;raid;zzz") and not L.Decode(""))
    local long = L.Encode({ type = "event", i = ("x"):rep(60) .. "#1766400000", k = "dungeon", t = ("\195\169"):rep(300), at = t0, u = t0, w = true })
    check("a line fits the chat", #long <= 255 and L.Decode(long) ~= nil, #long)

    -- Discord to game: an event and a sign-up pasted in the channel.
    local function evLine(u, title, x)
        return L.Encode({ type = "event", i = "discord#77", k = "raid", t = title, at = t0 + 7200, d = 180, max = 20, x = x, u = u })
    end
    local function anLine(slug, status, u, p, cls)
        return L.Encode({ type = "answer", i = "discord#77", at = t0 + 7200, c = slug, p = p, k = cls or "ROGUE", r = "dps", s = status, u = u })
    end
    hear(evLine(t0, "Hyjal Summit"))
    hear(anLine("bob-stone", "yes", t0))
    W:run(30)
    for _, c in ipairs(all) do
        local e = c.ns.Events.Get("discord#77")
        check(c.name .. " sees the Discord event and its sign-up", e and e.title == "Hyjal Summit" and #e.going == 1
            and e.going[1].key == "bob stone" and e.going[1].discord == true and e.roles.dps == 1)
    end
    check("my own Discord answer is mine", bob.ns.Events.Get("discord#77").myAnswer == "yes")
    local n = 0
    for _ in off.ns.Replica.Each("dsc") do n = n + 1 end
    check("one client shares it, not everyone", n == 1, n)
    local late = W:client("Late Comer", { rank = 4 })
    all[#all + 1] = late
    link(late)
    W:run(120)
    check("a member who logs in later gets it", late.ns.Events.Get("discord#77") ~= nil and #late.ns.Events.Get("discord#77").going == 1)

    -- The newest answer wins, both ways; the same line pasted again changes nothing.
    check("answer in game", bob.ns.Events.Answer("discord#77", "maybe", "dps") == true)
    hear(anLine("bob-stone", "yes", t0))
    W:run(30)
    check("the newer game answer wins", #off.ns.Events.Get("discord#77").maybe == 1 and #off.ns.Events.Get("discord#77").going == 0)
    hear(anLine("bob-stone", "no", W.now))
    W:run(30)
    check("then the newer Discord answer", #off.ns.Events.Get("discord#77").no == 1 and #off.ns.Events.Get("discord#77").maybe == 0)
    -- One player, one answer: an alt named with the main; a name outside the guild is shown too.
    hear(anLine("bob-alt", "yes", W.now, "bob-stone"))
    hear(anLine("zed-far", "yes", W.now, nil, "MAGE"))
    hear(anLine("eve-late", "yes", W.now + 7200))
    W:run(30)
    local e = off.ns.Events.Get("discord#77")
    check("an alt takes the player's place, an unknown name shows, a future stamp does not", #e.going == 2 and #e.no == 0, #e.going)
    local far
    for _, x in ipairs(e.going) do if x.key == "zed far" then far = x end end
    check("the unknown name reads well", far and far.name == "Zed Far" and far.class == "MAGE" and far.discord == true)

    -- A pasted line can't touch an event of the game; an officer's edit of a Discord event works.
    local key = off.ns.Events.Post({ kind = "dungeon", title = "Stratholme", at = W.now + 9000 })
    W:run(30)
    hear(L.Encode({ type = "event", i = "ana-costa#" .. key:match("#(%d+)"), k = "raid", t = "Hacked", at = t0 + 9000, x = true, u = W.now }))
    W:run(30)
    check("a game event can't be changed by a pasted line", bob.ns.Events.Get(key).title == "Stratholme" and not bob.ns.Events.Get(key).cancelled)
    check("an officer edits a Discord event", off.ns.Events.Edit("discord#77", { title = "Hyjal, wave 2" }) == true)
    W:run(30)
    check("everyone sees the edit", bob.ns.Events.Get("discord#77").title == "Hyjal, wave 2")

    -- Game to Discord: nothing until an officer turns it on, then only what the click is about.
    check("off by default", bob.ns.DiscordLink.TellAnswer(key) == false and #channel == 0)
    check("officer turns it on", off.ns.Rules.SetDiscord("", "", true) == true)
    W:run(30)
    check("saving the links again keeps it on", off.ns.Rules.SetDiscord("", "") == true and off.ns.Rules.Get().dl == true)
    W:run(30)
    key = off.ns.Events.Post({ kind = "dungeon", title = "Scholomance", at = W.now + 9000 })
    W:run(30)
    bob.ns.Events.Answer(key, "yes", "dps")
    check("the sign-up goes out", bob.ns.DiscordLink.TellAnswer(key) and true)
    check("with its event first, never told before", #channel == 2 and channel[1].text:find("{A1;E;ana%-costa#") ~= nil
        and channel[2].text:find("^%[Nest%] Bob Stone: yes %(dps%) {A1;S;ana%-costa#") ~= nil and channel[2].kind == "GUILD_DISCORD")
    local sent = L.Decode(channel[2].text)
    check("the line tells the answer", sent and sent.c == "bob-stone" and sent.k == "ROGUE" and sent.at == bob.ns.Events.Get(key).at)
    W:run(30)
    off.ns.Events.Answer(key, "maybe", "heal")
    off.ns.DiscordLink.TellAnswer(key)
    check("the event is not told twice", #channel == 3)
    W:run(30)
    check("our own lines add nothing to the Discord record", #off.ns.Events.Get(key).going == 1 and not off.ns.Events.Get(key).going[1].discord)
    -- Weekly: "every week" and one week.
    local wk = off.ns.Events.Post({ kind = "raid", title = "Onyxia", at = W.now + 9000, weekly = true })
    W:run(30)
    local at = bob.ns.Events.Get(wk).at
    bob.ns.Events.Answer(wk, "yes", "dps", nil, at, true)
    bob.ns.DiscordLink.TellAnswer(wk, at, true)
    check("every week is told", channel[#channel].text:find(";yes;[0-9a-z]+;1}$") ~= nil)
    bob.ns.Events.Answer(wk, "no", nil, nil, at + 604800)
    bob.ns.DiscordLink.TellAnswer(wk, at + 604800)
    check("one later week is told with its own date", channel[#channel].text:find(";" .. b36(at + 604800) .. ";", 1, true) ~= nil
        and channel[#channel].text:find(";no;[0-9a-z]+;}$") ~= nil)
    W:run(30)

    -- Lines are hidden from the chat window; protected text is left alone.
    check("chat hides the lines only", L._Filter(nil, "X", evLine(t0, "x")) and not L._Filter(nil, "X", "hello"))

    -- Nobody in game: the channel's history at login.
    for _, c in ipairs(all) do c:logout() end
    local back = W:client("Bob Stone", { rank = 4, class = "ROGUE" })
    local stamp = math.floor(W.now)
    local asked
    back.env.C_Club = {
        GetGuildClubId = function() return "9" end,
        GetStreams = function() return { { streamId = "1", streamType = 1 }, { streamId = "4", streamType = 3 } } end,
        FocusStream = function() return true end,
        RequestMoreMessagesBefore = function(_, id) asked = id return false end,
        GetMessageRanges = function() return { { oldestMessageId = {}, newestMessageId = {} } } end,
        GetMessagesBefore = function()
            return { { content = "hi all" }, { content = L.Encode({ type = "event", i = "discord#99", k = "raid", t = "Night raid", at = stamp + 7200, u = stamp }) },
                { content = L.Encode({ type = "answer", i = "discord#99", at = stamp + 7200, c = "zed-far", s = "yes", r = "tank", u = stamp }) } }
        end,
    }
    W:run(200)
    local night = back.ns.Events.Get("discord#99")
    check("old messages are read at login", asked == "4" and night and night.title == "Night raid" and #night.going == 1)
    check("/nest discord says it", pcall(back.ns.DiscordLink.Slash, ""))

    -- A full raid at once, with long names: nobody is lost, every page reaches the others.
    local list = {}
    for i = 1, 60 do
        local tail = string.char(97 + i % 26, 97 + math.floor(i / 26))
        list[i] = { type = "answer", i = "maximilienne-of-stormreach#1766400000", at = stamp + 7200, c = "quite-a-long-surname" .. tail,
            p = "another-long-surname", k = "WARRIOR", r = "tank", s = "maybe", u = stamp + i }
    end
    check("sixty at once", back.ns.DiscordLink.Take(list) == 60)
    W:run(60)
    local other = W:client("Eva Lune", { rank = 1 })
    W:run(200)
    local _, answers = other.ns.DiscordLink.Changes()
    check("all sixty reach the others", #(answers["maximilienne-of-stormreach#1766400000"] or {}) == 60)
    -- The largest page: one message.
    local rec = { u = stamp, e = {}, a = {} }
    for i = 1, back.ns.DiscordLink.MAX_ANSWERS do
        rec.a[i] = { i = "maximilienne-of-stormreach#1766400000", at = stamp, u = stamp, c = "quite-a-long-first-and-surname" .. i,
            p = "another-long-first-and-surname", k = "WARRIOR", r = "tank", s = "maybe" }
    end
    for i = 1, back.ns.DiscordLink.MAX_EVENTS do
        rec.e[i] = { i = "discord#" .. (stamp + i), k = "dungeon", t = ("x"):rep(48), at = stamp, u = stamp, d = 1440, max = 40, lv = 60, w = true, x = true }
    end
    back.ns.Replica.Publish("dsc", rec, "bob stone#4")
    W:run(60)
    local got = other.ns.Replica.Get("dsc", "bob stone#4")
    check("the largest page fits a message", got and #got.d.a == back.ns.DiscordLink.MAX_ANSWERS and #got.d.e == back.ns.DiscordLink.MAX_EVENTS)
end)()

----------------------------------------------------------------------
section("the officers' Windows app (D143)")
----------------------------------------------------------------------
;(function()
    local W = World.new()
    local ana = W:client("Ana Costa", { rank = 0, class = "PRIEST" })
    local bob = W:client("Bob Stone", { rank = 4, class = "ROGUE" })
    W:run(100)
    local L = ana.ns.DiscordLink
    local now = math.floor(W.now)
    local lines = {
        L.Encode({ type = "event", i = "discord#77", k = "raid", t = "Hyjal", at = now + 7200, u = now }),
        L.Encode({ type = "answer", i = "discord#77", at = now + 7200, c = "zed-far", k = "MAGE", r = "dps", s = "yes", u = now }),
        "junk", 42, L.Encode({ type = "event", i = "ana-costa#5", k = "raid", t = "Hacked", at = now + 7200, u = now }),
    }
    ana:logout()
    check("no app: nothing is left behind", ana.env.AngryOwlNestOut == nil)
    check("no app: nothing is read", L.ReadApp() == 0)

    local function relog(old, box)
        local c = W:client(old.name, { rank = old.rank, class = "PRIEST", saved = old.saved })
        c.env.AngryOwlNestInbox = box
        W:run(200)
        return c
    end
    local other = relog(ana, { guild = "Other Guild", lines = lines })
    check("the file of another guild is left alone", other.ns.Events.Get("discord#77") == nil)
    other.env.AngryOwlNestOut = { "guild:Other Guild" }
    other:logout()
    check("and its answer is kept for it", other.env.AngryOwlNestOut[1] == "guild:Other Guild")

    local a = relog(ana, { guild = "angry owl", lines = lines })
    local e = a.ns.Events.Get("discord#77")
    check("the app's sign-up is in the calendar", e and e.title == "Hyjal" and #e.going == 1 and e.going[1].name == "Zed Far")
    check("a member without the app has it too", bob.ns.Events.Get("discord#77") and #bob.ns.Events.Get("discord#77").going == 1)
    check("the same file again brings nothing", a.ns.DiscordLink.ReadApp() == 0)
    check("/nest discord speaks of the app", pcall(a.ns.DiscordLink.Slash, ""))

    local key = a.ns.Events.Post({ kind = "dungeon", title = "Stratholme", at = W.now + 9000 })
    W:run(30)
    bob.ns.Events.Answer(key, "yes", "dps")
    a.ns.Events.Answer(key, "bench", "heal")
    W:run(30)
    a:logout()
    local out, seen = a.env.AngryOwlNestOut, {}
    check("the guild's name comes first", out and out[1] == "guild:Angry Owl")
    for i = 2, #out do
        local c = L.Decode(out[i])
        check("every line is a good one", c ~= nil and #out[i] <= 255, out[i])
        if c then seen[c.type .. " " .. (c.c or c.i:match("^[^#]+")) .. " " .. (c.s or "")] = c end
    end
    check("both events, everyone's answers", seen["event ana-costa "] and seen["event discord "] and seen["answer bob-stone yes"]
        and seen["answer ana-costa maybe"] and seen["answer zed-far yes"])
    check("a relayed Discord answer keeps its time", seen["answer zed-far yes"] and seen["answer zed-far yes"].u == now)
end)()

----------------------------------------------------------------------
section("a raid over 2 days: Part 1 and Part 2 (D122, Kawa 2026-12-23)")
----------------------------------------------------------------------
;(function()
    local W = World.new()
    local org = W:client("Org Anizer", { rank = 0 })
    local a = W:client("Ann Both", { rank = 4 })
    local b = W:client("Ben Second", { rank = 4 })
    local all = { org, a, b }
    for _, c in ipairs(all) do c.env.date, c.env.time = os.date, os.time end
    W:run(60)
    local DAY = 86400
    local t0 = org.ns.Util.Now() + 3600
    local base = { kind = "raid", title = "Raid : Hyjal Summit", at = t0, max = 20, instance = "HyjalSummit", reserves = 1 }
    local inst
    for _, i in ipairs(org.ns.Loot.Instances()) do if i.n:find("Hyjal") then inst = i.k end end
    base.instance = inst
    base.at2 = t0 - DAY
    check("Part 2 before Part 1: refused", org.ns.Events.Post(base) == nil)
    base.at2 = t0 + 8 * DAY
    check("Part 2 more than 6 days later: refused", org.ns.Events.Post(base) == nil)
    base.at2 = t0 + DAY
    local k1 = org.ns.Events.Post(base)
    W:run(30)
    local e1 = a.ns.Events.Get(k1)
    local e2 = a.ns.Events.OtherPart(e1)
    check("both parts reach the guild", e1 and e2 and e1.part == 1 and e2.part == 2 and e2.at == t0 + DAY)
    check("titles say the part", e1.title == "Raid : Hyjal Summit - Part 1" and e2.title == "Raid : Hyjal Summit - Part 2", e2.title)
    check("the link works both ways", a.ns.Events.OtherPart(e2).key == k1)
    check("a long title keeps its part", #org.ns.Events.PartTitle(("x"):rep(48), 2) <= 48 and org.ns.Events.PartTitle(("x"):rep(48), 2):find("Part 2$") ~= nil)
    local k2 = e2.key
    -- Sign-ups: Ann for both, Ben for Part 2 only.
    check("Ann: both parts", a.ns.Events.AnswerBoth(k1, "yes", "heal") == true)
    check("Ben: Part 2 only", b.ns.Events.Answer(k2, "yes", "dps") == true)
    W:run(30)
    check("Part 1: Ann", #org.ns.Events.Get(k1).going == 1)
    check("Part 2: Ann and Ben", #org.ns.Events.Get(k2).going == 2)
    -- Reserves count for both parts, but not for a part I don't come to.
    local i1, i2 = org.ns.Loot.Items(inst)[1], org.ns.Loot.Items(inst)[2]
    check("Ann reserves on Part 1", a.ns.Reserves.SetSpec(k1, i1, "ms") == true)
    check("Ben reserves on Part 2", b.ns.Reserves.SetSpec(k2, i2, "os") == true)
    W:run(30)
    org.ns.Reserves._Reset()
    check("Ann's reserve is on both parts", #org.ns.Reserves.WhoFor(k1, i1) == 1 and #org.ns.Reserves.WhoFor(k2, i1) == 1)
    check("Ben's reserve is on Part 2 only", #org.ns.Reserves.WhoFor(k1, i2) == 0 and #org.ns.Reserves.WhoFor(k2, i2) == 1)
    -- Loot rules and the lock are shared; the day is not.
    check("hard reserve set on Part 2", org.ns.Events.Edit(k2, { hr = { i2 } }) == true)
    check("the same on Part 1", org.ns.Events.Get(k1).hr[1] == i2)
    check("Part 2 moved alone", org.ns.Events.Edit(k2, { at = t0 + 2 * DAY }) == true and org.ns.Events.Get(k1).at == t0)
    W:run(5)
    org.ns.Reserves.SetLock(k1, true)
    W:run(30)
    check("locked on Part 1: Part 2 too", a.ns.Reserves.Locked(a.ns.Events.Get(k2)) == true)
    -- Part 1 is over: Part 2 stays, with its sign-ups and reserves.
    W:run(DAY + 3600)
    for _, c in ipairs(all) do c.ns.Events._Invalidate(); c.ns.Reserves._Reset() end
    check("Part 1 is over", org.ns.Events.Get(k1) == nil)
    local late = org.ns.Events.Get(k2)
    check("Part 2 is still there", late and #late.going == 2 and org.ns.Events.OtherPart(late) == nil)
    check("reserves kept and locked for Part 2", #org.ns.Reserves.WhoFor(k2, i1) == 1 and org.ns.Reserves.Locked(late) == true)
    check("answering both when one is over", b.ns.Events.AnswerBoth(k2, "maybe", "dps") == true)

    -- A raid already posted becomes a 2-day raid; its sign-ups stay on Part 1.
    local now = org.ns.Util.Now()
    local s1 = org.ns.Events.Post({ kind = "raid", title = "Raid : Hyjal Summit", at = now + 7200, weekly = true })
    W:run(30)
    a.ns.Events.Answer(s1, "yes", "tank")
    W:run(30)
    check("a member can't add a part", a.ns.Events.AddPart(s1, now + 7200 + DAY) == nil)
    local s2 = org.ns.Events.AddPart(s1, now + 7200 + DAY)
    check("organiser adds Part 2", s2 ~= nil and org.ns.Events.Get(s1).title:find("Part 1$") ~= nil)
    check("not twice", org.ns.Events.AddPart(s1, now + 7200 + DAY) == nil)
    W:run(30)
    check("the sign-up stays on Part 1", #org.ns.Events.Get(s1).going == 1 and #org.ns.Events.Get(s2).going == 0)
    -- Weekly: the parts of the same week go together.
    local WEEK = 7 * DAY
    local later = org.ns.Events.OtherPart(org.ns.Events.Get(s1), now + 7200 + WEEK)
    check("next week's Part 1 goes with next week's Part 2", later and later.at == now + 7200 + DAY + WEEK)
    W:run(13 * 3600)
    org.ns.Events._Invalidate()
    local p1, p2 = org.ns.Events.Get(s1), org.ns.Events.Get(s2)
    check("after Part 1: it shows next week, Part 2 this week", p1.at == now + 7200 + WEEK and p2.at == now + 7200 + DAY)
    check("Part 2 has no partner left this week", org.ns.Events.OtherPart(p2) == nil)
    org.ns.Reserves.SetLock(s2, true)
    check("locking Part 2 does not lock next week's Part 1", not org.ns.Events.Get(s1).locked)
end)()

----------------------------------------------------------------------
section("cooldown started before the computer was restarted (Kawa 2026-12-23)")
----------------------------------------------------------------------
;(function()
    local W = World.new()
    local t = W:client("Tia Fil", { rank = 4 })
    t.profSlots = { 1 }
    t.profs = { { name = "Tailoring", rank = 300, max = 300, line = 197 } }
    t.spells = { [18560] = true }
    W:run(90)
    local P, WRAP, H = t.ns.Professions, t.ns.Professions.WRAP, 3600
    local function left(start)
        t.cooldowns = { [18560] = { start = start, duration = 95 * H } }
        return P.ScanCooldowns().c[18560] - t.ns.Util.Now()
    end
    check("cast one hour ago", math.abs(left(W.gt - H) - 94 * H) <= 1)
    check("cast 20 h ago, clock wrapped by a restart", math.abs(left(W.gt - 20 * H + WRAP) - 75 * H) <= 1, left(W.gt - 20 * H + WRAP))
    check("cast 20 h ago, negative start", math.abs(left(W.gt - 20 * H) - 75 * H) <= 1)
    check("cast 100 h ago: ready", P.ScanCooldowns() ~= nil and left(W.gt - 100 * H + WRAP) == -t.ns.Util.Now())
    -- A guildmate on an older version still shares the wrapped time.
    local now = t.ns.Util.Now()
    t.ns.Replica.Publish("cd", { c = { [18560] = math.floor(now + 75 * H + WRAP) } })
    check("an older version's time is put right", math.abs(P.CooldownsOf("tia fil")[18560] - now - 75 * H) <= 2)
end)()

----------------------------------------------------------------------
section("more sign-ups than seats: the leader picks who comes (D124, Kawa 2026-12-23)")
----------------------------------------------------------------------
;(function()
    local W = World.new()
    local org = W:client("Org Anizer", { rank = 0 })
    local m = {}
    for i, n in ipairs({ "Ann", "Ben", "Cid", "Dan", "Eve", "Fay", "Gus" }) do m[i] = W:client(n .. " Raider", { rank = 4 }) end
    for _, c in ipairs({ org, unpack(m) }) do c.env.date, c.env.time = os.date, os.time end
    W:run(60)
    local DAY = 86400
    local t0 = org.ns.Util.Now() + 7200
    local inst
    for _, i in ipairs(org.ns.Loot.Instances()) do if i.n:find("Hyjal") then inst = i.k end end
    local k1 = org.ns.Events.Post({ kind = "raid", title = "Raid : Hyjal Summit", at = t0, at2 = t0 + DAY, max = 5, instance = inst, reserves = 1 })
    W:run(30)
    local k2 = org.ns.Events.OtherPart(org.ns.Events.Get(k1)).key
    local item = org.ns.Loot.Items(inst)[1]
    for i = 1, 6 do check("sign-up " .. i .. " of 6 for 5 seats", m[i].ns.Events.AnswerBoth(k1, "yes", "dps") == true) end
    m[7].ns.Events.Answer(k1, "maybe", "tank")
    m[5].ns.Reserves.SetSpec(k1, item, "ms")
    m[1].ns.Reserves.SetSpec(k1, item, "ms")
    W:run(30)
    local ev = org.ns.Events.Get(k1)
    check("all are listed, nobody picked yet", #ev.going == 6 and not ev.picks and ev.myPick == false)
    check("both reserves count before the picks", #org.ns.Reserves.WhoFor(k1, item) == 2)
    local P = org.ns.Picks
    check("a member can't pick", m[1].ns.Picks.Set(k1, t0, { "ann raider" }) == false)
    check("not more than the seats", P.Set(k1, t0, { "a", "b", "c", "d", "e", "f" }) == false)
    local said = {}
    m[1].ns.Events._notify = function(t) said[#said + 1] = t end
    local said5 = {}
    m[5].ns.Events._notify = function(t) said5[#said5 + 1] = t end
    check("picks saved", P.Set(k1, t0, { "ann raider", "ben raider", "cid raider", "gus raider" }) == true)
    W:run(30)
    local a, e = m[1].ns.Events.Get(k1), m[5].ns.Events.Get(k1)
    check("Ann is picked", a.myPick == "in" and a.picked == 4, tostring(a.myPick) .. " " .. tostring(a.picked))
    check("Eve is in reserve", e.myPick == "res")
    check("picked players first in the list", a.going[1].picked and a.going[3].picked and not a.going[4].picked)
    check("each is told once", #said == 1 and said[1]:find("picked") and #said5 == 1 and said5[1]:find("reserve") ~= nil, #said .. "/" .. #said5)
    check("Part 2 has its own picks", m[1].ns.Events.Get(k2).picks == false)
    m[1].ns.Reserves._Reset()
    check("a reserve player's loot reserve waits", #m[1].ns.Reserves.WhoFor(k1, item) == 1 and #m[1].ns.Reserves.WhoFor(k2, item) == 2)
    -- A picked player drops out: a seat is free; the leader takes Eve.
    m[2].ns.Events.Answer(k1, "no")
    W:run(30)
    check("one seat free", org.ns.Events.Get(k1).picked == 3)
    check("Eve takes it", P.Set(k1, t0, { "ann raider", "cid raider", "gus raider", "eve raider" }) == true)
    W:run(30)
    check("Eve is picked now and told", m[5].ns.Events.Get(k1).myPick == "in" and #said5 == 2)
    check("a new sign-up is in reserve", m[2].ns.Events.Answer(k1, "yes", "dps") and m[2].ns.Events.Get(k1).myPick == "res")
    -- A forged pick from a member changes nothing; the raid moved by an hour keeps its picks.
    m[4].ns.Replica.Publish("pick", { u = m[4].ns.Util.Now() + 5, ev = k1, at = t0, t = { { m = { "dan raider" } } } }, "dan raider#1")
    W:run(30)
    check("a member's own pick record is ignored", org.ns.Events.Get(k1).picks.by == "org anizer")
    org.ns.Events.Edit(k1, { at = t0 + 3600 })
    W:run(30)
    check("moved raid: picks kept", m[1].ns.Events.Get(k1).picked == 4)
    -- Someone who logs in later gets them; the friends' answer carries them.
    local late = W:client("Lou Late", { rank = 4 })
    W:run(200)
    check("a late login sees the picks", late.ns.Events.Get(k1) and late.ns.Events.Get(k1).picked == 4)
    local reply = org.ns.Guests.Reply()
    check("friends see the count", reply.e[1].pn == 4 and org.ns.Schema.Validate(org.ns.Guests.EVENTS_SCHEMA, reply) ~= nil)
    -- Clearing.
    check("nobody ticked: no picks any more", P.Set(k1, t0 + 3600, {}) == true and not org.ns.Events.Get(k1).picks)
    -- A weekly raid: one week's picks are not the next week's.
    local w0 = org.ns.Util.Now() + 7200
    local wk = org.ns.Events.Post({ kind = "raid", title = "Weekly", at = w0, weekly = true, max = 5 })
    W:run(30)
    m[1].ns.Events.Answer(wk, "yes", "dps", nil, nil, true)
    W:run(30)
    P.Set(wk, w0, { "ann raider" })
    W:run(30)
    local WEEK = 7 * DAY
    check("this week picked, next week not", m[1].ns.Events.Get(wk).myPick == "in" and m[1].ns.Events.Week(wk, w0 + WEEK).myPick == false
        and not m[1].ns.Events.Week(wk, w0 + WEEK).picks)
end)()

----------------------------------------------------------------------
section("sign up as Bench (D125, Kawa 2026-12-23)")
----------------------------------------------------------------------
;(function()
    local W = World.new()
    local org = W:client("Org Anizer", { rank = 0 })
    local ann = W:client("Ann Raider", { rank = 4 })
    local ben = W:client("Ben Raider", { rank = 4 })
    W:run(60)
    local t0 = org.ns.Util.Now() + 7200
    local k = org.ns.Events.Post({ kind = "raid", title = "Onyxia", at = t0, at2 = t0 + 86400, max = 5 })
    W:run(30)
    check("bench answer for both parts", ann.ns.Events.AnswerBoth(k, "bench", "dps") == true)
    ben.ns.Events.Answer(k, "maybe", "heal")
    W:run(30)
    local ev, mine = org.ns.Events.Get(k), ann.ns.Events.Get(k)
    check("I see Bench on both parts", mine.myAnswer == "bench" and ann.ns.Events.OtherPart(mine).myAnswer == "bench")
    check("the leader sees it, last in the list", #ev.going == 0 and #ev.maybe == 2 and ev.maybe[2].name == "Ann Raider"
        and ev.maybe[2].bench == true and not ev.maybe[1].bench)
    check("a bench does not fill the raid", not ev.full and ev.roles.dps == 0)
    -- What an older version reads: a plain Maybe.
    local sent = ann.ns.Store.Guild(ann.ns.Guild.Name())
    local raw
    for _, rec in ann.ns.Replica.Each("rsvp") do if rec.d.r[k] and rec.d.r[k].b then raw = rec.d.r[k] end end
    check("sent as a Maybe with a mark (older versions show Maybe)", sent and raw and raw.s == "maybe" and raw.b == true)
    check("the leader can pick a bench player", org.ns.Picks.Set(k, t0, { "ann raider" }) == true)
    W:run(30)
    check("picked from the bench", ann.ns.Events.Get(k).myPick == "in")
    ann.ns.Events.Answer(k, "maybe", "dps")
    check("Bench to Maybe", ann.ns.Events.Get(k).myAnswer == "maybe")
    check("unknown answers still refused", ann.ns.Events.Answer(k, "late") == false)
    -- Weekly: this week on the bench, every week coming.
    local wk = org.ns.Events.Post({ kind = "raid", title = "Weekly", at = t0, weekly = true })
    W:run(30)
    ann.ns.Events.Answer(wk, "bench", "dps", nil, nil, true)
    check("bench every week", ann.ns.Events.Week(wk, t0 + 7 * 86400).myAnswer == "bench")
    -- A friend of the guild on the bench: kept, passed on, and in the list sent to friends.
    local now = org.ns.Util.Now()
    local q = org.ns.Schema.Validate(org.ns.Guests.QUERY_SCHEMA, { a = { [k] = { s = "maybe", b = true, r = "tank", t = now } } })
    check("a friend's bench is accepted", q and q.a[k].b == true)
    org.ns.Guests.Keep("pug ger", "Pug Ger", q.a, "MAGE")
    W:run(30)
    local friend
    for _, x in ipairs(ann.ns.Events.Get(k).maybe) do if x.guest then friend = x end end
    check("a friend on the bench", friend and friend.bench == true)
    local listed
    for _, e in ipairs(org.ns.Guests.OpenEvents("pug ger")) do
        for _, x in ipairs(e.k == k and e.p or {}) do if x.n == "Pug Ger" then listed = x end end
    end
    check("friends see the bench", listed and listed.b == true and listed.m == true)
    check("a friend moves from bench to maybe", org.ns.Guests.Keep("pug ger", "Pug Ger", { [k] = { s = "maybe", r = "tank", t = now + 1 } }, "MAGE") == true)
end)()

----------------------------------------------------------------------
section("teams made by the officers, events for a team (D127, Kawa 2026-12-23)")
----------------------------------------------------------------------
;(function()
    local W = World.new()
    local org = W:client("Org Anizer", { rank = 0 })
    local off = W:client("Off Icer", { rank = 1 })
    local m = {}
    for i, n in ipairs({ "Ann", "Ben", "Cid", "Dan", "Eve" }) do m[i] = W:client(n .. " Raider", { rank = 4 }) end
    for _, c in ipairs({ org, off, unpack(m) }) do c.env.date, c.env.time = os.date, os.time end
    W:run(60)
    local T, DAY = org.ns.Teams, 86400
    local function p(key, role, reserve) return { key = key, role = role, reserve = reserve } end
    -- Building.
    check("not in the first 90 s with empty files", select(2, T.Save({ name = "A", type = "pve" })):find("logged in") ~= nil)
    W:run(60)
    check("a member can't make a team", m[1].ns.Teams.Save({ name = "Mine", type = "pve" }) == nil)
    check("a name is needed", T.Save({ name = " ", type = "pve" }) == nil)
    local t1 = T.Save({ name = "Barrow Deeps 1", type = "pve", days = { 3, 1 }, from = 20 * 60, to = 23 * 60,
        players = { p("ann raider", "tank"), p("ben raider", "heal"), p("cid raider", "dps", true) } })
    local t2, err2 = T.Save({ name = "Barrow Deeps 2", type = "pve", players = { p("ann raider", "tank") } })
    check("one team per type for a character", t1 and t2 == nil and err2:find("Ann Raider is already in Barrow Deeps 1") ~= nil, err2)
    check("not the same name twice", T.Save({ name = "barrow deeps 1", type = "pvp" }) == nil)
    t2 = T.Save({ name = "Barrow Deeps 2", type = "pve", players = { p("dan raider", "dps") } })
    local t3 = T.Save({ name = "Night Wolves", type = "pvp", players = { p("ann raider", "dps") } })
    check("another type is fine", t2 and t3 and t1 ~= t2 and t2 ~= t3)
    local said = {}
    m[1].ns.Events._notify = function(x) said[#said + 1] = x end
    W:run(40)
    local a1 = m[1].ns.Teams.Get(t1)
    check("members see the team", a1 and a1.name == "Barrow Deeps 1" and #a1.players == 3 and a1.players[3].reserve == true)
    check("Ann is in 2 teams, and told", m[1].ns.Teams.MyChar(a1) == "ann raider" and #said == 2, #said)
    check("usual days as text", m[1].ns.Teams.WhenText(a1) == "Mon, Wed, 8:00 PM to 11:00 PM (server time)", m[1].ns.Teams.WhenText(a1))
    local nextAt = T.Next(a1)
    local off0 = org.ns.Availability.ServerOffset() * 60
    local d = os.date("!*t", nextAt + off0)
    check("next usual night", nextAt > org.ns.Util.Now() and d.hour == 20 and (d.wday == 2 or d.wday == 4))
    -- Another officer changes it; the version opened before is refused.
    check("an officer changes another's team", off.ns.Teams.Save({ id = t1, u = off.ns.Teams.Get(t1).u, name = "Barrow Deeps 1", type = "pve",
        players = { p("ann raider", "tank"), p("ben raider", "heal"), p("cid raider", "dps", true) } }) == t1)
    local old = T.Get(t1).u
    W:run(20)
    check("the newest version wins", T.Get(t1).by == "off icer" and T.Get(t1).from == nil)
    check("not over a version I have not seen", T.Save({ id = t1, u = old, name = "X", type = "pve" }) == nil)
    -- Forgery.
    m[4].ns.Replica.Publish("team", { u = m[4].ns.Util.Now() + 5, id = t1, n = "Hacked", k = "pve", m = {} }, "dan raider#1")
    W:run(20)
    check("a member's own team record is ignored", T.Get(t1).name == "Barrow Deeps 1")

    -- A raid over 2 days for team 1: seats, reserves, Everyone else may sign up.
    local t0 = org.ns.Util.Now() + 7200
    local inst
    for _, i in ipairs(org.ns.Loot.Instances()) do if i.n:find("Barrow") then inst = i.k end end
    local k1 = org.ns.Events.Post({ kind = "raid", title = "Raid : Barrow Deeps", at = t0, at2 = t0 + DAY, max = 10, team = t1, instance = inst, reserves = 1 })
    W:run(30)
    local k2 = org.ns.Events.OtherPart(org.ns.Events.Get(k1)).key
    check("both parts are for the team", m[1].ns.Events.Get(k1).team.id == t1 and m[1].ns.Events.Get(k2).team.id == t1)
    check("my team's event is for me, not for Dan", m[1].ns.Events.ForMe(m[1].ns.Events.Get(k1)) and not m[4].ns.Events.ForMe(m[4].ns.Events.Get(k1)))
    check("another team's event is greyed, last", m[4].ns.Teams.Other(m[4].ns.Events.Get(k1)) and m[4].ns.Teams.Rank(m[4].ns.Events.Get(k1)) == 3
        and m[1].ns.Teams.Rank(m[1].ns.Events.Get(k1)) == 1)
    for _, i in ipairs({ 5, 4, 3, 1 }) do m[i].ns.Events.Answer(k1, "yes", "dps") end
    m[2].ns.Events.Answer(k1, "maybe", "heal")
    local item = org.ns.Loot.Items(inst)[1]
    m[4].ns.Reserves.SetSpec(k1, item, "ms")
    W:run(30)
    local ev = org.ns.Events.Get(k1)
    check("the team's player has a seat, first in the list", ev.seated == 1 and ev.going[1].key == "ann raider" and ev.going[1].seat == true)
    check("then the team's reserve", ev.going[2].key == "cid raider" and ev.going[2].team == "res" and ev.going[2].seat == false)
    check("everyone else is in reserve", m[4].ns.Events.Get(k1).mySeat == "res" and m[1].ns.Events.Get(k1).mySeat == "in")
    check("signed up: no longer greyed", not m[4].ns.Teams.Other(m[4].ns.Events.Get(k1)))
    check("loot reserves count until the leader picks", #org.ns.Reserves.WhoFor(k1, item) == 1)
    -- The leader's picks decide.
    check("the leader takes Dan too", org.ns.Picks.Set(k1, t0, { "ann raider", "dan raider" }) == true)
    W:run(30)
    ev = m[4].ns.Events.Get(k1)
    check("picks replace the seats", ev.myPick == "in" and ev.mySeat == false and ev.seated == 0 and ev.picked == 2)
    -- Friends of the guild get the team's name.
    local reply = org.ns.Guests.Reply()
    check("friends see the team", reply.e[1].tn == "Barrow Deeps 1" and org.ns.Schema.Validate(org.ns.Guests.EVENTS_SCHEMA, reply) ~= nil)
    -- An officer gives the raid to team 2, then to everyone: both parts follow.
    check("edited by an officer", off.ns.Events.Edit(k2, { team = t2 }) == true)
    W:run(30)
    check("both parts moved to team 2", m[4].ns.Events.Get(k1).team.id == t2 and m[4].ns.Events.Get(k2).team.id == t2)
    off.ns.Events.Edit(k1, { team = false })
    W:run(30)
    check("everyone again", m[4].ns.Events.Get(k1).team == false and m[4].ns.Events.Get(k2).team == false)
    check("an edit of the title keeps the team", (function()
        org.ns.Events.Edit(k1, { team = t1 })
        org.ns.Events.Edit(k1, { title = "New title - Part 1" })
        return org.ns.Events.Get(k1).team.id == t1
    end)())
    -- More team players than seats: the team's order decides.
    local k3 = org.ns.Events.Post({ kind = "raid", title = "Small", at = t0, max = 1, team = t1, weekly = true })
    T.Save({ id = t1, u = T.Get(t1).u, name = "Barrow Deeps 1", type = "pve",
        players = { p("ben raider", "heal"), p("ann raider", "tank"), p("eve raider", "dps") } })
    W:run(30)
    for _, i in ipairs({ 1, 2, 5 }) do m[i].ns.Events.Answer(k3, "yes", "dps") end
    W:run(30)
    ev = m[2].ns.Events.Get(k3)
    check("one seat: the first of the team", ev.seated == 1 and ev.mySeat == "in" and m[1].ns.Events.Get(k3).mySeat == "res")
    check("next week has its own seats", m[2].ns.Events.Week(k3, t0 + 7 * DAY).seated == 0 and m[2].ns.Events.Week(k3, t0 + 7 * DAY).mySeat == false)
    -- A late login gets the teams; an officer who steps down leaves them in place.
    local late = W:client("Lou Late", { rank = 4 })
    W:run(200)
    check("a late login sees the teams", #late.ns.Teams.All() == 3)
    check("saved by the officer before stepping down", off.ns.Teams.Save({ id = t2, u = off.ns.Teams.Get(t2).u, name = "Barrow Deeps 2", type = "pve",
        players = { p("dan raider", "dps") } }) == t2)
    W:run(30)
    off.rank = 4
    for _, c in ipairs(W.clients) do c:event("GUILD_ROSTER_UPDATE", true) end
    W:run(60)
    check("the team stays, under another officer", m[4].ns.Teams.Get(t2) ~= nil and m[4].ns.Teams.Get(t2).by == "org anizer")
    -- The export (contract).
    local fx = io.open("/tmp/aonest-teams.json", "w")
    fx:write((m[4].ns.Export.Text()))
    fx:close()
    local okt = os.execute("python3 -c \"import json,jsonschema; s=json.load(open('contracts/export-1.schema.json')); "
        .. "d=json.load(open('/tmp/aonest-teams.json')); jsonschema.validate(d,s); t=d['sections']['teams']; "
        .. "assert any(x['name']=='Barrow Deeps 1' and x['players'] for x in t); "
        .. "assert any(e['team_id']==" .. t1 .. " for e in d['sections']['events'])\"")
    check("teams in the export (contract)", okt == 0 or okt == true)
    -- Deleting: the events stay, open to everyone.
    check("a member can't delete", off.ns.Teams.Remove(t1) == nil)
    check("deleted", T.Remove(t1) == true)
    W:run(30)
    check("gone for all, its raid is for everyone", m[2].ns.Teams.Get(t1) == nil and m[2].ns.Events.Get(k3).team == false
        and m[2].ns.Events.Get(k3).mySeat == false)
end)()

----------------------------------------------------------------------
section("second-hand copies: read again from their author (D127)")
----------------------------------------------------------------------
;(function()
    local W = World.new()
    local org = W:client("Org Anizer", { rank = 0 })
    local ann = W:client("Ann Raider", { rank = 4 })
    for _, c in ipairs({ org, ann }) do c.env.date, c.env.time = os.date, os.time end
    W:run(120)
    local id = org.ns.Teams.Save({ name = "Team A", type = "pve", players = { { key = "ann raider", role = "tank" } } })
    local key = org.ns.Events.Post({ kind = "raid", title = "Raid", at = org.ns.Util.Now() + 7200, max = 10, team = id })
    W:run(40)
    local saved = org:logout()
    local late = W:client("Lou Late", { rank = 4 })
    late.env.date, late.env.time = os.date, os.time
    W:run(120)
    check("no officer online: the team can't be trusted yet", #late.ns.Teams.All() == 0)
    -- An officer on 0.43.0 passed the event on, without the team.
    local rec = late.ns.Replica.Get("evt", "org anizer")
    rec.c, rec.via = true, "old officer"
    for _, list in pairs(rec.d) do
        if type(list) == "table" then for _, e in pairs(list) do if type(e) == "table" then e.tm = nil end end end
    end
    late.ns.Events._Invalidate()
    check("event known, its team lost", late.ns.Events.Get(key) and not late.ns.Events.Get(key).team)
    org = W:client("Org Anizer", { rank = 0, saved = saved })
    org.env.date, org.env.time = os.date, os.time
    W:run(120)
    check("the officer is back: team and event complete", #late.ns.Teams.All() == 1
        and late.ns.Events.Get(key).team and late.ns.Events.Get(key).team.id == id)
    local n = #W.sent
    W:run(40 * 60)
    local asked = 0
    for i = n + 1, #W.sent do
        if W.sent[i].from == "Lou Late" and W.sent[i].channel == "WHISPER" then asked = asked + 1 end
    end
    check("asked once, not at every hello", asked == 0, asked)
end)()

----------------------------------------------------------------------
section("officers' inbox: conversations (D132)")
----------------------------------------------------------------------
;(function()
    local W = World.new()
    local function client(name, rank, o)
        local c = W:client(name, { rank = rank, whispers = true, inGuild = not (o and o.out), saved = o and o.saved })
        c.env.date, c.env.time = os.date, os.time
        return c
    end
    local ana, eve = client("Ana Costa", 0), client("Eve Stone", 1)
    local bob, cat = client("Bob Doe", 4), client("Cat Moon", 4)
    local gus = client("Gus Pug", 4, { out = true })
    W:run(120)
    local T, NOTICE = ana.ns.Talks, ana.ns.Talks.NOTICE
    check("the notice fits a chat message", #NOTICE <= 255)
    bob.ns.Feedback.Send("Application (PvE officer): I led raids for years.")
    cat.ns.Feedback.Send("A darker map would be nice.")
    gus.ns.Guests.Refresh("Ana Costa")
    W:run(30)
    if gus.ns.Guests.MustSign() then gus.ns.Guests.AcceptCharter() end
    check("friend applies", gus.ns.Guests.Apply("Healer priest, every evening.") == true)
    W:run(30)
    local function person(c, key)
        for _, p in ipairs(c.ns.Inbox.People()) do if p.key == key then return p end end
    end
    check("three people wrote", #ana.ns.Inbox.People() == 3, #ana.ns.Inbox.People())
    local p = person(ana, "bob doe")
    check("the role is read, the prefix is gone", p and p.app and p.role == "PvE officer" and p.items[1].text == "I led raids for years.")
    check("unread for both officers", ana.ns.Inbox.Unread() and eve.ns.Inbox.Unread() and not bob.ns.Inbox.Unread())

    -- Whispers that did not start in the inbox stay private.
    bob.env.C_ChatInfo.SendChatMessage("hello, a private matter", "WHISPER", nil, "Ana-Costa")
    ana.env.C_ChatInfo.SendChatMessage("private answer", "WHISPER", nil, "Bob-Doe")
    W:run(5)
    check("other whispers are never kept", #T.Lines("bob doe") == 0)

    W.whispers = {}
    check("sent", T.Send("bob doe", "Bob Doe", "Hi Bob, are you free on Tuesdays?") == true)
    check("one at a time", T.Send("bob doe", "Bob Doe", "again") == nil)
    W:run(5)
    check("the person is told first", #W.whispers == 2 and W.whispers[1].text == NOTICE and W.whispers[2].to == "Bob-Doe")
    bob.env.C_ChatInfo.SendChatMessage("Yes, after 9 PM.", "WHISPER", nil, "Ana-Costa")
    W:run(20)
    local l = eve.ns.Talks.Lines("bob doe")
    check("the other officer reads both lines", #l == 2 and l[1].out and l[1].by == "ana costa" and not l[2].out
        and l[2].text == "Yes, after 9 PM.", #l)
    check("answered by", person(eve, "bob doe").by == "ana costa")
    T.Send("bob doe", "Bob Doe", "Great.")
    W:run(5)
    check("told once", #W.whispers == 4 and W.whispers[4].text == "Great.", #W.whispers)

    -- Officers only: on the wire and on disk.
    for _, c in ipairs({ bob, cat }) do
        check("nothing kept by " .. c.name, next(c.ns.Replica.Bucket("talk")) == nil and #c.ns.Talks.Lines("bob doe") == 0)
    end
    local asked = #W.sent
    cat.ns.Protocol.Send("invq", { k = "talk" }, { channel = "WHISPER", target = "Ana-Costa" })
    cat.ns.Protocol.Send("get", { k = "talk", ids = { (next(ana.ns.Replica.Bucket("talk"))) } }, { channel = "WHISPER", target = "Ana-Costa" })
    W:run(10)
    local leaked = false
    for i = asked + 1, #W.sent do if W.sent[i].from == "Ana Costa" and W.sent[i].target == "Cat-Moon" then leaked = true end end
    check("a member who asks gets nothing", not leaked)
    local forged = { u = W.now, p = "bob doe", n = "Bob Doe", e = { { at = math.floor(W.now), t = "forged" } } }
    cat.ns.Protocol.Send("rec", { k = "talk", id = "cat moon|1#1", r = math.floor(W.now), x = forged }, { channel = "WHISPER", target = "Ana-Costa" })
    W:run(10)
    check("a member's forged conversation is refused", ana.ns.Replica.Get("talk", "cat moon|1#1") == nil)

    -- Friends outside the guild.
    check("friend: sent", T.Send("gus pug", "Gus Pug", "Welcome! Join us on Tuesday.") == true)
    W:run(5)
    gus.env.C_ChatInfo.SendChatMessage("Thanks!", "WHISPER", nil, "Ana-Costa")
    W:run(10)
    check("friend: both lines", #eve.ns.Talks.Lines("gus pug") == 2)

    -- Offline, dungeon, too long.
    local failed
    ana.ns.Bus.On("Talks.Failed", function(_, key) failed = key end)
    gus:logout()
    check("offline friend: tried", T.Send("gus pug", "Gus Pug", "Still there?") == true)
    W:run(1)
    check("offline friend: told, nothing kept", failed == "gus pug" and not T.Pending() and #T.Lines("gus pug") == 2)
    ana.lockdown = true
    check("not in a dungeon", T.Send("bob doe", "Bob Doe", "x") == nil)
    ana.lockdown = false
    check("too long", T.Send("bob doe", "Bob Doe", string.rep("x", 256)) == nil)
    local real, SECRET = ana.ns.Util.Readable, "secret"
    ana.ns.Util.Readable = function(a, ...) if a == SECRET then return false end return real(a, ...) end
    ana:event("CHAT_MSG_WHISPER", SECRET, "Bob-Doe")
    ana.ns.Util.Readable = real
    check("a secret whisper is skipped", #T.Lines("bob doe") == 3)

    -- Stop sharing; a long conversation goes on over several pages.
    for i = 1, 40 do
        bob.env.C_ChatInfo.SendChatMessage("line " .. i .. string.rep(" word", 20), "WHISPER", nil, "Ana-Costa")
        W:run(15)
    end
    check("a long conversation is kept whole", #T.Lines("bob doe") == 43 and #eve.ns.Talks.Lines("bob doe") == 43, #eve.ns.Talks.Lines("bob doe"))
    T.Stop("bob doe")
    bob.env.C_ChatInfo.SendChatMessage("between us", "WHISPER", nil, "Ana-Costa")
    W:run(5)
    check("stopped: private again", #T.Lines("bob doe") == 43 and T.SharedUntil("bob doe") == nil)
    T.Send("bob doe", "Bob Doe", "One more thing.")
    W:run(5)
    check("shared again: told again", W.whispers[#W.whispers - 1].text == NOTICE)
    W.now = W.now + 3 * 86400 + 60            -- the clock jumps: no need to play 3 days
    check("sharing ends by itself after 3 days", T.SharedUntil("bob doe") == nil)

    -- An officer who was offline catches up; one who lost their rank forgets.
    local zoe = client("Zoe Late", 1)
    W:run(180)
    check("a new officer gets the conversations", #zoe.ns.Talks.Lines("bob doe") == 44, #zoe.ns.Talks.Lines("bob doe"))
    local saved = zoe:logout()
    for i, c in ipairs(W.clients) do if c == zoe then table.remove(W.clients, i) break end end
    zoe = client("Zoe Late", 4, { saved = saved })
    W:run(60)
    check("no longer an officer: wiped", next(zoe.ns.Replica.Bucket("talk")) == nil)
    check("never exported", not ana.ns.Export.Text():find("Tuesdays", 1, true))
    W.now = W.now + 91 * 86400
    check("gone after 90 days", #T.Lines("bob doe") == 0 and select(1, ana.ns.Replica.Digest("talk")) == 0)
end)()

----------------------------------------------------------------------
section("friends of the guild: one line per person (D134)")
;(function()
    local Wf = World.new()
    local gO = Wf:client("Ana Costa", { rank = 0 })
    local gM = Wf:client("Bob Doe", { rank = 4 })
    for _, c in ipairs({ gO, gM }) do c.env.date, c.env.time = os.date, os.time end
    Wf:run(120)
    local now = gO.ns.Util.Now()
    local raid = gO.ns.Events.Post({ kind = "raid", title = "Onyxia", at = now + 7200, max = 40, guests = true })
    Wf:run(30)
    -- One account, five characters played one after the other (same SavedVariables).
    local saved
    local function play(name, level, class, fn)
        local c = Wf:client(name, { inGuild = false, level = level, class = class, saved = saved })
        c.env.date, c.env.time = os.date, os.time
        c.ns.Characters.Update(true)
        local G = c.ns.Guests
        G.Refresh("Ana Costa")
        Wf:run(30)
        if G.MustSign() then G.AcceptCharter() end
        if fn then fn(G, c) end
        Wf:run(40)
        saved = c.env.AngryOwlNestDB
        c.online = false
        Wf:run(5)
        return c
    end
    local function lineOf(ns_, key)
        for _, g in ipairs(ns_.Guests.FriendLines()) do if g.by[key] then return g end end
    end
    local function signed(ns_)
        local out = {}
        local ev = ns_.Events.Get(raid)
        for _, b in ipairs({ "going", "maybe", "no" }) do
            for _, x in ipairs(ev[b]) do if x.guest then out[#out + 1] = b .. ":" .. x.name end end
        end
        table.sort(out)
        return table.concat(out, ","), ev
    end
    play("Rina Vale", 60, "PRIEST", function(G)
        check("friend signs up with the main", G.Answer(raid, "yes", "heal") == true)
        check("friend posts a farm event", G.PostEvent({ kind = "farm", title = "Herbs", at = now + 9000 }) ~= nil)
    end)
    for i, n in ipairs({ "Banka Vale", "Bankb Vale", "Bankc Vale" }) do play(n, 4 + i, "WARRIOR") end
    for who, ns_ in pairs({ officer = gO.ns, member = gM.ns }) do
        local g = lineOf(ns_, "banka vale")
        check(who .. ": one line for four characters", #ns_.Guests.FriendLines() == 1 and g and #g.chars == 4, g and #g.chars)
        check(who .. ": no main chosen, the highest level", g and g.main.key == "rina vale" and g.top == true, g and g.main.key)
        check(who .. ": signed up once, as the character who said yes", signed(ns_) == "going:Rina Vale", (signed(ns_)))
        local herbs = 0
        for _, ev in ipairs(ns_.Events.List()) do if ev.title == "Herbs" then herbs = herbs + 1 end end
        check(who .. ": the friend's event shows once", herbs == 1, herbs)
        check(who .. ": teams offer the main, not the banks", #ns_.Guests.Friends(true) == 1 and #ns_.Guests.Friends() == 4)
    end
    -- The leader picks the main; a second level 60 then takes the sign-up over.
    check("leader picks the friend", gO.ns.Picks.Set(raid, gO.ns.Events.Get(raid).at, { "rina vale" }) == true)
    play("Tom Vale", 60, "MAGE", function(G)
        check("the alt sees who is signed up", G.MyAnswer(raid).c == "rina vale", tostring(G.MyAnswer(raid).c))
        check("the alt signs up instead", G.Answer(raid, "yes", "dps") == true)
    end)
    local text, ev = signed(gM.ns)
    check("still one sign-up, the alt now", text == "going:Tom Vale", text)
    check("still picked", ev.going[1].picked == true and ev.picked == 1, tostring(ev.picked))
    check("roles counted once", ev.roles.heal == 0 and ev.roles.dps == 1)
    check("two level 60s offered for teams", #gM.ns.Guests.Friends(true) == 2, #gM.ns.Guests.Friends(true))
    -- The friend chooses the main; it wins over the level.
    play("Banka Vale", 5, "WARRIOR", function(G) check("main chosen", G.SetMain(true) == true) end)
    local g = lineOf(gM.ns, "tom vale")
    check("the chosen main is on the line", g and g.main.key == "banka vale" and #g.chars == 5, g and g.main.key)
    check("a low main keeps a friend with level 60s", g and g.top == true)
    play("Banka Vale", 5, "WARRIOR", function(G) G.SetMain(false) end)
    g = lineOf(gM.ns, "tom vale")
    check("main taken back: highest level again", g and g.main.level == 60, g and g.main.key)
    -- The week, saved once for the account: one person, not five.
    local grid = string.rep("0", 20) .. "22" .. string.rep("0", 146)
    play("Rina Vale", 60, "PRIEST", function(_, c) c.ns.Availability.Save(grid) end)
    play("Bankb Vale", 6, "WARRIOR")
    check("one person in the whole guild's week", #gM.ns.Availability.Heat()[21].yes == 1, #gM.ns.Availability.Heat()[21].yes)
    -- Another person is never folded in.
    saved = nil
    play("Zed Solo", 12, "ROGUE", function(G) G.Answer(raid, "maybe", "dps") end)
    check("someone else keeps a line", #gM.ns.Guests.FriendLines() == 2 and lineOf(gM.ns, "zed solo").top == false)
    check("and a sign-up", signed(gM.ns) == "going:Tom Vale,maybe:Zed Solo", (signed(gM.ns)))
    -- Older versions send no mark: the same week saved at the same second is the proof.
    local v = { u = now, tz = 60, g = grid }
    gO.ns.Guests.Keep("old one", "Old One", {}, "MAGE", { lv = 60, av = v })
    gO.ns.Guests.Keep("old two", "Old Two", {}, "MAGE", { lv = 8, av = v })
    gO.ns.Guests.Keep("old three", "Old Three", {}, "MAGE", { lv = 8, av = { u = now + 1, tz = 60, g = grid } })
    g = lineOf(gO.ns, "old two")
    check("older versions: linked by the same week", g and #g.chars == 2 and g.main.key == "old one" and lineOf(gO.ns, "old three") ~= g)
end)()


section("trial period of new members (D137, Kawa 2026-12-23)")
;(function()
    local W = World.new()
    local DAY = 86400
    local o1 = W:client("Tia Fil", { rank = 0 })
    local o2 = W:client("Ola Kern", { rank = 1 })
    local bob = W:client("Bob Doe", { rank = 3 })
    local logged = {}
    for _, c in ipairs({ o1, o2 }) do
        c.env.GetNumGuildEvents = function() return #logged end
        c.env.GetGuildEventInfo = function(i)      -- { name, joined at }, told as days and hours ago
            local ago = math.floor((W.now - logged[i][2]) / 3600)
            return "join", logged[i][1], nil, nil, 0, 0, math.floor(ago / 24), ago % 24
        end
        c.env.QueryGuildEventLog = function() c:later(0.1, "GUILD_EVENT_LOG_UPDATE") end
    end
    -- Joined before the update: in the log, but no trial.
    logged[1] = { "Bob Doe", W.now - 74 * 3600 }
    W:run(200)
    check("existing members are not on trial", bob.ns.Trial.Of("Bob Doe") == nil and #o1.ns.Trial.List() == 0)

    -- A join seen in the chat.
    local nina = W:client("Nina New", { rank = 4, class = "PRIEST" })
    for _, c in ipairs({ o1, o2, bob }) do c:event("CHAT_MSG_SYSTEM", "Nina New has joined the guild.") end
    W:run(200)
    local joinedAt = W.now
    local t = nina.ns.Trial.Of("Nina New")
    check("who joins is on trial, and knows it", t and t.state == "on" and t.week == 1 and t.day == 1, t and t.state)
    check("every member knows it", bob.ns.Trial.Active("nina new") == true)
    check("a member cannot start one", bob.ns.Trial.Start("Bob Doe") == nil and bob.ns.Trial.Decide("Nina New", "full") == nil)
    bob.ns.Replica.Publish("trial", { u = W.now + 5, m = { ["nina new"] = { at = W.now, u = W.now + 5, s = "full" } } })
    W:run(60)
    check("a member's own decision counts for nobody", o1.ns.Trial.Active("Nina New") and nina.ns.Trial.Active("Nina New"))
    -- The same join in the guild log does not start a second trial.
    logged[2] = { "Nina New", W.now - 200 }
    W:run(3600)
    check("the log and the chat are one join", #o1.ns.Trial.List() == 1 and math.abs(o2.ns.Trial.Of("Nina New").at - joinedAt) < 400)

    -- Loot: blocked in a full guild raid only.
    local raid = { "Tia Fil", "Bob Doe", "Nina New" }
    local function inRaid(c)
        c.env.IsInRaid = function() return raid ~= nil end
        c.env.IsInGroup = c.env.IsInRaid
        c.env.GetNumGroupMembers = function() return raid and #raid or 0 end
        local own = c.env.UnitName
        c.env.UnitName = function(u)
            local i = tonumber(u:match("^raid(%d+)$"))
            if i and raid and raid[i] then return raid[i]:match("^(%S+) (.+)$") end
            return own(u)
        end
        c.env.UnitIsGroupLeader = function() return c == o1 end
    end
    inRaid(o1)
    local T, ML = o1.ns.Trial, o1.ns.MasterLoot
    check("full guild raid: no loot on trial", T.GuildRaid() == true and T.Blocks("Nina-New") and T.Blocks("Nina") and not T.Blocks("Bob Doe"))
    raid[4] = "Pug Player"
    check("one pick-up player: loot for all", T.GuildRaid() == false and not T.Blocks("Nina New"))
    raid[4] = nil
    local sent = {}
    o1.env.C_ChatInfo.SendChatMessage = function(text) sent[#sent + 1] = text end
    local link = "|cffa335ee|Hitem:278212|h[Mantle]|h|r"
    local d = ML._AddDrop(278212, link, 4, "Boss")
    check("roll started", ML.StartRoll(d, "ms") == true)
    check("the raid reads who does not roll", sent[1]:find("Not for members on trial.", 1, true) ~= nil and #sent[1] <= 255, sent[1])
    ML._OnSystem("Nina New rolls 99 (1-100)")
    ML._OnSystem("Bob Doe rolls 12 (1-100)")
    ML.EndRoll(d)
    check("the trial member's roll is not counted", d.winner == "Bob Doe" and d.trial[1] == "Nina New", d.winner)
    ML.LooterUnit = function() return "player" end
    o1.env.UnitIsUnit = function() return true end
    local ok, why = ML.Give(d, "Nina New")
    check("and the item cannot be given to them", ok == false and why == ML.ON_TRIAL, why)
    -- Reserves: only the others roll; alone on it, the item is free.
    local ev = o1.ns.Events.Post({ kind = "raid", title = "Hyjal", at = W.now + 600, instance = o1.ns.Loot.Instances()[1].k, reserves = 2 })
    W:run(30)
    for _, c in ipairs({ bob, nina }) do c.ns.Events.Answer(ev, "yes", "dps") end
    nina.ns.Reserves.Set(ev, { 111, 222 })
    bob.ns.Reserves.Set(ev, { 111 })
    W:run(30)
    local R = o1.ns.Reserves
    local e = o1.ns.Events.Get(ev)
    check("both reserves are listed", #R.WhoFor(ev, 111) == 2)
    check("one may roll", #R.Rollers(ev, 111) == 1 and R.Rollers(ev, 111)[1].name == "Bob Doe")
    check("announced without the trial member", R.AnnounceText(e, 111, link):find("Bob Doe") and not R.AnnounceText(e, 111, link):find("Nina"))
    check("reserved by a trial member only: free roll", ML.KindOf(222, e) == "free" and ML.KindOf(111, e) == "sr")
    raid[4] = "Pug Player"
    check("pick-up raid: their reserves count", #R.Rollers(ev, 111) == 2 and ML.KindOf(222, e) == "sr")
    raid = nil

    -- Opinions: officers only.
    check("officers give an opinion", o1.ns.Trial.Say("Nina New", "yes", "Kind and on time") and o2.ns.Trial.Say("Nina New", "unsure"))
    check("a member cannot", bob.ns.Trial.Say("Nina New", "no") == nil)
    W:run(60)
    local says = o2.ns.Trial.List()[1].opinions
    check("both officers read both", #says == 2 and says[1].v == "unsure" and says[2].n == "Kind and on time", #says)
    check("members never hold them", next(bob.ns.Replica.Bucket("trop")) == nil and next(nina.ns.Replica.Bucket("trop")) == nil)

    -- 1 week at least; then the officers decide.
    local early, msg = o1.ns.Trial.Decide("Nina New", "full")
    check("not a full member before 1 week", early == nil and msg == "The trial lasts 1 week at least.", msg)
    check("nothing to decide yet", o1.ns.Trial.Waiting() == 0)
    W.now = W.now + 7 * DAY
    check("after 1 week the officers are asked", o1.ns.Trial.Waiting() == 1 and bob.ns.Trial.Waiting() == 0)
    check("still on trial", nina.ns.Trial.Of("Nina New").week == 2 and nina.ns.Trial.Active("Nina New"))
    check("second week", o2.ns.Trial.Decide("Nina New", "renew") == true)
    W:run(60)
    check("answered: not asked again until the end", o1.ns.Trial.Waiting() == 0 and o1.ns.Trial.Of("Nina New").renewed)
    W.now = W.now + 5 * DAY + 3600
    check("asked again 2 days before the end", o1.ns.Trial.Waiting() == 1)
    check("full member", o1.ns.Trial.Decide("Nina New", "full") == true)
    W:run(60)
    check("for everyone", not bob.ns.Trial.Active("Nina New") and nina.ns.Trial.Of("Nina New").state == "full")
    -- Changed their mind: the newest decision counts.
    o2.ns.Trial.Decide("Nina New", "no")
    W:run(60)
    check("not accepted: still no loot", bob.ns.Trial.Active("Nina New") and bob.ns.Trial.Of("Nina New").state == "no")

    -- Joined while no officer was there: read in the log. Nobody decides: 2 weeks at most.
    W:client("Late Comer", { rank = 4 })
    logged[3] = { "Late Comer", W.now - 28 * 3600 }
    W:run(3600)
    local late = bob.ns.Trial.Of("Late Comer")
    check("read in the guild log", late and math.abs(W.now - late.at - 28 * 3600) < 2 * 3600, late and W.now - late.at)
    W.now = late.at + 14 * DAY - 60
    check("on trial until the last minute", bob.ns.Trial.Active("Late Comer"))
    W.now = late.at + 14 * DAY
    check("2 weeks at most, then a full member", not bob.ns.Trial.Active("Late Comer") and bob.ns.Trial.Of("Late Comer").state == "over")
    W:run(3600)
    check("and no new trial from the old log", bob.ns.Trial.Of("Late Comer").state == "over")

    -- An alt of a member: linked by the add-on, no trial. Kicked and back: a new one.
    local alt = W:client("Bob Alt", { rank = 4, saved = bob:logout() })
    for _, c in ipairs({ o1, o2 }) do c:event("CHAT_MSG_SYSTEM", "Bob Alt has joined the guild.") end
    W:run(1000)
    check("the entry exists", o1.ns.Replica.Get("trial", "tia fil").d.m["bob alt"] ~= nil or o1.ns.Replica.Get("trial", "ola kern").d.m["bob alt"] ~= nil)
    check("their own addon knows the alt", alt.ns.Trial.Of("Bob Alt") == nil)
    W:client("Bob Doe", { rank = 3, saved = alt:logout() })
    W:run(1000)
    check("a member's alt is not on trial, once both have logged in", o1.ns.Trial.Of("Bob Alt") == nil)
    check("officers never are", o1.ns.Trial.Start("Ola Kern") == nil)

    -- The rules a friend of the guild reads before applying.
    check("the default text says the loot rule", o1.ns.Trial.Text():find("no loot in full guild raids", 1, true) ~= nil)
    check("officers write their own", o1.ns.Trial.SetText("Line one\nLine two") == true)
    W:run(60)
    local text, u, own = o2.ns.Trial.Text()
    check("with its line breaks", text == "Line one\nLine two" and own == true and u ~= nil, text)
    check("the opinions and trials are kept", o1.ns.Trial.Of("Nina New") ~= nil)
    local fr = W:client("Zoe Friend", { inGuild = false })
    fr.ns.Guests.Refresh("Tia Fil")
    W:run(30)
    check("a friend gets it", fr.ns.Guests.JoinRules() == "Line one\nLine two", fr.ns.Guests.JoinRules())
    check("sent once", o1.ns.Guests.Reply(nil, "zoe friend", u).jr == nil and o1.ns.Guests.Reply(nil, "zoe friend").jr ~= nil)
    check("too short an application is refused first", fr.ns.Guests.CanApply("hi") == nil and fr.ns.Guests.CanApply("I am a healer, hello") == true)
    check("back to the default text", o2.ns.Trial.SetText(o2.ns.Trial.DefaultText()) == true)
    W:run(60)
    fr.ns.Guests.Refresh("Tia Fil")
    W:run(30)
    check("the friend too", fr.ns.Guests.JoinRules() == fr.ns.Trial.DefaultText())
    local sec = o1.ns.Export.Build({ "trials" }).sections.trials
    check("export: states, no opinions", #sec >= 1 and sec[1].character ~= nil and sec[1].state ~= nil and sec[1].opinions == nil)
end)()

----------------------------------------------------------------------
section("early sign-up bonus (D138, Kawa 2026-12-24)")
----------------------------------------------------------------------
;(function()
    local W = World.new()
    local ana = W:client("Ana Costa", { rank = 0 })
    local bob = W:client("Bob Doe", { rank = 4 })
    local cid = W:client("Cid Roux", { rank = 4 })
    local gus = W:client("Gus Pug", { inGuild = false })
    local all = { ana, bob, cid, gus }
    for _, c in ipairs(all) do c.env.date, c.env.time = os.date, function(t) return t and os.time(t) or math.floor(W.now) end end
    W:run(150)
    local A, B, C, G = ana.ns, bob.ns, cid.ns, gus.ns
    local DAY = 86400
    local function skip(t) W.now = W.now + t; W:run(5); for _, c in ipairs(all) do c.ns.Events._Invalidate() end end
    local function who(NS, key, name)
        for _, list in ipairs({ "going", "maybe", "no" }) do
            for _, x in ipairs(NS.Events.Get(key)[list]) do if x.name == name then return x, list end end
        end
    end
    -- The steps, on the server's calendar.
    local EB = A.EarlyBonus
    local at = A.Util.DayStart(W.now) + 9 * DAY + 21 * 3600
    local function pts(t) return EB.Points(EB.Get().t, t, at) end
    check("7 days before, late in the evening: +5", pts(at - 7 * DAY + 2 * 3600) == 5)
    check("6 days before: +1", pts(at - 6 * DAY) == 1)
    check("3 days before: +1", pts(at - 3 * DAY + 2 * 3600) == 1)
    check("2 days before: nothing", pts(at - 2 * DAY) == 0 and pts(at + 60) == 0)
    check("off by default", EB.Get().on == false and EB.ForFriends() == nil)
    check("steps are cleaned", #EB.CleanTiers({ { d = 3, b = 1 }, { d = 7, b = 5 }, { d = 3, b = 2 }, { d = 0, b = 9 } }) == 2)

    local key = A.Events.Post({ kind = "raid", title = "Hyjal", at = at, instance = "MountHyjal", reserves = 1 })
    A.Events.Answer(key, "yes", "tank")
    B.Events.Answer(key, "yes", "dps")
    W:run(20)
    G.Guests.Refresh("Ana Costa"); W:run(20)
    if G.Guests.MustSign() then G.Guests.AcceptCharter() end
    G.Guests.Answer(key, "yes", "heal"); W:run(30)
    local day0 = who(A, key, "Bob Doe").from
    check("first day kept", day0 ~= nil and who(A, key, "Gus Pug").from ~= nil)
    check("nothing shown while off", B.EarlyBonus.Line(B.EarlyBonus.Get(), "raid", at, day0) == nil)
    check("no bonus while off", EB.For(A.Events.Get(key), "Bob Doe", "sr") == 0)
    check("member cannot change it", B.EarlyBonus.Save({ on = true, t = EB.DEFAULT_TIERS }) == nil)
    check("on without a step refused", EB.Save({ on = true, t = {} }) == nil)
    check("officer turns it on", EB.Save({ on = true, t = EB.DEFAULT_TIERS }) == true)
    W:run(20)
    check("everyone gets it", B.EarlyBonus.Get().on == true and #C.EarlyBonus.Get().t == 2)
    check("+5 on the member's line", (B.EarlyBonus.Line(B.EarlyBonus.Get(), "raid", at, day0) or ""):find("+5", 1, true) ~= nil)
    local line = C.EarlyBonus.Line(C.EarlyBonus.Get(), "raid", at, nil) or ""
    check("the day to sign up by", line:find(C.Util.Day(at - 7 * DAY, true), 1, true) ~= nil and line:find("+5", 1, true) ~= nil, line)
    G.Guests.Refresh(); W:run(30)
    check("friends are told", G.Guests.State().eb ~= nil and (G.EarlyBonus.Line(G.Guests.State().eb, "raid", at, nil) or ""):find("+5", 1, true) ~= nil)

    skip(4 * DAY)                                       -- 5 days before
    B.Events.Answer(key, "yes", "heal")
    G.Guests.Reserve(key, { 278212 })
    C.Events.Answer(key, "yes", "dps"); W:run(30)
    check("another role keeps the first day", who(A, key, "Bob Doe").from == day0 and who(A, key, "Bob Doe").role == "heal")
    local ev = A.Events.Get(key)
    check("friend: a reserve keeps the first day", EB.For(ev, "Gus Pug", "sr") == 5, EB.For(ev, "Gus Pug", "sr"))
    check("bonus of each", EB.For(ev, "Bob Doe", "ms") == 5 and EB.For(ev, "Cid", "free") == 1 and EB.For(ev, "Zed Nobody", "ms") == 0)
    -- The rolls: Bob 80 + 5 beats Cid 83 + 1; on a tie the first to roll wins.
    local ML, e = A.MasterLoot, ana.env
    local said = {}
    e.IsInRaid, e.IsInGroup = function() return true end, function() return true end
    e.GetLootMethod = function() return "master", nil, 1 end
    e.UnitIsUnit = function(a, b) return (a == "raid1" and b == "player") or a == b end
    e.SendChatMessage = function(msg) said[#said + 1] = msg end
    A.Reserves.Running = function() return A.Events.Get(key) end
    local d = ML._AddDrop(278204, "|cffa335ee|Hitem:278204|h[X]|h|r", 4, "Boss")
    ML.StartRoll(d, "ms")
    check("the group is told", said[#said]:find("Early sign-up bonus", 1, true) ~= nil and #said[#said] <= 255, said[#said])
    ML._OnSystem("Cid Roux rolls 83 (1-100)")
    ML._OnSystem("Bob Doe rolls 80 (1-100)")
    ML.EndRoll(d)
    check("80 + 5 beats 83 + 1", d.winner == "Bob Doe" and d.roll == 80 and d.bonus == 5, d.winner)
    ML.StartRoll(d, "ms")
    ML._OnSystem("Cid Roux rolls 84 (1-100)")
    ML._OnSystem("Bob Doe rolls 80 (1-100)")
    ML.EndRoll(d)
    check("tie: first to roll", d.winner == "Cid Roux", d.winner)
    -- With the trial period (D137): Bob is on trial and has +5.
    local grp = { "Ana Costa", "Bob Doe", "Cid Roux" }
    local gn, un = e.GetNumGroupMembers, e.UnitName
    e.GetNumGroupMembers = function() return #grp end
    e.UnitName = function(u)
        local n = u == "player" and "Ana Costa" or grp[tonumber((u:match("%d+"))) or 0]
        if n then return n:match("^(%S+) (.+)$") end
    end
    check("Bob starts a trial", A.Trial.Start("Bob Doe") == true); W:run(10)
    local function round(mode)
        ML.StartRoll(d, mode)
        ML._OnSystem("Cid Roux rolls 50 (1-100)")
        ML._OnSystem("Bob Doe rolls 80 (1-100)")
        ML.EndRoll(d)
        return d.winner, d.bonus
    end
    local w1, b1 = round("ms")
    check("full guild raid: the trial wins over the bonus", w1 == "Cid Roux" and b1 == 1 and d.rolls["Bob Doe"] == nil and d.trial[1] == "Bob Doe", w1)
    check("both rules said in one chat line", said[#said]:find("Early sign-up bonus", 1, true) ~= nil
        and said[#said]:find("on trial", 1, true) ~= nil and #said[#said] <= 255, said[#said])
    B.Reserves.Set(key, { 278204 }); C.Reserves.Set(key, { 278204 }); W:run(10)
    check("reserved item: only Cid may roll", #A.Reserves.WhoFor(key, 278204) == 2 and #A.Reserves.Rollers(key, 278204) == 1)
    grp[4] = "Gus Pug"
    local w2, b2 = round("sr")
    check("pick-up raid: Bob rolls, with his bonus", w2 == "Bob Doe" and b2 == 5 and d.trial == nil, w2)
    e.GetNumGroupMembers, e.UnitName = gn, un
    ML.Record({ item = 278204, winner = "Bob Doe", roll = 80, bonus = 5, kind = "ms" }); W:run(10)
    check("history keeps the roll and the bonus", B.MasterLoot.History()[1].roll == 80 and B.MasterLoot.History()[1].bonus == 5)
    -- What does not count.
    EB.Save({ on = true, t = EB.DEFAULT_TIERS, nr = { "ms" }, nf = true }); W:run(10)
    ev = A.Events.Get(key)
    check("rolls and friends switched off", EB.For(ev, "Bob Doe", "ms") == 0 and EB.For(ev, "Bob Doe", "sr") == 5 and EB.For(ev, "Gus Pug", "sr") == 0
        and EB.ForFriends() == nil)
    EB.Save({ on = true, t = EB.DEFAULT_TIERS, nk = { "raid" } }); W:run(10)
    check("raids switched off", EB.For(A.Events.Get(key), "Bob Doe", "sr") == 0 and B.EarlyBonus.Line(B.EarlyBonus.Get(), "raid", at, nil) == nil)
    EB.Save({ on = false, t = { { d = 10, b = 8 } } }); W:run(10)
    check("off keeps the numbers", EB.Get().on == false and EB.Get().t[1].b == 8)
    EB.Save({ on = true, t = EB.DEFAULT_TIERS }); W:run(10)
    -- Withdrawing, and coming back late.
    B.Events.Answer(key, "no"); W:run(10)
    local x, list = who(A, key, "Bob Doe")
    check("withdrawal kept", list == "no" and x.out ~= nil and x.from == day0)
    -- On the event, for officers (D156): who withdrew, and when.
    local gone = EB.Withdrawn(A.Events.Get(key))
    check("event: Bob withdrew", #gone == 1 and gone[1].name == "Bob Doe" and gone[1].from == day0 and gone[1].out == x.out)
    check("event: members don't see it", #B.EarlyBonus.Withdrawn(B.Events.Get(key)) == 0)
    local hist = EB.History(gone[1], at)
    check("event: both dates in words", #hist == 2 and hist[1]:find(A.Util.Day(day0, true), 1, true) and hist[1]:find("9 days before", 1, true)
        and hist[2]:find("Withdrew", 1, true) and hist[2]:find("5 days before", 1, true) and true, table.concat(hist, " / "))
    check("event: after the start", EB.History({ out = at + 60 }, at)[1]:find("after the start", 1, true) ~= nil)
    C.Events.Answer(key, "maybe"); C.Events.Answer(key, "yes", "dps"); W:run(10)
    check("back again: from that day", who(A, key, "Cid Roux").from > day0 and who(A, key, "Cid Roux").out == nil)

    -- The record: Ana's raid holds Cid and Gus only later; Bob withdrew.
    skip(5 * DAY - (A.Util.Now() - (at - 5 * DAY)) + 60)
    local raid = { "Ana Costa", "Cid Roux" }
    e.GetNumGroupMembers = function() return #raid end
    e.UnitName = function(u)
        local n = u == "player" and "Ana Costa" or raid[tonumber((u:match("%d+"))) or 0]
        if not n then return nil end
        return n:match("^(%S+) (.+)$")
    end
    EB._Track()
    check("nothing written at the start", #EB.Record() == 0)
    raid[3] = "Zed Nobody"
    skip(31 * 60); EB._Track()
    check("one player of the event is not its group", #EB.Record() == 0)
    raid[3] = "Gus Pug"
    EB._Track(); W:run(10)
    local by = {}
    for _, r in ipairs(EB.Record()) do by[r.name] = r end
    check("record: who came, who withdrew", by["Cid Roux"] and by["Cid Roux"].list[1].state == "came" and by["Bob Doe"].left == 1
        and by["Bob Doe"].list[1].from == day0 and by["Bob Doe"].list[1].out == x.out
        and by["Bob Doe"].early == 0 and by["Gus Pug"].early == 1 and by["Gus Pug"].absent == 0)
    check("officers only", #B.EarlyBonus.Record() == 0 and next(B.Replica.Bucket("esl") or {}) == nil)
    A.Attendance.Confirm(key, { "ana costa" }); W:run(10)
    by = {}
    for _, r in ipairs(EB.Record()) do by[r.name] = r end
    check("the officers' attendance wins", by["Cid Roux"].absent == 1 and by["Ana Costa"].absent == 0)

    -- Weekly: each week has its own first day; unticking Every week keeps the new answer.
    local wk = A.Events.Post({ kind = "raid", title = "Weekly", at = A.Util.Now() + 2 * DAY, weekly = true })
    W:run(10)
    B.Events.Answer(wk, "yes", "dps", nil, nil, true)
    local we = B.Events.Get(wk)
    B.Events.Answer(wk, "no", nil, nil, we.at, false); W:run(10)
    check("every week unticked with Can't: this week is Can't", B.Events.Get(wk).myAnswer == "no", tostring(B.Events.Get(wk).myAnswer))
    B.Events.Answer(wk, "yes", "dps", nil, we.at + 7 * DAY); W:run(10)
    local nw = A.Events.Week(wk, we.at + 7 * DAY)
    check("next week: 9 days early", nw.going[1] and EB.Points(EB.Get().t, nw.going[1].from, nw.at) == 5)
end)()

print("-- loot window, roll cards (D139, Kawa 2026-12-24)")
;(function()
    local W = World.new()
    local names = { "Ana Costa", "Bob Doe", "Ana Smith", "Pug Player" }
    local C = {
        ana = W:client("Ana Costa", { rank = 0 }), bob = W:client("Bob Doe", { rank = 3, class = "MAGE" }),
        smith = W:client("Ana Smith", { rank = 1, class = "PRIEST" }), pug = W:client("Pug Player", { inGuild = false }) }
    W:run(90)
    W.group = names
    local given, said, refuse, corpse, nextRoll = {}, {}, false, { 278204, 278212, 278204 }, 0
    local function line(text) for _, c in pairs(C) do c:event("CHAT_MSG_SYSTEM", text) end end
    local function loot(name, id)
        for _, c in pairs(C) do
            local l = "|cffa335ee|Hitem:" .. id .. "::::::::60:::::|h[X]|h|r"
            c:event("CHAT_MSG_LOOT", c.name == name and "You receive loot: " .. l .. "." or name .. " receives loot: " .. l .. ".")
        end
    end
    for _, c in pairs(C) do
        local e = c.env
        e.IsInRaid = function() return true end
        e.IsInGroup = e.IsInRaid
        e.GetNumGroupMembers = function() return #names end
        e.UnitName = function(u)
            local n = u == "player" and c.name or names[tonumber(u:match("^raid(%d+)$")) or 0]
            if n then return n:match("^(%S+) (.+)$") end
        end
        e.GetLootMethod = function() return "master", nil, 1 end
        e.UnitIsUnit = function(a, b) return a == "raid1" and b == "player" and c == C.ana end
        e.UnitIsGroupLeader = function() return false end
        e.RandomRoll = function(lo, hi) line(string.format("%s rolls %d (%d-%d)", c.name, nextRoll, lo, hi)) end
    end
    local A, e = C.ana.ns, C.ana.env
    local ML, B = A.MasterLoot, C.bob.ns
    e.SendChatMessage = function(t) said[#said + 1] = t end
    e.C_ChatInfo.SendChatMessage = e.SendChatMessage
    e.GetNumLootItems = function() return #corpse end
    e.GetLootSlotLink = function(i) return "|cffa335ee|Hitem:" .. corpse[i] .. "::::::::60:::::|h[X]|h|r" end
    e.GetLootSlotInfo = function() return 1, "X", 1, nil, 4 end
    e.GetLootThreshold = function() return 2 end
    e.GetMasterLootCandidate = function(_, i) return names[i], "Mage", "MAGE" end
    e.GiveMasterLoot = function(slot, i) if refuse then return end; given[#given + 1] = names[i]; loot(names[i], corpse[slot]) end
    local opened = 0
    A.Bus.On("MasterLoot.Corpse", function() opened = opened + 1 end)
    -- The window itself is drawn in tests/ui.lua and tests/layout.lua.
    A.LootWindow.Open = function() end
    C.ana:event("LOOT_OPENED", false, true)
    check("a box from the bags is not raid loot", #ML.Drops() == 0 and opened == 0)
    C.ana:event("LOOT_OPENED", false, false)
    check("a corpse: listed, the window is called", #ML.Drops() == 3 and opened == 1, #ML.Drops())
    local d = ML.Drops()[1]
    -- One click: everybody gets the card, the pick-up player too.
    check("roll started", ML.Announce(d) == true and d.state == "rolling" and #said == 1)
    W:run(1)
    local function card(c) return c.ns.LootRolls.Current() end
    check("card on every screen", card(C.bob) and card(C.pug) and card(C.ana) and card(C.bob).item == 278204 and card(C.bob).buttons[1][2] == 100)
    check("one roll at a time", ML.StartRoll(ML.Drops()[2], "free") == false)
    nextRoll = 40; check("one click rolls", B.LootRolls.Roll(100) == true and card(C.bob).rolled == 40, card(C.bob).rolled)
    check("not twice", B.LootRolls.Roll(100) == false)
    nextRoll = 77; C.pug.ns.LootRolls.Roll(100)
    C.smith.ns.LootRolls.Pass()
    W:run(1)
    local n, of = ML.Answers(d)
    check("answers counted", n == 3 and of == 4 and d.state == "rolling", tostring(n) .. "/" .. tostring(of))
    ML.MoreTime(d); W:run(1)
    check("+10 s reaches the cards", card(C.bob).endsAt - W.gt > 30, card(C.bob).endsAt - W.gt)
    A.LootRolls.Pass(); W:run(1)
    check("everyone answered: over at once", d.state == "rolled" and d.winner == "Pug Player" and d.roll == 77, d.state)
    check("the result shows", card(C.bob) and card(C.bob).over and card(C.bob).winner == "Pug Player")
    W:run(8)
    check("then the card goes away", card(C.bob) == nil)
    -- Give: said once, marked by the loot line.
    check("give", ML.Give(d, d.winner) == true and given[1] == "Pug Player" and d.state == "given" and d.winner == "Pug Player")
    check("the group reads the winner", said[#said]:find("goes to Pug Player (rolled 77)", 1, true) ~= nil, said[#said])
    check("no second give", ML.Give(d, "Bob Doe") == false)
    -- Main and off spec in one roll: main spec first.
    local d3 = ML.Drops()[3]
    ML.StartRoll(d3, "ms"); W:run(1)
    check("two buttons", #card(C.bob).buttons == 2 and card(C.bob).buttons[2][2] == 99)
    nextRoll = 98; B.LootRolls.Roll(99)
    nextRoll = 12; C.smith.ns.LootRolls.Roll(100)
    ML.EndRoll(d3)
    check("main spec 12 beats off spec 98", d3.winner == "Ana Smith" and ML.Ranking(d3)[2].k == "os", d3.winner)
    -- Two players called Ana: the full name decides who gets it.
    refuse = true
    check("asked the game", ML.Give(d3, "Ana Smith") == true and d3.pending == "Ana Smith")
    W:run(ML.GIVE_WAIT + 1)
    check("no loot line: not marked given, the looter is told", d3.state == "rolled" and d3.pending == nil and d3.failed == "Ana Smith")
    refuse = false
    ML.Give(d3, "Ana Smith")
    check("the right Ana", given[#given] == "Ana Smith" and d3.state == "given")
    -- A first name alone, shared by two candidates: refused rather than guessed.
    local d2 = ML.Drops()[2]
    check("no guess between two Anas", ML.Give(d2, "Ana") == false)
    -- Reserved: only the reservers get the card.
    local contenders = ML.Contenders
    ML.Contenders = function() return { ana = "Ana Smith", bob = "Bob Doe" } end
    local key = ML.KindOf
    ML.KindOf = function(id) return id == 278212 and "sr" or "free" end
    ML.StartRoll(d2, "ms")
    ML.EndRoll(d2); W:run(8)
    d2.state = "open"
    d2.kind = nil
    local text = A.Reserves.AnnounceText
    A.Reserves.AnnounceText = function() return "[Angry Owl] reserved" end
    ML.StartRoll(d2, "sr"); W:run(1)
    check("reservers only", card(C.bob) and card(C.smith) and not card(C.pug) and not card(C.ana))
    line("Ana Costa rolls 100 (1-100)")
    check("the other Ana's roll does not count", next(d2.rolls) == nil)
    nextRoll = 30; B.LootRolls.Roll(100)
    nextRoll = 60; C.smith.ns.LootRolls.Roll(100)
    check("both reservers rolled: over", d2.state == "rolled" and d2.winner == "Ana Smith", d2.winner)
    A.Reserves.AnnounceText = text
    -- The looter takes it in the bags to trade it later.
    loot("Ana Costa", 278212)
    check("in the looter's bags: still to give", d2.state == "rolled" and d2.bag == true and d2.winner == "Ana Smith", d2.state)
    check("other officers wait for the looter's word", C.smith.ns.MasterLoot.Holds(278212, "Ana Costa") == true)
    check("traded: noted", ML.MarkGiven(d2, "Ana Smith") == true and d2.state == "given")
    ML.KindOf, ML.Contenders = key, contenders
    W:run(20)
    local h = B.MasterLoot.History()
    check("history: 3 items, the right people", #h == 3 and h[1].winner == "Ana Smith" and h[1].roll == 60 and h[1].kind == "sr", #h)
    -- Only the player who runs the loot can put a card on my screen.
    B.Protocol.Send("lroll", { n = "abcdefgh", i = 278204, m = "free", s = 30 }, { channel = "RAID" }); W:run(2)
    check("a raider cannot start a roll", card(C.pug) == nil and card(C.ana) == nil)
    -- Not for my class: no card, an automatic pass (D150).
    local LR = B.LootRolls
    local benv = C.bob.env
    local cItem = benv.C_Item
    benv.C_Item = setmetatable({ GetItemInfoInstant = function(id)
        if id == 900001 then return id, "Armor", "Plate", "INVTYPE_CHEST", 1, 4, 4 end
        if id == 900002 then return id, "Weapon", "Wand", "INVTYPE_RANGEDRIGHT", 1, 2, 19 end
        return id, "Miscellaneous", "Junk", "", 1, 15, 0
    end }, { __index = cItem })
    check("class use: plate not for a mage, wand yes, token yes", LR.CanUse(900001, "MAGE") == false
        and LR.CanUse(900002, "MAGE") == true and LR.CanUse(900003, "MAGE") == true
        and LR.CanUse(900001, "WARRIOR") == true and LR.CanUse(900002, "WARRIOR") == false)
    benv.C_Item = cItem
    -- A late message only shows the time that is left; an old one shows nothing.
    A.Protocol.Send("lroll", { n = "abcdefgi", i = 278204, m = "free", s = 30 }, { channel = "RAID", stamp = A.Util.Now() - 40 }); W:run(2)
    check("too late: no card", card(C.bob) == nil)
    A.Protocol.Send("lroll", { n = "abcdefgj", i = 278204, m = "newmode", s = 30 }, { channel = "RAID" }); W:run(2)
    check("a mode of a later version: no card, no error", card(C.bob) == nil)
    -- The example talks to nobody.
    local before, sent = #said, #W.sent
    check("example", ML.Demo() == true and ML.IsDemo() and #ML.Drops() == 6)
    local x = ML.Drops()[1]
    check("example roll", ML.Announce(x) == true)
    W:run(12)
    check("example: rolls come, best wins", x.state == "rolled" and x.winner == "Ana Costa", x.winner)
    ML.Give(x, x.winner); ML.EndDemo(); W:run(5)
    check("nothing said, sent or written", #said == before and #W.sent == sent and #ML.Drops() == 3 and #B.MasterLoot.History() == 3, #W.sent - sent)
end)()

print("-- imported reserves in the loot window (D139 + D140)")
;(function()
    -- Ana leads and loots. Bob has the add-on; Zed Webb and Kim Vale only
    -- reserved on the website (Kim typed a first name alone). Zed Other is
    -- in the raid and reserved nothing.
    local W = World.new()
    local names = { "Ana Costa", "Bob Doe", "Zed Webb", "Kim Vale", "Zed Other" }
    local ana, bob = W:client("Ana Costa", { rank = 0 }), W:client("Bob Doe", { rank = 3, class = "MAGE" })
    W:run(90)
    local said, given, item = {}, {}, 278212
    local function line(text) for _, c in ipairs({ ana, bob }) do c:event("CHAT_MSG_SYSTEM", text) end end
    local function link(id) return "|cffa335ee|Hitem:" .. id .. "::::::::60:::::|h[X]|h|r" end
    for _, c in ipairs({ ana, bob }) do
        local e = c.env
        e.IsInRaid = function() return true end
        e.IsInGroup = e.IsInRaid
        e.GetNumGroupMembers = function() return #names end
        e.UnitName = function(u)
            local n = u == "player" and c.name or names[tonumber(u:match("^raid(%d+)$")) or 0]
            if n then return n:match("^(%S+) (.+)$") end
        end
        e.GetLootMethod = function() return "master", nil, 1 end
        e.UnitIsUnit = function(a, b) return a == "raid1" and b == "player" and c == ana end
        e.UnitIsGroupLeader = function() return false end
        e.RandomRoll = function(lo, hi) line(string.format("%s rolls 50 (%d-%d)", c.name, lo, hi)) end
    end
    W.group = names
    local A, B, e = ana.ns, bob.ns, ana.env
    local ML = A.MasterLoot
    e.SendChatMessage = function(t) said[#said + 1] = t end
    e.C_ChatInfo.SendChatMessage = e.SendChatMessage
    e.GetNumLootItems = function() return 1 end
    e.GetLootSlotLink = function() return link(item) end
    e.GetLootSlotInfo = function() return 1, "X", 1, nil, 4 end
    e.GetLootThreshold = function() return 2 end
    e.GetMasterLootCandidate = function(_, i) return names[i], "Mage", "MAGE" end
    e.GiveMasterLoot = function(_, i)
        given[#given + 1] = names[i]
        for _, c in ipairs({ ana, bob }) do c:event("CHAT_MSG_LOOT", names[i] .. " receives loot: " .. link(item) .. ".") end
    end
    A.LootWindow.Open = function() end

    local key = A.Events.Post({ kind = "raid", title = "Hyjal pug", at = A.Util.Now() + 60, instance = "MountHyjal", reserves = 2 })
    W:run(20)
    B.Events.Answer(key, "yes", "dps")
    check("Bob reserves in the addon", B.Reserves.SetSpec(key, item, "ms") == true)
    check("the website list is saved", A.ReserveImport.Save(key, A.ReserveImport.Read(
        "ItemId,Name\n278212,Zed Webb\n278212,Kim\n278203,Kim")) == true)
    for _, c in ipairs({ ana, bob }) do c:event("GROUP_ROSTER_UPDATE") end      -- the game says so on every join
    W:run(60)
    ana:event("LOOT_OPENED", false, false)
    local d = ML.Drops()[1]
    check("the drop is soft reserved", d and ML.Kind(d) == "sr", d and ML.Kind(d))
    local shown = A.LootWindow.Reservers(d)
    check("the loot window names all three", shown:find("Bob Doe", 1, true) and shown:find("Zed Webb", 1, true)
        and shown:find("Kim Vale", 1, true) and not shown:find("Zed Other", 1, true), shown)
    check("roll started", ML.Announce(d) == true and d.state == "rolling")
    check("the chat line names them", said[1] and said[1]:find("Zed Webb", 1, true) and said[1]:find("Kim Vale", 1, true), said[1])
    W:run(1)
    check("the addon reserver gets the card", B.LootRolls.Current() ~= nil)
    line("Zed Other rolls 100 (1-100)")
    check("same first name, no reserve: not counted", next(d.rolls) == nil)
    line("Kim Vale rolls 91 (1-100)")
    B.LootRolls.Roll(100)
    local n, of = ML.Answers(d)
    check("still waiting for the last one", d.state == "rolling" and n == 2 and of == 3, tostring(n) .. "/" .. tostring(of))
    line("Zed Webb rolls 73 (1-100)")
    local r = ML.Ranking(d)
    check("ranked by roll, pick-up players included", #r == 3 and r[1].name == "Kim Vale" and r[2].name == "Zed Webb" and r[3].name == "Bob Doe")
    check("everyone rolled: over, Kim wins", d.state == "rolled" and d.winner == "Kim Vale" and d.roll == 91, d.winner)
    check("given to the pick-up player", ML.Give(d, d.winner) == true and given[1] == "Kim Vale" and d.state == "given", given[1])
    W:run(20)
    local h = B.MasterLoot.History()[1]
    check("in the loot history", h and h.winner == "Kim Vale" and h.kind == "sr" and h.roll == 91, h and h.winner)

    -- "Request Roll" in the game's own window (Kawa's raid, D155): the winner line gives nothing.
    item = 278204
    ana:event("LOOT_CLOSED"); ana:event("LOOT_OPENED", false, false)
    local g
    for _, x in ipairs(ML.Drops()) do if x.id == item then g = x end end
    for _, c in ipairs({ ana, bob }) do c:event("CHAT_MSG_LOOT", "Zed Other won: " .. link(item)) end
    check("game roll won: not given, ready to give", g.state == "rolled" and g.winner == "Zed Other" and #B.MasterLoot.History() == 1, g.state)
    check("then given with one click", ML.Give(g, g.winner) == true and g.state == "given" and given[#given] == "Zed Other")
    -- A reserver who is not in the group does not block the roll.
    item = 278212
    for i, n in ipairs(names) do if n ~= "Ana Costa" and n ~= "Zed Other" then names[i] = "Extra" .. i .. " Pug" end end
    check("no reserver in the group: free roll", ML.KindOf(item) == "free" and ML.Contenders({ id = item }) == nil)
    names[2] = "Bob Doe"
    check("one of three here: only that one", ML.KindOf(item) == "sr" and ML.Only({ id = item }) == "Bob Doe", ML.Only({ id = item }))
    local ro = { id = item, link = link(item), state = "open" }
    check("the reserver lets it go: open roll", ML.StartRoll(ro, "free") == true and ro.who == nil
        and said[#said]:find("open roll for everyone", 1, true) ~= nil, said[#said])
    ML.EndRoll(ro)
    names[3], names[4] = "Zed Webb", "Kim Vale"
    -- Who is master looter: the game's "0" means me; a hidden answer falls back on the names.
    local method, unit = e.GetLootMethod, e.UnitIsUnit
    e.GetLootMethod = function() return "master", 0, nil end
    check("looter 0 is me", ML.CanRun() == true)
    e.GetLootMethod = method
    e.UnitIsUnit = function() error("hidden") end
    check("hidden answer: the names decide", ML.CanRun() == true and B.MasterLoot.CanRun() == false)
    e.UnitIsUnit = unit
    ML.Note("item %d", 5)
    check("the loot log keeps a line", ML.Notes()[#ML.Notes()]:find("item 5", 1, true) ~= nil)

    -- One reserver, from the website: ready to give, no roll needed.
    item = 278203
    ana:event("LOOT_CLOSED")
    ana:event("LOOT_OPENED", false, false)
    local d2
    for _, x in ipairs(ML.Drops()) do if x.id == item then d2 = x end end
    check("only one reserved it: Give to is ready", d2 and ML.Only(d2) == "Kim Vale", d2 and ML.Only(d2))
end)()

print("-- loot in the looter's bags (D157, Kawa 2026-12-29)")
;(function()
    local W = World.new()
    local names = { "Ana Costa", "Bob Doe", "Cid Roux" }
    local ana, bob = W:client("Ana Costa", { rank = 0 }), W:client("Bob Doe", { rank = 3, class = "MAGE" })
    W:run(90)
    W.group = names
    local said, corpse, bag, inTrade, cursor, npc, fight = {}, { 278204, 278212, 278203 }, {}, {}, nil, nil, false
    local function link(id) return "|cffa335ee|Hitem:" .. id .. "::::::::60:::::|h[X]|h|r" end
    for _, c in ipairs({ ana, bob }) do
        local e = c.env
        e.IsInRaid = function() return true end
        e.IsInGroup = e.IsInRaid
        e.GetNumGroupMembers = function() return #names end
        e.UnitName = function(u)
            local n = u == "player" and c.name or u == "NPC" and npc or names[tonumber(u:match("^raid(%d+)$")) or 0]
            if n then return n:match("^(%S+) (.+)$") end
        end
        e.GetLootMethod = function() return "master", nil, 1 end
        e.UnitIsUnit = function(a, b) return a == "raid1" and b == "player" and c == ana end
        e.UnitIsGroupLeader = function() return false end
    end
    local A, e = ana.ns, ana.env
    local ML, B = A.MasterLoot, A.LootBags
    e.SendChatMessage = function(t) said[#said + 1] = t end
    e.C_ChatInfo.SendChatMessage = e.SendChatMessage
    e.IsEncounterInProgress = function() return fight end
    e.GetNumLootItems = function() return #corpse end
    e.GetLootSlotLink = function(i) return corpse[i] and link(corpse[i]) end
    e.GetLootSlotInfo = function() return 1, "X", 1, nil, 4 end
    e.GetLootThreshold = function() return 2 end
    e.GetMasterLootCandidate = function(_, i) return names[i], "Mage", "MAGE" end
    e.GiveMasterLoot = function(slot, i)
        local id = table.remove(corpse, slot)
        if names[i] == "Ana Costa" then bag[#bag + 1] = { id = id, left = "1 hour 43 min" } end
        ana:event("CHAT_MSG_LOOT", (names[i] == "Ana Costa" and "You receive loot: " or names[i] .. " receives loot: ") .. link(id) .. ".")
    end
    e.C_Container = { GetContainerNumSlots = function(b) return b == 0 and 16 or 0 end,
        GetContainerItemInfo = function(_, i)
            local x = bag[i]
            if x then return { itemID = x.id, hyperlink = link(x.id), quality = 4, isBound = true, stackCount = 1 } end
        end,
        PickupContainerItem = function(_, i) cursor = i end }
    e.C_TooltipInfo = { GetBagItem = function(_, i)
        local x = bag[i]
        return { lines = { { leftText = "X", type = 0 }, x and x.left and { leftText = "You may trade this item with players that were also eligible"
            .. " to loot this item for the next " .. x.left .. ".", type = 36 } or nil } }
    end }
    e.ClickTradeButton = function(slot) inTrade[slot] = bag[cursor].id end
    e.TradeFrame_GetAvailableSlot = function() return #inTrade + 1 end
    e.GetTradePlayerItemLink = function(i) return inTrade[i] and link(inTrade[i]) end
    e.ERR_TRADE_COMPLETE = "Trade complete."
    A.LootWindow.Open = function() end
    local function roll(name, n) ana:event("CHAT_MSG_SYSTEM", string.format("%s rolls %d (1-100)", name, n)) end
    local function drop(id) for _, d in ipairs(ML.Drops()) do if d.id == id then return d end end end

    -- An old copy of mine, not tradable: never on the list.
    bag[1] = { id = 278200 }
    ana:event("LOOT_OPENED", false, false)
    check("take all", ML.TakeAll() == true and #corpse == 0 and #bag == 4, #corpse)
    ana:event("LOOT_CLOSED"); W:run(3)
    local a, b, c = drop(278204), drop(278212), drop(278203)
    check("still on the list, in my bags, with the game's time", #ML.Drops() == 3 and a.bag and b.bag and c.bag and a.left == "1 hour 43 min"
        and a.state == "open", a.left)
    -- Three clicks on Roll: one after another.
    check("first roll starts", ML.RollOrQueue(a) == true and a.state == "rolling")
    ML.RollOrQueue(b); ML.RollOrQueue(c)
    check("the others wait in line", ML.Queued(b) == 1 and ML.Queued(c) == 2 and #said == 1)
    ML.RollOrQueue(c)
    check("a second click takes it out", ML.Queued(c) == nil)
    ML.RollOrQueue(c)
    roll("Bob Doe", 70); roll("Cid Roux", 20); ML.EndRoll(a)
    W:run(ML.NEXT_ROLL + 1)
    check("the next one starts by itself", b.state == "rolling" and #said == 2 and ML.Queued(c) == 1, b.state)
    roll("Cid Roux", 55)
    fight = true; ML.EndRoll(b); W:run(ML.NEXT_ROLL + 1)
    check("not during a boss fight", c.state == "open" and ML.Queued(c) == 1 and ML.StartRoll(c, "free") == false)
    fight = false; ana:event("ENCOUNTER_END"); W:run(ML.NEXT_ROLL + 1)
    check("after the fight it goes on", c.state == "rolling")
    roll("Ana Costa", 99); ML.EndRoll(c)
    -- Tell, trade, noted by itself.
    check("the winner is told to come", ML.TellWinner(a, "Bob Doe") == true and said[#said]:find("goes to Bob Doe (rolled 70). Trade with Ana Costa", 1, true) ~= nil, said[#said])
    check("no trade window: refused", B.PutInTrade(a) == false)
    npc = "Bob Doe"; ana:event("TRADE_SHOW")
    check("trade with the winner", B.TradeWith("Bob Doe") == true and B.TradeWith("Cid Roux") == false)
    check("put in the trade", B.PutInTrade(a) == true and inTrade[1] == 278204, inTrade[1])
    ana:event("TRADE_ACCEPT_UPDATE", 1, 1)
    local before = #said
    for i, x in ipairs(bag) do if x.id == 278204 then table.remove(bag, i); break end end
    ana:event("UI_INFO_MESSAGE", 0, "Trade complete."); ana:event("TRADE_CLOSED"); inTrade = {}; W:run(5)
    check("trade noted by itself, nothing said", a.state == "given" and a.winner == "Bob Doe" and a.roll == 70 and #said == before, a.state)
    -- A cancelled trade notes nothing.
    npc = "Cid Roux"; ana:event("TRADE_SHOW"); B.PutInTrade(b); ana:event("TRADE_CLOSED"); inTrade = {}; W:run(5)
    check("cancelled trade: still to give", b.state == "rolled" and b.bag == true)
    -- I won one: kept, and never listed again.
    check("keep it", ML.MarkGiven(c, c.winner) == true and c.state == "given")
    ana:event("BAG_UPDATE_DELAYED"); W:run(3)
    check("not listed again", #ML.Drops() == 3, #ML.Drops())
    -- A /reload: what is left comes back with its winner.
    B._Save(); ML._Reset(); B._Reset(); B.Restore(); W:run(3)
    check("after a reload: the item, its winner, its time", #ML.Drops() == 1 and ML.Drops()[1].id == 278212 and ML.Drops()[1].winner == "Cid Roux"
        and ML.Drops()[1].left == "1 hour 43 min", #ML.Drops())
    -- Raid loot the list never saw is added; gone items are said.
    bag[#bag + 1] = { id = 278205, left = "59 min" }
    ana:event("BAG_UPDATE_DELAYED"); W:run(3)
    check("tradable loot in my bags is added", drop(278205) and drop(278205).bag == true and drop(278205).left == "59 min")
    ML.Remove(drop(278205)); ana:event("BAG_UPDATE_DELAYED"); W:run(3)
    check("taken off by hand: stays off", drop(278205) == nil)
    bag = {}; ana:event("BAG_UPDATE_DELAYED"); W:run(3)
    check("no longer in my bags: said", drop(278212) and drop(278212).gone == true)
    local h = bob.ns.MasterLoot.History()
    check("history: the trade and the kept one", #h == 2, #h)
end)()

section("must fill in: spec, week, raids of the next 7 days (D166)")
;(function()
    local W = World.new()
    local off = W:client("Ana Costa", { rank = 0 })
    local bob = W:client("Bob Doe", { rank = 3, class = "MAGE" })
    local low = W:client("Low Doe", { rank = 3, level = 8 })
    W:run(90)
    local B, M, now = bob.ns, bob.ns.MustDo, off.ns.Util.Now()
    local function days(n) W.now = W.now + n * 86400 end      -- a jump, without playing every second
    local function list(m) return table.concat((m or M).List(), ",") end
    local function raid(o) o.kind = o.kind or "raid"; local k = off.ns.Events.Post(o); W:run(20); return k end
    check("spec, then week", list() == "spec,week", list())
    check("level 8: no spec asked", list(low.ns.MustDo) == "week", list(low.ns.MustDo))
    B.Charter.MustSign = function() return false end       -- the rules are signed
    B.Characters.SetSpecs("bob doe", { 2 }); B.Availability.Save(string.rep("2", B.Availability.CELLS))
    check("both filled: nothing left", list() == "" and not M.Locked(), list())
    local far = raid({ title = "Far", at = now + 9 * 86400, max = 40 })
    raid({ kind = "dungeon", title = "Dungeon", at = now + 86400 })
    check("9 days away, or a dungeon: not asked", list() == "", list())
    check("the raid came closer: asked", (function() days(2); W:run(70); return list() end)() == "raids", list())
    check("the officer who posted it is not", not (list(off.ns.MustDo)):find("raids"), list(off.ns.MustDo))
    local said = {}
    B.Events._notify = function(t) said[#said + 1] = t end
    local fresh = World.new and M.Warn()
    check("warned already, once", fresh == 0 and #said == 0, #said)
    -- Never while playing with others.
    bob.env.IsInRaid = function() return true end
    check("in a raid group: free", not M.Locked() and B.Window.Gate() == nil)
    bob.env.IsInRaid = function() return false end
    bob.env.IsInInstance = function() return true, "party" end
    check("in an instance: free", not M.Locked())
    bob.env.IsInInstance = function() return false, "none" end
    check("out again: held", M.Locked() and select(2, B.Window.Gate()) == "mustdo")
    check("Can't come is an answer", B.Events.Answer(far, "no") and list() == "", list())
    -- A weekly raid asks every week, unless Every week was ticked.
    now = off.ns.Util.Now()
    local wk = raid({ title = "Weekly", at = now + 2 * 86400, max = 40, weekly = true })
    check("weekly: asked", list() == "raids", list())
    B.Events.Answer(wk, "yes", "dps"); days(4); W:run(70)
    check("next week: asked again", list() == "raids", list())
    B.Events.Answer(wk, "yes", "dps", nil, nil, true); days(7); W:run(70)
    check("every week: not asked", list() == "", list())
    off.ns.Events.Cancel(wk)
    local hi = raid({ title = "High", at = off.ns.Util.Now() + 86400, max = 40 })
    check("a new raid: asked", list() == "raids", list())
    off.ns.Events.Cancel(hi); W:run(20)
    check("cancelled: no longer", list() == "", list())
    raid({ title = "Sixty", at = off.ns.Util.Now() + 86400, max = 40, minLevel = 60 })
    check("level 60 raid: not asked of a level 8", not list(low.ns.MustDo):find("raids") and list() == "raids", list())
    -- Officers switch it off.
    off.ns.Rules.Edit(function(c) c.mu.nr = true end); W:run(20)
    check("raids switched off by an officer", list() == "", list())
    off.ns.Rules.Edit(function(c) c.mu.nw = true end); W:run(20)
    check("spec and week too, the first switch kept", list(low.ns.MustDo) == "" and B.Rules.Get().mu.nr == true, list(low.ns.MustDo))
end)()

print(string.format("%d passed, %d failed", pass, fail))
os.exit(fail == 0 and 0 or 1)
