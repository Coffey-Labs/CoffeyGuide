-- Coffey's Leveling Guide: the box spec profiles go in and out through (see Specs.lua). One text box
-- for copying a spec out, pasting one in, and editing either; the line under it says what's wrong, or
-- what saving will do.
local _, ns = ...
local UI = ns.UI
local Specs = ns.Specs
local box

local HINTS = {
  export = "Ctrl+C copies this. Paste it into a text file to keep it, or send it to a friend. You can also change it here and save it as your own.",
  import = "Open the spec's file, copy all of it, and paste it here with Ctrl+V. Or write your own below: one line per level, or run of levels.",
}

-- What the text is right now: a spec that can be saved, or the first thing to fix.
local function Check()
  local text = box.edit:GetText() or ""
  box.spec = false
  if ns.Trim(text) == "" then
    box.status:SetText("")
  else
    local spec, err = Specs.Parse(text)
    if spec then
      box.spec = spec
      box.status:SetText(("%sReady:|r %s (%s), %s, levels 10 to %d.%s"):format(ns.C("good"), spec.name, spec.tree, spec.points, spec.last,
        Specs.Saved(spec.key) and ("  " .. ns.C("warn") .. "Replaces your saved spec of this name.|r") or ""))
    else
      box.status:SetText(ns.C("bad") .. err .. "|r")
    end
  end
  if box.spec then box.save:Enable() else box.save:Disable() end
end

local function Save()
  local spec = box.spec
  if not spec then return end
  Specs.Save(spec)
  box:Hide()
  ns.Print(("saved the spec |cffffd100%s|r, and following it on this character. It's in the Talents & Spec tab."):format(spec.name))
  ns.Fire("OpenGuide", "talents")
end

local function SelectAll() box.edit:SetFocus(); box.edit:HighlightText() end

local function Create()
  box = UI.Panel("CoffeyGuideSpecBox", UIParent, 520, 460)
  box:SetPoint("CENTER", 0, 20)
  box:SetFrameStrata("FULLSCREEN_DIALOG")
  box:SetMovable(true); box:EnableMouse(true); box:SetClampedToScreen(true)
  box:RegisterForDrag("LeftButton")
  box:SetScript("OnDragStart", box.StartMoving)
  box:SetScript("OnDragStop", box.StopMovingOrSizing)
  box:Hide()
  tinsert(UISpecialFrames, "CoffeyGuideSpecBox") -- close with Escape
  local close = UI.CloseButton(box)
  UI.Frame(box, { u = 0.33, crest = 1, onChange = function(framed)
    close:ClearAllPoints(); close:SetPoint("TOPRIGHT", framed and -11 or -5, framed and -10 or -5)
  end })

  box.title = UI.Text(box, "GameFontNormalLarge"); box.title:SetPoint("TOPLEFT", 16, -14)
  box.hint = UI.Text(box, "GameFontHighlightSmall")
  box.hint:SetPoint("TOPLEFT", 16, -38); box.hint:SetWidth(488)

  local well = CreateFrame("Frame", nil, box, "BackdropTemplate")
  well:SetPoint("TOPLEFT", 16, -72); well:SetPoint("BOTTOMRIGHT", -16, 84)
  UI.Style(well, 0.5)
  local scroll = CreateFrame("ScrollFrame", nil, well, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 8, -8); scroll:SetPoint("BOTTOMRIGHT", -24, 8)
  UI.SkinScroll(scroll)
  local edit = CreateFrame("EditBox", nil, scroll)
  edit:SetMultiLine(true); edit:SetAutoFocus(false); edit:SetMaxLetters(0)
  edit:SetFontObject(UI.Font("GameFontHighlightSmall"))
  edit:SetWidth(450)
  scroll:SetScrollChild(edit)
  scroll:EnableMouse(true)
  scroll:SetScript("OnMouseDown", function() edit:SetFocus() end) -- below the last line too
  edit:SetScript("OnEscapePressed", function(self) self:ClearFocus(); box:Hide() end)
  edit:SetScript("OnTextChanged", Check)
  -- Keep the line being edited in view.
  edit:SetScript("OnCursorChanged", function(_, _, y, _, h)
    local top, view = scroll:GetVerticalScroll() or 0, scroll:GetHeight() or 0
    y = -y
    if y < top then scroll:SetVerticalScroll(math.max(0, y))
    elseif y + h > top + view then scroll:SetVerticalScroll(y + h - view) end
  end)
  box.edit, box.scroll = edit, scroll

  box.status = UI.Text(box, "GameFontHighlightSmall")
  box.status:SetPoint("BOTTOMLEFT", 16, 46); box.status:SetWidth(488); box.status:SetHeight(30)
  box.save = UI.Button(box, "Save and use", 120, Save, "primary"); box.save:SetPoint("BOTTOMRIGHT", -16, 14)
  local all = UI.Button(box, "Select all", 90, SelectAll); all:SetPoint("BOTTOMLEFT", 16, 14)
  local blank = UI.Button(box, "Start from my talents", 150, function() ns.Fire("SpecBox", "mine") end)
  blank:SetPoint("LEFT", all, "RIGHT", 6, 0)
  UI.Tooltip(blank, "Start from my talents", "Write out the talents you have now, in an order the game allows, to edit or share.")
end

-- what = "import" (empty), "export" (the plan you follow) or "mine" (the talents you have).
ns.On("SpecBox", function(what)
  if not box then Create() end
  local text = ""
  if what == "export" then
    local b = ns.GetActiveBuild()
    text = Specs.Text(b)
    if not text then ns.Print("there's no talent plan to export."); return end
    box.title:SetText("Export spec: " .. b.name)
  elseif what == "mine" then
    text = Specs.MyTalents()
    if not text then ns.Print("no talents to export yet: spend a point first."); return end
    box.title:SetText("Export spec: my talents")
  else
    box.title:SetText("Import or write a spec")
  end
  box.hint:SetText(what == "import" and HINTS.import or HINTS.export)
  box:Show()
  box.edit:SetText(text); Check()
  box.edit:SetCursorPosition(0) -- the top in view, not the end
  box.scroll:SetVerticalScroll(0)
  if what == "import" then box.edit:SetFocus() else SelectAll() end
end)

StaticPopupDialogs["COFFEYGUIDE_DELETE_SPEC"] = {
  text = "Delete your spec \"%s\"?\n\nIt's gone for every character on this account. Export it first if you want to keep a copy.",
  button1 = DELETE or "Delete", button2 = CANCEL or "Cancel",
  OnAccept = function(_, key) Specs.Delete(key) end,
  timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

function Specs.ConfirmDelete(b)
  if StaticPopup_Show then StaticPopup_Show("COFFEYGUIDE_DELETE_SPEC", b.name, nil, b.key) else Specs.Delete(b.key) end
end
