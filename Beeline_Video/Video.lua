-- QuestTube uses the game UI. Beeline supplies optional route information.
local _, my = ...
local ns = type(Beeline) == "table" and Beeline or {}
local C = { gold = {1, .81, .38}, text = {1, 1, 1}, sub = {.80, .83, .88} }
local function label(parent, font, color)
  local text = parent:CreateFontString(nil, "OVERLAY", font)
  text:SetTextColor(unpack(color))
  text:SetJustifyH("LEFT")
  return text
end

local function button(parent, title, width, height, onClick)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(width, height)
  b:SetText(title)
  b:SetScript("OnClick", onClick)
  return b
end

local V = {}
ns.Video = V
V.SEARCH = "https://www.youtube.com/results?search_query="

-- a plain value from the game (Forever hides some answers as secret values: those count as none)
local function plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) end
local function call(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, a, b, c, d, e, f, g, h = pcall(fn, ...)
  if not ok then return nil end
  return a, b, c, d, e, f, g, h
end
local function quest(q) q = tonumber(q); return q and q > 0 and math.floor(q) or nil end

function V.Say(msg) DEFAULT_CHAT_FRAME:AddMessage("|cffffd25aQuestTube|r " .. tostring(msg)) end

---------------------------------------------------------------------------------------------------------------
-- the quest: its name and its link

-- the quest's name: the game's (the client's language), else the route's (English), else Questie's
local function questieName(q)
  local loader = rawget(_G, "QuestieLoader")
  if type(loader) ~= "table" or type(loader.ImportModule) ~= "function" then return nil end
  local ok, db = pcall(loader.ImportModule, loader, "QuestieDB")
  if not ok or type(db) ~= "table" then return nil end
  local n = call(db.QueryQuestSingle, q, "name")
  return type(n) == "string" and n ~= "" and n or nil
end
local function gameName(q)
  local t = call(C_QuestLog and C_QuestLog.GetTitleForQuestID, q)
  return plain(t) and type(t) == "string" and t ~= "" and t or nil
end
local function routeName(q)
  local t = call(ns.Engine and ns.Engine.QuestName, q)
  if type(t) ~= "string" or t == "" or t:find("^quest %d+$") then return nil end
  return t
end
function V.Name(q)
  q = quest(q)
  if not q then return nil end
  -- (a client in another language: the route's English name finds more videos than the game's own)
  if ns.ENGLISH == false then return routeName(q) or gameName(q) or questieName(q) end
  return gameName(q) or routeName(q) or questieName(q)
end

-- for the address: letters, digits and -._~ as they are, a space as +, the rest as %XX
local function encode(s)
  s = tostring(s or ""):gsub("[^%w%-%._~ ]", function(ch) return string.format("%%%02X", ch:byte()) end)
  return (s:gsub(" ", "+"))
end
-- the YouTube search for the quest: its name and its ID
function V.SearchURL(q, name)
  local words = "wow classic " .. (name and (name .. " quest ") or "quest ") .. q
  return V.SEARCH .. encode(words)
end
-- a direct link from Links.lua (only a real address)
function V.Direct(q)
  local u = my.LINKS and my.LINKS[q]
  return type(u) == "string" and u:find("^https?://") and u or nil
end

---------------------------------------------------------------------------------------------------------------
-- which quest is being looked at

-- the quest log's selected quest: Forever's C_QuestLog (Pretty Wide Quest Log selects through it too), else the
-- older log's selection (its 8th answer is the quest ID)
function V.Selected()
  local q = call(C_QuestLog and C_QuestLog.GetSelectedQuest)
  if plain(q) and quest(q) then return quest(q) end
  local i = call(GetQuestLogSelection)
  if plain(i) and type(i) == "number" and i > 0 then
    local _, _, _, header, _, _, _, id = call(GetQuestLogTitle, i)
    if not header and plain(id) and quest(id) then return quest(id) end
  end
end
-- the quest giver window's quest (0 on its greeting page: none)
function V.Giver()
  local q = call(GetQuestID)
  return plain(q) and quest(q) or nil
end
-- the card's quest: the step it shows, else the next step that has one
function V.Card()
  local list = BeelineData and BeelineData.steps
  local i = call(ns.Engine and ns.Engine.Shown)
  if type(list) ~= "table" or type(i) ~= "number" then return nil end
  for k = i, math.min(i + 5, #list) do
    local s = list[k]
    if type(s) == "table" and quest(s.q) then return quest(s.q) end
  end
end

---------------------------------------------------------------------------------------------------------------
-- the window: the link selected, ready for Ctrl+C

local f
local function build()
  f = CreateFrame("Frame", "BeelineVideo", UIParent)
  f:SetSize(470, 132); f:SetPoint("CENTER", 0, 140)
  f:SetFrameStrata("DIALOG")
  f:EnableMouse(true)
  f:SetClampedToScreen(true)
  local background = f:CreateTexture(nil, "BACKGROUND")
  background:SetAllPoints()
  background:SetColorTexture(.06, .09, .12, .98)
  f.title = label(f, "GameFontNormalLarge", C.gold); f.title:SetPoint("TOPLEFT", 14, -12); f.title:SetText("QuestTube by Luttinen")
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", 0, 0)
  -- the other link: the search, or the video (shown only for a quest with a direct link)
  f.other = button(f, "Haku", 70, 20, function() V.Show(f.q, not f.searching, true) end)
  f.other:SetPoint("TOPRIGHT", close, "TOPLEFT", -6, 0)
  f.quest = label(f, "GameFontHighlight", C.text); f.quest:SetPoint("TOPLEFT", 14, -38); f.quest:SetPoint("RIGHT", -14, 0)
  f.quest:SetWordWrap(false)
  local box = CreateFrame("Frame", nil, f)
  box:SetPoint("TOPLEFT", 12, -58); box:SetPoint("RIGHT", -12, 0); box:SetHeight(26)
  local bg = box:CreateTexture(nil, "BACKGROUND"); bg:SetTexture("Interface\\Buttons\\WHITE8X8"); bg:SetAllPoints(); bg:SetVertexColor(1, 1, 1, 0.07)
  local edge = box:CreateTexture(nil, "BORDER"); edge:SetTexture("Interface\\Buttons\\WHITE8X8"); edge:SetHeight(1)
  edge:SetPoint("BOTTOMLEFT"); edge:SetPoint("BOTTOMRIGHT"); edge:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 0.6)
  f.edit = CreateFrame("EditBox", nil, box)
  f.edit:SetPoint("TOPLEFT", 6, 0); f.edit:SetPoint("BOTTOMRIGHT", -6, 0)
  f.edit:SetAutoFocus(false); f.edit:SetFontObject(ChatFontNormal); f.edit:SetMaxLetters(0)
  f.edit:SetScript("OnEscapePressed", function() f:Hide() end)
  f.edit:SetScript("OnEnterPressed", function() f:Hide() end)
  -- read-only: typing puts the link back, selected
  f.edit:SetScript("OnTextChanged", function(self, user) if user then self:SetText(f.url or ""); self:HighlightText() end end)
  f.edit:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
  f.edit:SetScript("OnMouseUp", function(self) self:HighlightText() end)
  -- copied (Ctrl+C): a line in chat, and the window goes once the copy is done
  f.edit:SetScript("OnKeyUp", function(_, key)
    if key == "C" and IsControlKeyDown() then
      V.Say("linkki kopioitu - liitä se selaimen osoiteriville (Ctrl+V).")
      f:Hide()
    end
  end)
  f.help = label(f, "GameFontHighlightSmall", C.sub); f.help:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 2, -8); f.help:SetPoint("RIGHT", -14, 0)
  f.help:SetJustifyH("LEFT")
  f:SetScript("OnHide", function() f.edit:ClearFocus() end)
end

-- A short-lived strip in the visible game frame carries only the quest ID,
-- search choice and click count to the local JARVIS panel. Shift-click keeps
-- the original copy dialog available when the panel helper isn't running.
local marker, clickCount
local function sendToJarvis(q, search)
  if q >= 8388608 then return false end
  if not marker then
    marker = CreateFrame("Frame", nil, UIParent)
    marker:SetFrameStrata("TOOLTIP")
    marker:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 14, -28)
    marker:SetSize(104, 10)
    marker.cells = {}
    for i = 1, 13 do
      local cell = marker:CreateTexture(nil, "OVERLAY")
      cell:SetSize(8, 10)
      cell:SetPoint("TOPLEFT", marker, "TOPLEFT", (i - 1) * 8, 0)
      marker.cells[i] = cell
    end
    marker:EnableMouse(false)
  end
  local function rgb(i, r, g, b)
    marker.cells[i]:SetColorTexture(r / 255, g / 255, b / 255, 1)
  end
  rgb(1, 238, 33, 194)
  rgb(2, 40, 220, 236)
  rgb(3, 243, 184, 28)
  clickCount = ((clickCount or 0) + 1) % 256
  local packed = q * 2 + (search and 1 or 0)
  local a = math.floor(packed / 65536)
  local b = math.floor(packed / 256) % 256
  local c = packed % 256
  local values = {a, b, c, clickCount, (a + b + c + clickCount + 91) % 256}
  for i, value in ipairs(values) do
    for j, n in ipairs({math.floor(value / 16), value % 16}) do
      rgb(3 + (i - 1) * 2 + j, n >= 8 and 208 or 48,
        n % 8 >= 4 and 208 or 48, 40 + 56 * (n % 4))
    end
  end
  local sent = clickCount
  marker:Show()
  C_Timer.After(1.5, function() if clickCount == sent then marker:Hide() end end)
  return true
end

-- the window for quest q; search: the YouTube search even when the quest has a direct link
function V.Show(q, search, copyOnly)
  q = quest(q)
  if not q then V.Say("ei questia - valitse quest quest logista tai puhu questin antajalle."); return end
  if BeelineVideoPanelEnabled and not copyOnly and sendToJarvis(q, search) then
    if f then f:Hide() end
    return
  end
  if not f then build() end
  local name = V.Name(q)
  local direct = V.Direct(q)
  local url = (direct and not search) and direct or V.SearchURL(q, name)
  f.q, f.url, f.searching = q, url, not (direct and not search)
  f.quest:SetText(string.format("%s |cff8f99ad(ID %d)|r", name or "Quest", q))
  if direct then
    f.other:Show(); f.other:SetText(f.searching and "Video" or "Haku")
  else f.other:Hide() end
  f.help:SetText((f.searching and "YouTube-haku questin nimellä. " or "Suora video tälle questille. ")
    .. "Ctrl+C kopioi linkin, liitä se selaimeen (Ctrl+V).")
  f:Show(); f:Raise()
  f.edit:SetText(url); f.edit:SetFocus(); f.edit:HighlightText(); f.edit:SetCursorPosition(0); f.edit:HighlightText()
  return url
end

---------------------------------------------------------------------------------------------------------------
-- the buttons: one on each quest window, its quest read when clicked (a hover names it)

local function videoButton(parent, getQuest)
  local b = button(parent, "YouTube", 66, 18, function(self) V.Show(self.getQuest(), false, IsShiftKeyDown()) end)
  b.getQuest = getQuest
  b:SetFrameLevel(parent:GetFrameLevel() + 20)
  b:HookScript("OnEnter", function(self)
    local q = self.getQuest()
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("Suoritusvideo YouTubessa", 1, 1, 1, 1, true)
    if q then GameTooltip:AddLine(string.format("%s (ID %d)", V.Name(q) or "Quest", q), C.gold[1], C.gold[2], C.gold[3], true)
    else GameTooltip:AddLine("Valitse ensin quest.", C.sub[1], C.sub[2], C.sub[3], true) end
    GameTooltip:AddLine("Klikkaa: quest-video. Shift-klikkaus: kopioitava linkki.", C.sub[1], C.sub[2], C.sub[3], true)
    GameTooltip:Show()
  end)
  return b
end

V.buttons = {}
-- Pretty Wide Quest Log's own window: in its header, left of the quest count
local function onPrettyWide()
  local log = rawget(_G, "PrettyWideQuestLogFrame")
  if type(log) ~= "table" or V.buttons.pwql then return end
  local b = videoButton(log, V.Selected)
  b:SetPoint("RIGHT", log, "TOPRIGHT", -150, -53)
  V.buttons.pwql = b
end
-- the game's quest log (when Pretty Wide Quest Log isn't there): the world map's quest details, or the classic log
local function onGameLog()
  local details = rawget(_G, "QuestMapFrame") and QuestMapFrame.DetailsFrame
  if type(details) == "table" and details.GetObjectType and not V.buttons.map then
    local b = videoButton(details, V.Selected)
    b:SetPoint("TOPRIGHT", details, "TOPRIGHT", -8, -6)
    V.buttons.map = b
  end
  local classic = rawget(_G, "QuestLogFrame")
  if type(classic) == "table" and classic.GetObjectType and not V.buttons.log then
    local b = videoButton(classic, V.Selected)
    b:SetPoint("TOPRIGHT", classic, "TOPRIGHT", -90, -48)
    V.buttons.log = b
  end
end
-- the quest giver's window: its title bar, for the quest it shows (a greeting page shows none)
local function onGiver()
  local qf = rawget(_G, "QuestFrame")
  if type(qf) ~= "table" or not qf.GetObjectType or V.buttons.giver then return end
  local b = videoButton(qf, V.Giver)
  b:SetPoint("TOPRIGHT", qf, "TOPRIGHT", -30, -30)
  V.buttons.giver = b
  local function update() b:SetShown(V.Giver() ~= nil) end
  qf:HookScript("OnShow", update)
  local ev = CreateFrame("Frame")
  for _, e in ipairs({ "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE", "QUEST_GREETING" }) do pcall(ev.RegisterEvent, ev, e) end
  ev:SetScript("OnEvent", update)
end

local function place()
  pcall(onPrettyWide); pcall(onGameLog); pcall(onGiver)
end
place()
-- (an addon or the game's own frames that load later: placed again then)
local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED"); loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function() place() end)

---------------------------------------------------------------------------------------------------------------
-- /bee video [questID]: the quest log's selected quest, else the card's

local function command(arg)
  local m = (arg or ""):lower():match("^%s*(.-)%s*$")
  if m == "panel" then
    BeelineVideoPanelEnabled = not BeelineVideoPanelEnabled
    V.Say(BeelineVideoPanelEnabled and "Videopaneeli käytössä." or "Kopioitava linkki käytössä.")
    return
  end
  if m ~= "" and not m:match("^%d+$") then
    V.Say("/questtube [questID]  |  /questtube panel")
    return
  end
  local giver = rawget(_G, "QuestFrame")
  local q = quest(m) or (giver and giver:IsShown() and V.Giver()) or V.Selected() or V.Card()
  V.Show(q)
end

SLASH_QUESTTUBE1 = "/questtube"
SlashCmdList.QUESTTUBE = command
local beeSlash = SlashCmdList.BEELINE
if type(beeSlash) == "function" then
  SlashCmdList.BEELINE = function(msg)
    local m = (msg or ""):lower():match("^%s*(.-)%s*$")
    if m == "videopanel" then return command("panel") end
    if m == "video" then return command("") end
    local id = m:match("^video%s+(%d+)$")
    if id then return command(id) end
    return beeSlash(msg)
  end
end
