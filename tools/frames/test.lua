-- Checks the painted window frames and arrows: lua5.1 tools/frames/test.lua (from the repo root).
-- With a look and a size it prints where every piece goes instead, for previews:
--   lua5.1 tools/frames/test.lua mage_2 340 300 0.28 1
local handlers = {}
local ns = { UI = {}, db = { trackerStyle = "ornate" }, char = {}, player = {}, talents = { tabs = {} } }
function ns.On(e, f) handlers[e] = handlers[e] or {}; table.insert(handlers[e], f) end
function ns.Fire(e, ...) for _, f in ipairs(handlers[e] or {}) do f(...) end end
local UI = ns.UI
function UI.Style(f) f.styled = (f.styled or 0) + 1; f.back = 1 end

-- A panel and textures that keep their anchors, so positions can be worked out as the game does.
local function Spot(p)
  local x = p:find("LEFT") and 0 or p:find("RIGHT") and 1 or 0.5
  local y = p:find("TOP") and 1 or p:find("BOTTOM") and 0 or 0.5
  return x, y
end
local function Region(panel)
  local r = { pts = {}, shown = true, tc = { 0, 1, 0, 1 } }
  function r:Hide() self.shown = false end
  function r:Show() self.shown = true end
  function r:SetShown(v) self.shown = v and true or false end
  function r:ClearAllPoints() self.pts = {} end
  function r:SetPoint(p, a, b, c, d)
    if type(a) == "number" then a, b, c, d = nil, nil, a, b end
    assert(a == nil or a == panel, "anchored to its panel")
    self.pts[#self.pts + 1] = { p, b or p, c or 0, d or 0 }
  end
  function r:SetSize(w, h) self.w, self.h = w, h end
  function r:SetWidth(w) self.w = w end
  function r:SetHeight(h) self.h = h end
  function r:SetTexture(file, h, v, filter) self.file, self.wrapH, self.wrapV, self.filter = file, h, v, filter end
  function r:SetTexCoord(a, b, c, d) self.tc = { a, b, c, d } end
  function r:SetVertexColor() end
  -- left, bottom, right, top; the panel's bottom-left is 0, 0.
  function r:Rect()
    local X, Y = {}, {}
    for _, p in ipairs(self.pts) do
      local fx, fy = Spot(p[1]); local tx, ty = Spot(p[2])
      X[fx], Y[fy] = tx * panel.w + p[3], ty * panel.h + p[4]
    end
    local function span(t, size)
      if t[0] and t[1] then return t[0], t[1] end
      if t[0] then return t[0], t[0] + size end
      if t[1] then return t[1] - size, t[1] end
      return t[0.5] - size / 2, t[0.5] + size / 2
    end
    local l, rr = span(X, self.w); local b, t = span(Y, self.h)
    return l, b, rr, t
  end
  return r
end
local function Panel(w, h)
  local f = { w = w, h = h, textures = {}, back = 1 }
  f.cgStripe, f.cgShadow = Region(f), Region(f)
  function f:CreateTexture(_, layer, _, sub) local t = Region(self); t.layer, t.sub = layer, sub; self.textures[#self.textures + 1] = t; return t end
  function f:GetWidth() return self.w end
  function f:GetHeight() return self.h end
  function f:SetBackdropColor(_, _, _, a) self.back = a end
  function f:SetBackdropBorderColor() end
  function f:HookScript(e, fn) assert(e == "OnSizeChanged"); self.sized = fn end
  function f:Resize(ww, hh) self.w, self.h = ww, hh; self.sized(self) end
  return f
end
local function load(f) assert(loadfile(f))("CoffeyGuide", ns) end
load("UI/ThemeData.lua"); load("UI/Themes.lua"); load("UI/Frames.lua")
local T, fails = ns.Theme, 0
local function eq(what, got, want)
  if got ~= want then fails = fails + 1; print("FAIL " .. what .. ": got " .. tostring(got) .. ", want " .. tostring(want)) end
end
local function near(what, got, want, by)
  if math.abs(got - want) > (by or 0.01) then fails = fails + 1; print(("FAIL %s: got %.2f, want %.2f"):format(what, got, want)) end
end
local function wear(key)
  for _, l in ipairs(ns.THEME_LOOKS) do
    if l.key == key then ns.player = { class = l.class, faction = l.faction or "Alliance" }; ns.char.theme = l.tab; return l end
  end
end

if arg[1] then
  local look = wear(arg[1])
  local f = Panel(tonumber(arg[2]), tonumber(arg[3]))
  UI.Frame(f, { u = tonumber(arg[4]), crest = tonumber(arg[5]) })
  table.sort(f.textures, function(a, b)
    local x, y = (a.layer == "BORDER" and 100 or 0) + a.sub, (b.layer == "BORDER" and 100 or 0) + b.sub
    return x < y
  end)
  for _, t in ipairs(f.textures) do
    if t.shown then print((t.file:match("[^\\]+$")), t:Rect()); print("tc", unpack(t.tc)) end
  end
  print("base", unpack(look.c.base1))
  os.exit(0)
end

-- Art on disk for every talent tree, each a BLP2 of a size the game takes; class looks go without.
local SIZE = { corner = { 256, 256 }, top = { 512, 256 }, bottom = { 256, 128 }, edge_h = { 512, 128 }, edge_v = { 128, 512 },
  arrow = { 256, 256 }, arrowglow = { 64, 64 } }
local function u32(s, at) local a, b, c, d = s:byte(at, at + 3); return a + b * 256 + c * 65536 + d * 16777216 end
local framed = 0
for _, l in ipairs(ns.THEME_LOOKS) do
  eq("wearing " .. l.key, wear(l.key) and T.Current().key, l.key)
  eq(l.key .. " framed", T.Framed() ~= nil, l.tab > 0)
  if l.tab > 0 then
    framed = framed + 1
    for piece, size in pairs(SIZE) do
      local f = io.open("Art/Frames/" .. l.key .. "_" .. piece .. ".blp", "rb")
      eq(l.key .. " " .. piece .. " file", f ~= nil, true)
      if f then
        local head = f:read(148); local length = f:seek("end"); f:close()
        eq(l.key .. " " .. piece .. " format", head:sub(1, 4) .. u32(head, 5) .. ":" .. table.concat({ head:byte(9, 12) }, ","), "BLP21:2,8,7,1")
        eq(l.key .. " " .. piece .. " width", u32(head, 13), size[1]); eq(l.key .. " " .. piece .. " height", u32(head, 17), size[2])
        local last = 0
        for i = 0, 15 do if u32(head, 85 + i * 4) > 0 then last = u32(head, 21 + i * 4) + u32(head, 85 + i * 4) end end
        eq(l.key .. " " .. piece .. " is whole", length, last)
      end
    end
  end
end
eq("looks with a painted frame", framed, 28)

-- The pieces meet all the way round, at every size a window takes.
local KINDS = { { "tracker", 0.28, 1 }, { "compact", 0.22 }, { "guide", 0.385, 1.15 }, { "box", 0.33, 1 }, { "popup", 0.2 } }
local SIZES = { { 340, 42 }, { 340, 80 }, { 340, 300 }, { 340, 700 }, { 230, 132 }, { 280, 54 }, { 300, 64 }, { 360, 90 }, { 760, 460 }, { 760, 580 }, { 1600, 1200 } }
wear("mage_2")
for _, k in ipairs(KINDS) do
  for _, s in ipairs(SIZES) do
    local f = Panel(300, 300)
    local x = UI.Frame(f, { u = k[2], crest = k[3] })
    f:Resize(s[1], s[2])
    local name, c, r = ("%s %dx%d"):format(k[1], s[1], s[2]), x.corners, x.rails
    local l1, b1, r1, t1 = c.TOPLEFT:Rect(); local l2, b2, r2, t2 = c.TOPRIGHT:Rect()
    local l3, b3, _, t3 = c.BOTTOMLEFT:Rect()
    near(name .. " level corners", t1, t2); near(name .. " even corners", -l1, r2 - s[1]); near(name .. " even top and bottom", t1 - s[2], -b3)
    if r.top.shown then
      local l, b, rr, t = r.top:Rect()
      near(name .. " top rail starts under the corner", l, r1 - 1); near(name .. " and ends under the other", rr, l2 + 1)
      near(name .. " top rail in line", t, t1); near(name .. " rail depth", t - b, 128 * k[2])
      eq(name .. " whole repeats", r.top.tc[2] % 1, 0)
      local stretch = (rr - l) / (r.top.tc[2] * 512 * k[2])
      if rr - l > 256 * k[2] then eq(name .. " top rail not stretched much", stretch > 0.5 and stretch < 1.51, true) end
    else near(name .. " corners meet along the top", r1, l2, 2.01) end
    if r.left.shown then
      local l, b, rr, t = r.left:Rect()
      near(name .. " left rail starts under the corner", t, b1 + 1); near(name .. " and ends under the other", b, t3 - 1)
      near(name .. " left rail in line", l, l1)
    else near(name .. " corners meet down the side", b1, t3, 2.01) end
    eq(name .. " crest", x.crest.shown, k[3] ~= nil); eq(name .. " bottom ornament", x.foot.shown, k[3] ~= nil)
    if k[3] then
      local l, b, rr, t = x.crest:Rect(); near(name .. " crest centered", (l + rr) / 2, s[1] / 2)
      near(name .. " reach covers the crest", UI.FrameReach(f, "top"), t - s[2], 1.01)
      l, b = x.foot:Rect(); near(name .. " reach covers the bottom ornament", UI.FrameReach(f, "bottom"), -b, 1.01)
    end
    -- The panel's own edge lies under the rail, so no seam shows inside it.
    local fl = x.fill:Rect(); local gap = 1 - fl
    eq(name .. " panel edge under the rail", gap > 0 and gap < 28 * k[2], true)
  end
end

-- On, off and on again: the plain edge comes back, and the window is told to move its buttons.
local moved = {}
local f = Panel(520, 460)
local x = UI.Frame(f, { u = 0.33, crest = 1, onChange = function(on) moved[#moved + 1] = on end })
eq("framed from the start", x.look.key, "mage_2"); eq("moved once", #moved, 1); eq("own background off", f.back, 0); eq("no stripe", f.cgStripe.shown, false)
eq("rails repeat", x.rails.top.wrapH .. x.rails.left.wrapH .. x.rails.left.wrapV, "REPEATREPEATREPEAT"); eq("corners don't", x.corners.TOPLEFT.wrapH, "CLAMP")
wear("warlock_3"); UI.PaintFrames(); eq("another look", x.crest.file:match("[^\\]+$"), "warlock_3_top"); eq("not moved again", #moved, 1)
for _, off in ipairs({ { "paintedFrames", false }, { "trackerStyle", "simple" }, { "trackerStyle", "plain" } }) do
  local was = ns.db[off[1]]
  ns.db[off[1]] = off[2]; UI.PaintFrames()
  eq(off[1] .. " off", x.look, nil); eq("plain background back", f.back, 1); eq("stripe back", f.cgStripe.shown, true); eq("no reach", UI.FrameReach(f), 0)
  local left = 0; for _, t in ipairs(f.textures) do if t.shown then left = left + 1 end end
  eq("nothing left showing", left, 0); eq("told to move back", moved[#moved], false)
  ns.db[off[1]] = was; UI.PaintFrames(); eq("back on", x.look and x.look.key, "warlock_3"); eq("told again", moved[#moved], true)
end
-- A new character has no tree yet: plain until the first point, or a pick.
ns.char.theme = nil; ns.talents.tabs = { { name = "A", points = 0 }, { name = "B", points = 0 }, { name = "C", points = 0 } }
ns.Fire("Refresh"); eq("no points: plain", x.look, nil)
ns.talents.tabs[2].points = 1; ns.Fire("Refresh"); eq("first point: framed", x.look and x.look.key, "warlock_2")
ns.talents.tabs[2].points = 0; ns.char.theme = 1; ns.Fire("Refresh"); eq("no points, a tree picked: framed", x.look and x.look.key, "warlock_1")

print(fails == 0 and "frame tests passed" or (fails .. " failed"))
os.exit(fails == 0 and 0 or 1)
