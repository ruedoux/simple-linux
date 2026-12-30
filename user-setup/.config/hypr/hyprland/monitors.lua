-- Driven by SL_MONITOR_ORDER, SL_MAIN_MONITOR and SL_WORKSPACE_COUNT in config.env.

-- Fallback for monitors not listed in SL_MONITOR_ORDER
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "1" })

local function split(text, separator)
  local parts = {}
  for part in (text .. separator):gmatch("([^" .. separator .. "]*)" .. separator) do
    table.insert(parts, (part:gsub("%s+", "")))
  end
  return parts
end

local function value_or(value, default)
  return (value and value ~= "") and value or default
end

local is_first = true
for _, entry in ipairs(split(os.getenv("SL_MONITOR_ORDER") or "", ",")) do
  local fields = split(entry, ":")
  local name, scale, direction, mode = fields[1], fields[2], fields[3], fields[4]
  if value_or(name) then
    hl.monitor({
      output = name,
      mode = value_or(mode, "preferred"),
      position = is_first and "0x0" or "auto-center-" .. value_or(direction, "right"),
      scale = value_or(scale, "1"),
    })
    is_first = false
  end
end

local main_monitor = value_or(os.getenv("SL_MAIN_MONITOR"))
if main_monitor then
  for i = 1, tonumber(os.getenv("SL_WORKSPACE_COUNT")) do
    hl.workspace_rule({ workspace = tostring(i), monitor = main_monitor })
  end
end
