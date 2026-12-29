--[[______   __
  / ____/ | / /  by: GNanimates / https://gnon.top / Discord: @gn68s
 / / __/  |/ / name: GNUI Utility Module
/ /_/ / /|  /  desc: meant to be refactored to the existing framework/library
\____/_/ |_/ source: link ]]

---@class GNUI.utils
local util = {}

local textureSizeCache = {}
local measureFont = nil
local measureTextObj = nil

local function getMeasureTextObj()
	local font = love.graphics.getFont()
	if not measureTextObj or measureFont ~= font then
		measureFont = font
		measureTextObj = love.graphics.newText(font)
	end
	return measureTextObj
end

---@param content string|table
---@return string
local function flattenText(content)
	if type(content) == "string" then
		return content
	elseif type(content) == "table" then
		local parts = {}
		for i = 1, #content do
			local item = content[i]
			if type(item) == "table" and item.text then
				parts[#parts + 1] = tostring(item.text)
			elseif type(item) == "string" then
				parts[#parts + 1] = item
			end
		end
		return table.concat(parts)
	end
	return tostring(content or "")
end

---@return Vector2
function util.getScreenSize()
	local x, y, w, h = love.window.getSafeArea()
	return vec(w, h)
end

---@param path string
---@return string[]
function util.listFiles(path)
	return listFiles(path, true)
end

---@return string
function util.getClipboard()
	return love.system.getClipboardText() or ""
end

---@param text string
function util.setClipboard(text)
	if love.system and love.system.setClipboardText then
		love.system.setClipboardText(tostring(text or ""))
	end
end

---@param path string
---@return Vector2
function util.getTextureSize(path)
	local cached = textureSizeCache[path]
	if cached then
		return cached:copy()
	end
	local img = love.graphics.newImage(path, { dpiscale = 1 }) -- force dpi scale
	local size = vec(img:getWidth(), img:getHeight())
	textureSizeCache[path] = size
	return size:copy()
end

---@param content string|table
---@param maxWidth number?
---@param wrap boolean?
---@return Vector2
function util.getTextSize(content, maxWidth, wrap)
	local plain = flattenText(content)
	if plain == "" then
		local font = love.graphics.getFont()
		return vec(0, font and font:getHeight() or 0)
	end
	local textObj = getMeasureTextObj()
	if wrap == false then
		textObj:set(plain)
	else
		textObj:setf(plain, math.max(0, maxWidth or math.huge), "left")
	end
	local w, h = textObj:getDimensions()
	-- Account for trailing newline height which LÖVE Text:getDimensions() may omit
	if plain:sub(-1) == "\n" then
		local font = love.graphics.getFont()
		if font then
			h = h + font:getHeight() * font:getLineHeight()
		end
	end
	return vec(w, h)
end

---@param text string|table
---@return number
function util.getTextWidth(text)
	local plain = flattenText(text)
	if plain == "" then return 0 end
	local font = love.graphics.getFont()
	if font then
		return font:getWidth(plain)
	end
	local textObj = getMeasureTextObj()
	textObj:set(plain)
	return textObj:getWidth()
end

---@return number
function util.getLineHeight()
	local font = love.graphics.getFont()
	if not font then return 8 end
	return font:getHeight() * font:getLineHeight()
end

-- Thankyou 4P5!
local clampCache = setmetatable({}, { mode = "v" })
---@param text string
---@param length number
---@return integer
function util.LengthToCharCount(text, length)
	if not text or #text == 0 or length <= 0 then return 0 end
	local bucket = clampCache[length]
	if not bucket then
		bucket = {}
		clampCache[length] = bucket
	end
	if bucket[text] then return bucket[text] end

	local width = util.getTextWidth(text)
	local result = #text
	if width > length then
		local low, high = 0, #text
		while low < high do
			local mid = math.floor((low + high + 1) / 2)
			local test_width = util.getTextWidth(text:sub(1, mid))
			if test_width <= length then
				low = mid
			else
				high = mid - 1
			end
		end
		result = low
	end

	bucket[text] = result
	return result
end

return util
