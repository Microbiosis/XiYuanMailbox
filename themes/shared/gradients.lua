-- gradients.lua — XiYuan Mailbox 渐变引擎
-- 运行时生成 CSS linear-gradient / radial-gradient
-- 支持颜色插值、过渡色阶梯、动画关键帧注入

local Gradients = {}

-- ─── 内部工具函数 ─────────────────────────────────

local function hex_to_rgb(hex)
  hex = hex:gsub("#", "")
  return tonumber(hex:sub(1, 2), 16),
         tonumber(hex:sub(3, 4), 16),
         tonumber(hex:sub(5, 6), 16)
end

local function rgb_to_hex(r, g, b)
  return string.format("#%02X%02X%02X",
    math.max(0, math.min(255, math.floor(r))),
    math.max(0, math.min(255, math.floor(g))),
    math.max(0, math.min(255, math.floor(b))))
end

local function lerp(a, b, t)
  return a + (b - a) * t
end

-- ─── 颜色插值 ─────────────────────────────────────

--- 在两个颜色之间生成 n 个过渡色 (含首尾, 共 steps+1 个)
--- @param color_a string 起始色 "#RRGGBB"
--- @param color_b string 终止色 "#RRGGBB"
--- @param steps    number 过渡步数 (默认 5)
--- @return table   颜色数组
function Gradients.interpolate(color_a, color_b, steps)
  steps = steps or 5
  local r1, g1, b1 = hex_to_rgb(color_a)
  local r2, g2, b2 = hex_to_rgb(color_b)
  local result = {}
  for i = 0, steps do
    local t = i / steps
    result[i + 1] = rgb_to_hex(
      lerp(r1, r2, t),
      lerp(g1, g2, t),
      lerp(b1, b2, t)
    )
  end
  return result
end

--- 多色插值: 从 color_a 经过 color_b 到 color_c 的平滑过渡
--- @param colors  table 颜色数组 {"#RRGGBB", ...}
--- @param steps   number 每段步数
--- @return table
function Gradients.interpolate_multi(colors, steps)
  steps = steps or 4
  local result = {}
  for i = 1, #colors - 1 do
    local segment = Gradients.interpolate(colors[i], colors[i + 1], steps)
    for j, c in ipairs(segment) do
      if i == 1 or j > 1 then  -- 跳过重复的连接点
        table.insert(result, c)
      end
    end
  end
  return result
end

-- ─── CSS 渐变生成 ─────────────────────────────────

--- 生成 CSS linear-gradient 字符串
--- @param stops table 颜色数组 或 {{color, position%}, ...}
--- @param angle number 渐变角度 (默认 90)
--- @return string  CSS 值
function Gradients.linear(stops, angle)
  angle = angle or 90
  local parts = {}
  local n = #stops
  for i, item in ipairs(stops) do
    local color, pos
    if type(item) == "table" then
      color, pos = item[1], item[2]
    else
      color = item
      pos = ((i - 1) / (n - 1)) * 100
    end
    table.insert(parts, string.format("%s %.1f%%", color, pos))
  end
  return string.format("linear-gradient(%ddeg, %s)", angle, table.concat(parts, ", "))
end

--- 生成 CSS radial-gradient 字符串
--- @param stops   table 颜色数组
--- @param shape   string "circle" 或 "ellipse"
--- @param pos     string 中心位置 (默认 "center")
--- @return string
function Gradients.radial(stops, shape, pos)
  shape = shape or "circle"
  pos = pos or "center"
  local parts = {}
  local n = #stops
  for i, item in ipairs(stops) do
    local color, position
    if type(item) == "table" then
      color, position = item[1], item[2]
    else
      color = item
      position = ((i - 1) / (n - 1)) * 100
    end
    table.insert(parts, string.format("%s %.0f%%", color, position))
  end
  return string.format("radial-gradient(%s at %s, %s)", shape, pos, table.concat(parts, ", "))
end

-- ─── 过渡色阶梯 ───────────────────────────────────

--- 从 token 表生成 hover/active/disabled 系列颜色
--- @param base_hex string  基准色
--- @param levels   table   {100=主色, 75=hover, 50=active, 25=disabled_bg, 0=最浅}
--- @return table
function Gradients.transition_scale(base_hex)
  return {
    ["100"] = base_hex,
    ["075"] = Gradients.interpolate(base_hex, "#FFFFFF", 4)[2],  -- 浅25%
    ["050"] = Gradients.interpolate(base_hex, "#FFFFFF", 4)[3],  -- 浅50%
    ["025"] = Gradients.interpolate(base_hex, "#FFFFFF", 4)[4],  -- 浅75%
    ["000"] = "#FFFFFF",
  }
end

-- ─── 预置渐变 ─────────────────────────────────────

Gradients.presets = {}

-- Deep Ocean 预置
Gradients.presets.deep_ocean = {
  -- 按钮
  btn_primary = Gradients.linear({"#0A8BB8", "#0890C0"}, 135),
  btn_primary_hover = Gradients.linear({"#1AA0D0", "#0A8BB8"}, 135),
  btn_hero = Gradients.linear({
    "#0A8BB8", "#1AA0D0", "#0A8BB8", "#1AA0D0", "#0A8BB8"
  }, 135),

  -- 侧边栏
  sidebar = Gradients.linear({"#0D1117", "#141C24", "#1A2530"}, 180),

  -- 选中行
  row_selected = Gradients.linear({"#E8F4FA", "#F4F9FC", "#FFFFFF"}, 90),
  row_selected_dark = Gradients.linear({
    "rgba(10,139,184,0.15)", "rgba(10,139,184,0.05)", "transparent"
  }, 90),

  -- 骨架屏
  skeleton = Gradients.linear({"#E4EBF2", "#F0F4F8", "#E4EBF2", "#E4EBF2"}, 90),

  -- 进度条
  progress = Gradients.linear({"#0A8BB8", "#3DAAD0", "#0A8BB8"}, 90),

  -- 分隔线
  divider = Gradients.linear({"transparent", "#D8DFE6", "#D8DFE6", "transparent"}, 90),

  -- 遮罩
  overlay = Gradients.linear({"transparent", "rgba(0,0,0,0.4)"}, 180),
}

-- Starry Purple Night 预置
Gradients.presets.starry_purple = {
  btn_primary = Gradients.linear({"#7C5CBF", "#6D4AFF"}, 135),
  btn_primary_hover = Gradients.linear({"#9B7ED8", "#8B6FFF"}, 135),
  btn_hero = Gradients.linear({
    "#7C5CBF", "#9B7ED8", "#7C5CBF", "#9B7ED8"
  }, 135),

  -- 金色星标
  gold_accent = Gradients.linear({"#C8A040", "#D8B860"}, 45),
  star_icon = Gradients.linear({"#D8B860", "#C8A040"}, 180),

  sidebar = Gradients.linear({"#191520", "#2A2540", "#1F1A2C"}, 180),

  row_selected = Gradients.linear({"#F3EFFA", "#F9F7FC", "#FFFFFF"}, 90),
  row_selected_dark = Gradients.linear({
    "rgba(124,92,191,0.12)", "rgba(124,92,191,0.04)", "transparent"
  }, 90),

  skeleton = Gradients.linear({"#EBE6F5", "#F5F3FA", "#EBE6F5", "#EBE6F5"}, 90),
  progress = Gradients.linear({"#7C5CBF", "#C8B8E8", "#7C5CBF"}, 90),
  divider = Gradients.linear({"transparent", "#DDD8E6", "#DDD8E6", "transparent"}, 90),
  overlay = Gradients.linear({"transparent", "rgba(25,21,32,0.5)"}, 180),
}

-- ─── 动画关键帧 CSS 注入 ──────────────────────────

--- 生成光泽扫过动画的 CSS
--- @param name   string 动画名
--- @param colors table  颜色数组
--- @return string CSS @keyframes 规则
function Gradients.keyframes_shimmer(name, colors)
  name = name or "shimmer"
  local stops = {}
  for i, c in ipairs(colors or {}) do
    local pct = ((i - 1) / (#colors - 1)) * 100
    table.insert(stops, string.format("  %.0f%% { background-position: %d%% center; }", pct, (i - 1) * 100))
  end
  return string.format([[
@keyframes %s {
%s
}
]], name, table.concat(stops, "\n"))
end

--- 生成骨架屏加载动画 CSS
--- @return string
function Gradients.keyframes_skeleton()
  return [[
@keyframes skeleton-loading {
  0%   { background-position: -400px 0; }
  100% { background-position: 400px 0; }
}]]
end

--- 生成呼吸脉冲动画 CSS
--- @param name  string
--- @param color string
--- @return string
function Gradients.keyframes_pulse(name, color)
  name = name or "pulse"
  color = color or "#0A8BB8"
  return string.format([[
@keyframes %s {
  0%%, 100%% { box-shadow: 0 0 0 0 %s; transform: scale(1); }
  50%%      { box-shadow: 0 0 0 6px %s; transform: scale(1.15); }
}]], name, color .. "80", color .. "00")
end

-- ─── 主题间渐变切换 ───────────────────────────────

--- 在两个主题颜色之间做平滑切换 (用于主题过渡动画)
--- @param from_color string
--- @param to_color   string
--- @param progress   number 0.0 ~ 1.0
--- @return string    插值颜色
function Gradients.theme_transition(from_color, to_color, progress)
  local r1, g1, b1 = hex_to_rgb(from_color)
  local r2, g2, b2 = hex_to_rgb(to_color)
  return rgb_to_hex(
    lerp(r1, r2, progress),
    lerp(g1, g2, progress),
    lerp(b1, b2, progress)
  )
end

return Gradients
