-- Dumps every plan row with its route step as tab-separated lines, for tools/hardcore/audit.py.
-- usage: lua5.1 tools/hardcore/dump_plans.lua <addonDir> > plans.tsv
local dir = arg[1] or "."
local steps, rows, order = {}, {}, {}
local ns = setmetatable({}, { __index = function() return function() end end })
function ns.AddSteps(list) for _, s in ipairs(list) do steps[s.id] = s; order[#order + 1] = s.id end end
function ns.AddQuestPlan(id, plan) rows[id] = plan end

local toc = io.open(dir .. "/CoffeyGuide.toc"):read("*a")
for path in toc:gmatch("Data\\([%w_]+%.lua)") do
  if path:match("^route_") or path:match("^plans_") then
    local chunk = assert(loadfile(dir .. "/Data/" .. path))
    chunk("CoffeyGuide", ns)
  end
end

local function list(t) return t and table.concat(t, ",") or "" end
local function clean(v) return (tostring(v or ""):gsub("[\t\n]", " ")) end
print(table.concat({ "pos", "plan", "row", "act", "quest", "name", "races", "classes", "notClasses",
  "hc", "text", "kind", "faction", "min", "max", "title" }, "\t"))
local seen = {}
local function emit(pos, id)
  local st, plan = steps[id] or {}, rows[id]
  seen[id] = true
  for i, s in ipairs(plan) do
    local q = s.quest or {}
    print(table.concat({ pos, id, i, s.act or "", q[2] or "", clean(q[1]), list(s.races), list(s.classes),
      list(s.notClasses), s.hc or (s.hcOnly and "only" or ""), clean(s.text), st.kind or "", st.faction or "",
      st.min or "", st.max or "", clean(st.title) }, "\t"))
  end
end
for pos, id in ipairs(order) do if rows[id] then emit(pos, id) end end
for id in pairs(rows) do if not seen[id] then emit(9999, id) end end
