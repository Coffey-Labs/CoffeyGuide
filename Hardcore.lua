-- Coffey's Leveling Guide: Hardcore mode (WoW Forever Hardcore, from February 2027).
--
-- A Hardcore character gets the same route with three changes:
--  * plan rows marked hc = "skip" are left out (and rows marked hcOnly = true are put in);
--  * rows marked hc = "warn" (with hcWhy, a short reason) get a warning in the tracker;
--  * a kill, collect or use row whose quest is more than ns.db.hcMargin levels above you gets a
--    warning too (quest levels come from Data/questinfo.lua).
-- Rows are only hidden, never moved, so saved ticks (by raw row number) stay where they were.
--
-- Detection: the game's own answer when the client has one, else the player's choice. On the
-- 1.60.2 PTR (Dec 2026) C_GameRules.IsHardcoreActive() is true on a Hardcore character, the
-- HardcoreRuleset game rule is on and the Soul of Iron buff (364001) is there; those are tried in
-- that order. What the client has is saved in CoffeyGuideCharDB.hcDiag (/cguide hardcore diag).
-- ns.char.hardcore: nil = automatic, true = on, false = off.
local ADDON, ns = ...

ns.Hardcore = {}
local H = ns.Hardcore

-- Each candidate returns true/false when the client knows, nil when it doesn't.
local CANDIDATES = {
  { "C_GameRules.IsHardcoreActive", function()
      return C_GameRules and C_GameRules.IsHardcoreActive and C_GameRules.IsHardcoreActive()
    end },
  -- Seen on the 1.60.2 PTR as well: the HardcoreRuleset game rule and the Soul of Iron buff.
  { "game rule HardcoreRuleset", function()
      local id = Enum and type(Enum.GameRule) == "table" and Enum.GameRule.HardcoreRuleset
      if not (id and C_GameRules and C_GameRules.IsGameRuleActive) then return nil end
      return C_GameRules.IsGameRuleActive(id)
    end },
  { "buff Soul of Iron", function()
      if not (C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID) then return nil end
      if C_UnitAuras.GetPlayerAuraBySpellID(364001) then return true end
      return nil   -- no buff: can't tell (it may not be on yet at login)
    end },
  { "C_GameRules.GetActiveGameMode", function()
      local mode = Enum and Enum.GameMode and Enum.GameMode.Hardcore
      if not (mode and C_GameRules and C_GameRules.GetActiveGameMode) then return nil end
      return C_GameRules.GetActiveGameMode() == mode
    end },
  { "C_Seasons.GetActiveSeason", function()
      local id = Enum and Enum.SeasonID and Enum.SeasonID.Hardcore
      if not (id and C_Seasons and C_Seasons.GetActiveSeason) then return nil end
      return C_Seasons.GetActiveSeason() == id
    end },
}

local detected, detectedBy
function H.Detect()
  detected, detectedBy = nil, nil
  for _, c in ipairs(CANDIDATES) do
    local ok, v = pcall(c[2])
    if ok and v ~= nil then detected, detectedBy = v and true or false, c[1]; return detected, detectedBy end
  end
  return nil
end

-- What the game says (true/false, or nil when it can't tell) and which API said it.
function H.Detected() return detected, detectedBy end

function H.Active()
  local c = ns.char
  if c and c.hardcore ~= nil then return c.hardcore end
  return detected == true
end
ns.IsHardcore = H.Active

-- "auto", "on" or "off", for the settings picker.
function H.Choice()
  local v = ns.char and ns.char.hardcore
  if v == nil then return "auto" end
  return v and "on" or "off"
end

function H.SetChoice(v)
  if not ns.char then return end
  if v == "on" then ns.char.hardcore = true elseif v == "off" then ns.char.hardcore = false else ns.char.hardcore = nil end
  ns.Invalidate()
  ns.Fire("HardcoreChanged", H.Active())
  ns.Fire("Refresh")
end

function H.Margin()
  local m = ns.db and ns.db.hcMargin
  return type(m) == "number" and m or 1
end

local function QuestLevel(id)
  local x = id and ns.QUEST_XP and ns.QUEST_XP[id]
  return x and x[1]
end
H.QuestLevel = QuestLevel

local RISKY_ACT = { kill = true, collect = true, use = true }

-- The warning for a plan row in Hardcore, or nil: the data's own (hc = "warn"), then a quest
-- that is too far above your level.
function H.RowWarning(s)
  if not (s and H.Active()) then return nil end
  if s.hc == "warn" then return s.hcWhy or "risky for a Hardcore character" end
  if RISKY_ACT[s.act] and s.quest then
    local ql = QuestLevel(s.quest[2])
    local lvl = ns.player.level or 1
    if ql and ql > lvl + H.Margin() then
      return ("a level %d quest, and you're %d"):format(ql, lvl)
    end
  end
end

-- What the client has, saved for checking on the PTR (/cguide hardcore).
local function Names(t)
  local out = {}
  if type(t) == "table" then for k in pairs(t) do out[#out + 1] = tostring(k) end end
  table.sort(out)
  return table.concat(out, ",")
end

function H.Diagnose()
  local d = { when = time and time() or 0, build = GetBuildInfo and select(1, GetBuildInfo()) or "?" }
  d.C_GameRules = Names(C_GameRules)
  d.C_Seasons = Names(C_Seasons)
  d.GameMode = Enum and Names(Enum.GameMode) or ""
  d.SeasonID = Enum and Names(Enum.SeasonID) or ""
  d.results = {}
  for _, c in ipairs(CANDIDATES) do
    local ok, v = pcall(c[2])
    d.results[c[1]] = not ok and ("error: " .. tostring(v)) or (v == nil and "n/a" or tostring(v))
  end
  if C_GameRules and C_GameRules.GetActiveGameMode then
    local ok, v = pcall(C_GameRules.GetActiveGameMode)
    d.activeGameMode = ok and tostring(v) or "error"
  end
  -- The realm, in case Hardcore turns out to be its own realm and that's the better check.
  local function try(f, ...) if type(f) ~= "function" then return nil end local ok, v = pcall(f, ...); return ok and v or nil end
  d.realm = try(GetRealmName)
  d.realmNormalized = try(GetNormalizedRealmName)
  d.realmID = try(GetRealmID)
  local guid = try(UnitGUID, "player")
  d.guidServer = guid and guid:match("^Player%-(%d+)%-") or nil
  d.region = try(GetCurrentRegionName)
  d.project = WOW_PROJECT_ID
  local bn = C_BattleNet and guid and try(C_BattleNet.GetAccountInfoByGUID, guid)
  local ga = type(bn) == "table" and bn.gameAccountInfo
  if type(ga) == "table" then
    d.bnRealm, d.bnRealmID, d.bnRichPresence = ga.realmDisplayName, ga.realmID, ga.richPresence
  end
  -- Game rules (C_GameRules.IsGameRuleActive by Enum.GameRule) and the current game mode's record:
  -- where Self-Found may show up when it isn't a buff.
  d.gameRules = {}
  if Enum and type(Enum.GameRule) == "table" and C_GameRules and C_GameRules.IsGameRuleActive then
    for name, id in pairs(Enum.GameRule) do
      local ok, v = pcall(C_GameRules.IsGameRuleActive, id)
      d.gameRules[tostring(name)] = ok and tostring(v) or "error"
    end
  end
  d.gameModeRecordID = C_GameRules and try(C_GameRules.GetCurrentGameModeRecordID)
  local info = C_GameRules and try(C_GameRules.GetCurrentGameModeDisplayInfo)
  if type(info) == "table" then
    local parts = {}
    for k, v in pairs(info) do parts[#parts + 1] = tostring(k) .. "=" .. tostring(v) end
    table.sort(parts)
    d.gameModeInfo = table.concat(parts, "; ")
  end
  if ns.SelfFound then ns.SelfFound.Diagnose(d) end
  if ns.char then ns.char.hcDiag = d end
  return d
end

function H.Slash(arg)
  arg = (arg or ""):lower()
  if arg == "on" or arg == "off" or arg == "auto" then
    H.SetChoice(arg)
  elseif arg ~= "" and arg ~= "diag" then
    ns.Print("/cguide hardcore [on | off | auto | diag]")
    return
  end
  local got, by = H.Detect()
  local d = H.Diagnose()
  ns.Print(("Hardcore mode: %s (%s)."):format(H.Active() and "on" or "off",
    H.Choice() == "auto" and "automatic" or "your choice"))
  ns.Print("The game says: " .. (got == nil and "can't tell" or (got and "Hardcore" or "not Hardcore"))
    .. (by and (" (" .. by .. ")") or ""))
  if arg == "diag" then
    ns.Print("C_GameRules: " .. (d.C_GameRules ~= "" and d.C_GameRules or "none"))
    ns.Print("C_Seasons: " .. (d.C_Seasons ~= "" and d.C_Seasons or "none"))
    if d.GameMode ~= "" then ns.Print("Enum.GameMode: " .. d.GameMode) end
    if d.SeasonID ~= "" then ns.Print("Enum.SeasonID: " .. d.SeasonID) end
    ns.Print(("Realm: %s (%s), realm ID %s, server %s, region %s, project %s"):format(tostring(d.realm),
      tostring(d.realmNormalized), tostring(d.realmID), tostring(d.guidServer), tostring(d.region), tostring(d.project)))
    if d.bnRealm or d.bnRichPresence then
      ns.Print(("Battle.net: %s (ID %s) %s"):format(tostring(d.bnRealm), tostring(d.bnRealmID), tostring(d.bnRichPresence or "")))
    end
    ns.Print("Self-Found: " .. tostring(d.selfFound) .. (d.selfFoundBy and (" (" .. d.selfFoundBy .. ")") or ""))
    local api = {}
    for k, v in pairs(d.selfFoundApi or {}) do api[#api + 1] = k .. "=" .. v end
    table.sort(api)
    if #api > 0 then ns.Print("C_GameRules Self-Found: " .. table.concat(api, ", ")) end
    ns.Print("Buffs: " .. (#(d.buffs or {}) > 0 and table.concat(d.buffs, ", ") or "none"))
    local on = {}
    for k, v in pairs(d.gameRules or {}) do if v == "true" then on[#on + 1] = k end end
    table.sort(on)
    ns.Print("Game rules on: " .. (#on > 0 and table.concat(on, ", ") or "none"))
    if d.gameModeInfo then ns.Print("Game mode " .. tostring(d.gameModeRecordID) .. ": " .. d.gameModeInfo) end
    ns.Print("Saved in CoffeyGuideCharDB.hcDiag.")
  end
end

ns.On("Login", function()
  local before = H.Active()
  H.Detect()
  H.Diagnose()
  if H.Active() ~= before then ns.Invalidate() end
end)
