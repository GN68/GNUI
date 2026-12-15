--[[______   __
  / ____/ | / /  by: GNanimates / https://gnon.top / Discord: @gn68s
 / / __/  |/ / name: GNUI Utility Module
/ /_/ / /|  /  desc: meant to be refactored to the existing framework/library
\____/_/ |_/ source: link ]]

--- fixes emoji width to be 8 pixels wide
local EMOJI_WIDTH_PATCH = false

---@class GNUI.utils
local util = {}



local NEXTLINE_PLACEHOLDER = "!b4z1n6@"
local widthTextCache = {}
local widthTextCacheCount = 0
---converts json text into normal string
---@param text string
---@return string
local function getWidthAccurateText(text)
	local isStr = type(text) == "string"
	if isStr then
		local cached = widthTextCache[text]
		if cached then return cached end
	end
	local jsonText = isStr and {text=text} or text
	local name = (toJson(jsonText):gsub("\\n",NEXTLINE_PLACEHOLDER))
	name = name:gsub(" ","..") -- workaround to make sure spaces are counted towards width
	local ok, item = pcall(world.newItem,"egg[item_name='"..name.."']")
	local out
	if ok then
		out = item:getName():gsub(NEXTLINE_PLACEHOLDER,"\n")
	else
		out = toJson(text)
	end
	if isStr then
		if widthTextCacheCount >= 512 then
			widthTextCache = {}
			widthTextCacheCount = 0
		end
		widthTextCache[text] = out
		widthTextCacheCount = widthTextCacheCount + 1
	end
	return out
end


---@return Vector2
function util.getScreenSize()
	return client:getWindowSize()/client:getGuiScale()
end


function util.getTextureSize(path)
	return textures[path]:getDimensions()
end


---@param path string
---@return string[]
function util.listFiles(path)
	return listFiles(path,true)
end


---@return string
function util.getClipboard()
	return host:getClipboard()
end


---@param content string
---@param maxWidth any
---@param wrap any
---@return Vector2
function util.getTextSize(content, maxWidth, wrap)
	content = getWidthAccurateText(content)
	
	return client.getTextDimensions(content, maxWidth+1, wrap):sub(1)
end

---@param text string
---@return integer
function util.getTextWidth(text)
	local content = getWidthAccurateText(text)
	return client.getTextWidth(content)
end

-- Thankyou 4P5!
local clampCache = setmetatable({}, { mode = "v" })
---@param text string
---@param length number
---@return number
function util.LengthToCharCount(text, length)
	if not clampCache[length] then clampCache[length] = {} end
	if clampCache[length][text] then return clampCache[length][text][1] end

	local width = client.getTextWidth(text)

	local i = 0
	if width > length then
		local low, high = 0, #text
		while low < high do
			i = i + 1
			local mid = math.floor((low + high) / 2)
			local test_text = text:sub(1, mid)
			local test_width = client.getTextWidth(test_text)

			if test_width > length then
				high = mid
			else
				low = mid + 1
			end
		end

		local left = text:sub(1, low - 1)
		text = left
	end

	return #text
end


return util