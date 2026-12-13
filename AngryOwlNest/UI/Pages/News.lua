----------------------------------------------------------------------
-- Angry Owl Nest - Guild news on screen (D56)
--   * the login card (UI/Toast.lua): "Guild news - open the Nest";
--   * the news window: covers the whole panel when the Nest opens on an
--     unread post; "Close" marks it read. Today's guild events under it;
--   * Guild > News: the post to read again; officers write it there.
----------------------------------------------------------------------
local _, ns = ...
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local News = ns.News
local NewsView = {}
ns.NewsView = NewsView

-- Post body as one text: title line, date and author, the lines, today's events.
local function bodyText(n)
    local info = ns.Players.CharInfo(n.by) or {}
    local parts = { Theme.Hex("muted", ns.Util.Day(n.u, true) .. "  " .. ns.Util.Clock(n.u)
        .. "  -  " .. (info.name or n.by)), "", table.concat(n.lines, "\n") }
    local today = News.TodayEvents()
    if #today > 0 then
        parts[#parts + 1] = "\n" .. Theme.Hex("gold", L["Today in the guild"])
        for _, e in ipairs(today) do
            parts[#parts + 1] = ns.Util.Clock(e.at) .. "   " .. e.title
        end
    end
    return table.concat(parts, "\n")
end
NewsView._BodyText = bodyText

local cover
local function buildCover(win)
    local f = CreateFrame("Frame", nil, win)
    f:SetPoint("TOPLEFT", 8, -8)
    f:SetPoint("BOTTOMRIGHT", -8, 8)
    f:SetFrameLevel((win:GetFrameLevel() or 1) + 60)
    f:EnableMouse(true)                       -- the panel underneath cannot be clicked
    if f.EnableMouseWheel then f:EnableMouseWheel(true) end
    W.Box(f, "surface", "gold", "lg")
    local owl = f:CreateTexture(nil, "ARTWORK")
    owl:SetTexture(ns.Brand.emblem)
    owl:SetSize(64, 64)
    owl:SetPoint("TOP", 0, -24)
    local kicker = W.Text(f, "label", "goldPale", "CENTER")
    kicker:SetPoint("TOP", owl, "BOTTOM", 0, -6)
    kicker:SetText(L["GUILD NEWS"])
    f.title = W.Text(f, "display", "gold", "CENTER")
    f.title:SetPoint("TOP", kicker, "BOTTOM", 0, -6)
    f.title:SetPoint("LEFT", 40, 0)
    f.title:SetPoint("RIGHT", -40, 0)
    local rule = W.Rule(f, "gold")
    rule:SetPoint("TOP", f.title, "BOTTOM", 0, -12)
    rule:SetWidth(420)
    local close = W.Button(f, L["Close"], "primary", function()
        News.MarkRead()
        f:Hide()
    end)
    close:SetSize(240, 34)
    close:SetPoint("BOTTOM", 0, 24)
    f.close = close
    f.text = W.ScrollText(f, "reading", "CENTER")
    f.text:SetPoint("TOP", rule, "BOTTOM", 0, -16)
    f.text:SetPoint("LEFT", 90, 0)
    f.text:SetPoint("RIGHT", -110, 0)
    f.text:SetPoint("BOTTOM", close, "TOP", 0, 18)
    f:Hide()
    return f
end

-- The window just opened (or the card was clicked): cover it if a post is unread.
function NewsView.Check(win)
    local n = News.Unread()
    if not n then
        if cover then cover:Hide() end
        return false
    end
    cover = cover or buildCover(win)
    cover.title:SetText(n.title or L["Guild news"])
    cover.text:SetText(bodyText(n))
    cover:Show()
    return true
end

function NewsView.Covering() return cover ~= nil and cover:IsShown() end

-- The login card. A click opens the Nest, on the news.
ns.Bus.On("News.Remind", function()
    if not ns.Toast then return end
    ns.Toast.Show(L["Guild news"], L["The officers posted news. Click here or type /nest to read it."], function()
        local win = ns.Window.CurrentFrame and ns.Window.CurrentFrame()
        if win and win:IsShown() then
            if not ns.Window.Gate() then NewsView.Check(win) end    -- never over the first-open steps (D64)
        else
            ns.Window.Toggle()
        end
    end)
end)

----------------------------------------------------------------------
-- Guild > News
----------------------------------------------------------------------
local ui = {}

local function fill()
    if not ui.read then return end
    local n = News.Get()
    ui.head:SetText(n and (n.title or L["Guild news"]) or L["Guild news"])
    ui.read:SetText(n and bodyText(n) or Theme.Hex("muted", L["No news yet. Officers post it here."]))
    local officer = News.CanPost()
    ui.side:SetShown(officer)
end

local function build(page)
    local side = CreateFrame("Frame", nil, page)
    side:SetPoint("TOPRIGHT", -16, -10)
    side:SetPoint("BOTTOMRIGHT", -16, 10)
    side:SetWidth(380)
    ui.side = side
    local st = W.Text(side, "title", "gold")
    st:SetPoint("TOPLEFT")
    st:SetText(L["Post the news (officers)"])
    local hint = W.Text(side, "small", "inkMuted")
    hint:SetPoint("TOPLEFT", st, "BOTTOMLEFT", 0, -4)
    hint:SetPoint("RIGHT")
    hint:SetWordWrap(true)
    hint:SetText(L["Every member sees it once: a card at login, then over the panel when they open the Nest. A new post replaces the old one."])
    ui.title = W.Input(side, L["Title (optional)"], 380)
    ui.title:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", 0, -10)
    if ui.title.SetMaxLetters then ui.title:SetMaxLetters(News.TITLE_MAX) end
    local postBtn
    ui.area = W.TextArea(side, News.TEXT_MAX)
    ui.area:SetPoint("TOPLEFT", ui.title, "BOTTOMLEFT", 0, -8)
    ui.area:SetPoint("RIGHT")
    ui.area:SetPoint("BOTTOM", 0, 70)
    ui.status = W.Text(side, "small", "inkMuted")
    ui.status:SetPoint("BOTTOMLEFT", 0, 46)
    ui.status:SetPoint("RIGHT")
    postBtn = W.Button(side, L["Post the news"], "primary", function()
        local ok, err = News.Post(ui.title:GetText(), ui.area:GetText())
        if ok then
            ui.area:SetText("")
            ui.title:SetText("")
            ui.status:SetText(Theme.Hex("success", L["Posted. Members see it next time they open the Nest."]))
        else
            ui.status:SetText(Theme.Hex("red", L[err] or err))
        end
        fill()
    end)
    postBtn:SetSize(200, 30)
    postBtn:SetPoint("BOTTOMLEFT", 0, 6)

    local left = CreateFrame("Frame", nil, page)
    left:SetPoint("TOPLEFT", 16, -10)
    left:SetPoint("BOTTOM", 0, 10)
    left:SetPoint("RIGHT", side, "LEFT", -24, 0)
    ui.left = left
    ui.head = W.Text(left, "display", "gold")
    ui.head:SetPoint("TOPLEFT")
    ui.head:SetPoint("RIGHT")
    ui.read = W.ScrollText(left, "reading")
    ui.read:SetPoint("TOPLEFT", ui.head, "BOTTOMLEFT", 0, -12)
    ui.read:SetPoint("BOTTOMRIGHT", -20, 0)
    ns.Bus.On("News.Changed", function() if page:IsShown() then fill() end end)
end

local function show()
    fill()
    -- Without the officer column, the post takes the whole page.
    ui.left:SetPoint("RIGHT", News.CanPost() and ui.side or ui.left:GetParent(), News.CanPost() and "LEFT" or "RIGHT",
        News.CanPost() and -24 or -16, 0)
end

ns.Window.AddPage({ section = "guild", key = "news", title = "News", order = 2, build = build, show = show })
