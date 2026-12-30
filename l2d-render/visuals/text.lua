---@diagnostic disable: param-type-mismatch
local BASE = ((...):gsub("/", ".")):match(".+%.GNUI")
local cfg = require(BASE .. ".config") ---@type GNUI.config

local utils = require(BASE .. ".utils") ---@type GNUI.utils

---@class GNUI.Render.Display
local Display = require(cfg.RENDER .. ".visuals.display") ---@type GNUI.Render.Display


---@class GNUI.Text
---@field text string
---@field color (string|Vector3|table)?


---@class GNUI.Render.VisualTask.Label : GNUI.Render.Visual
---@field isLabel boolean
---@field padding Vector4
---@field text (string|GNUI.Text[])?
---@field coloredText table?
---@field cachedSize Vector2?
---@field cachedFont any
---@field scale number
---@field textColor Vector3
---@field textAlignment Vector2
---@field textOffset Vector2
---@field wrapText boolean
local Label = {}
Label.__index = Label


---@param color any
---@param fallback Vector3
---@return number[]
local function resolveColorTable(color, fallback)
	if type(color) == "string" then
		local rgb = vectors.hexToRGB(color)
		return { rgb.x, rgb.y, rgb.z, 1 }
	elseif type(color) == "Vector3" then
		return { color.x, color.y, color.z, 1 }
	elseif type(color) == "Vector4" then
		return { color.x, color.y, color.z, color.w }
	elseif type(color) == "table" and type(color[1]) == "number" then
		return { color[1], color[2] or 1, color[3] or 1, color[4] or 1 }
	end
	return { fallback.x, fallback.y, fallback.z, 1 }
end


---@param text string|GNUI.Text[]
---@param defaultColor Vector3
---@return table
local function buildLoveColoredText(text, defaultColor)
	local def = { defaultColor.x, defaultColor.y, defaultColor.z, 1 }
	if type(text) == "string" then
		return { def, text }
	elseif type(text) == "table" then
		local out = {}
		for i = 1, #text do
			local span = text[i]
			if type(span) == "string" then
				out[#out + 1] = def
				out[#out + 1] = span
			elseif type(span) == "table" and span.text ~= nil then
				out[#out + 1] = span.color and resolveColorTable(span.color, defaultColor) or def
				out[#out + 1] = tostring(span.text)
			end
		end
		if #out == 0 then
			return { def, "" }
		end
		return out
	end
	return { def, tostring(text) }
end


---@param visualID integer
---@return integer
function Display:newLabel(visualID)
	local vis = self.visuals[visualID]
	assert(vis, "Visual Quad " .. tostring(visualID) .. " not found")

	vis._nextTaskID = (vis._nextTaskID or 0) + 1
	local taskID = vis._nextTaskID
	local self = {
		isLabel = true,
		size = vec(0, 0),
		scale = 1,
		padding = vec(0, 0, 0, 0),
		visible = true,
		textAlignment = vec(-1, 0),
		textOffset = vec(0, 0),
		textColor = vec(1, 1, 1),
		wrapText = true,
		coloredText = nil,
		cachedSize = nil,
		cachedFont = nil,
	}

	setmetatable(self, Label)

	vis.tasks[taskID] = self
	return taskID
end


---@param task GNUI.Render.VisualTask.Label
local function invalidateLabel(task)
	task.cachedSize = nil
end

---@param task GNUI.Render.VisualTask.Label
local function updateLabelText(task)
	if task.text ~= nil then
		task.coloredText = buildLoveColoredText(task.text, task.textColor)
	else
		task.coloredText = nil
	end
	invalidateLabel(task)
end


---INTERNAL CALLBACK for Display
---@param x number
---@param y number
function Label:setSize(x, y)
	if self.size.x ~= x or self.size.y ~= y then
		self.size = vec(x, y)
		invalidateLabel(self)
	end
end


---INTERNAL CALLBACK for Display
function Label:setVisible(visible)
	self.visible = visible
end


function Label:setColor(r, g, b)
end


--────────────────────────-< Injected APIs >-────────────────────────--


---Sets the wrap text of the given label
---@param visualID integer
---@param taskID integer
---@param wrapText boolean
function Display:setLabelWrapText(visualID, taskID, wrapText)
	local task = self:getTask(visualID, taskID)
	if not task then return end
	if task.wrapText ~= wrapText then
		task.wrapText = wrapText
		invalidateLabel(task)
	end
end


---@param visualID integer
---@param taskID integer
---@param left number
---@param top number
---@param right number
---@param bottom number
function Display:setLabelPadding(visualID, taskID, left, top, right, bottom)
	local task = self:getTask(visualID, taskID)
	if not task then return end
	task.padding = vec(left, top, right, bottom)
	invalidateLabel(task)
end


function Display:setLabelVisible(visualID, taskID, visible)
	local task = self:getTask(visualID, taskID)
	if not task then return end
	task.visible = visible
end


---@param visualID integer
---@param taskID integer
---@param r number
---@param g number
---@param b number
function Display:setLabelColor(visualID, taskID, r, g, b)
	local task = self:getTask(visualID, taskID)
	if not task then return end
	task.textColor = vec(r, g, b)
	updateLabelText(task)
end


---@param visualID integer
---@param taskID integer
---@param text string|GNUI.Text[]
function Display:setLabelText(visualID, taskID, text)
	local task = self:getTask(visualID, taskID)
	if not task then return end
	task.text = text
	updateLabelText(task)
end


---@param visualID integer
---@param taskID integer
---@param h -1|0|1
---@param v -1|0|1
function Display:setLabelAlignment(visualID, taskID, h, v)
	local task = self:getTask(visualID, taskID)
	if not task then return end
	task.textAlignment = vec(h, v)
end


---Sets the scale of the given label
---@param visualID integer
---@param taskID integer
---@param s number
function Display:setLabelScale(visualID, taskID, s)
	local task = self:getTask(visualID, taskID)
	if not task then return end
	if task.scale ~= s then
		task.scale = s
		invalidateLabel(task)
	end
end


---Sets the offset of the given label
---@param visualID integer
---@param taskID integer
---@param h number
---@param v number
function Display:setLabelOffset(visualID, taskID, h, v)
	local task = self:getTask(visualID, taskID)
	if not task then return end
	task.textOffset = vec(h, v)
end


---Removes the given label
---@param visualID integer
---@param taskID integer
function Display:removeLabel(visualID, taskID)
	local task = self:getTask(visualID, taskID)
	if task then
		self.visuals[visualID].tasks[taskID] = nil
	end
end


---@param pos Vector2
---@param visual GNUI.Render.Visual
function Label:draw(pos, visual)
	if self.coloredText and self.visible then
		local padding = self.padding
		local scale = self.scale or 1
		local finalWidth = math.max(0, self.size.x - padding.x - padding.z)
		local shouldWrap = self.wrapText and finalWidth > 10
		local wrapLimit = shouldWrap and (finalWidth / scale + 1e-5) or math.huge

		local curFont = love.graphics.getFont()
		if not self.cachedSize or self.cachedFont ~= curFont then
			self.cachedFont = curFont
			self.cachedSize = utils.getTextSize(self.text, wrapLimit, shouldWrap) * scale
		end
		local size = self.cachedSize ---@cast size Vector2
		local fontH = curFont and (curFont:getHeight() * scale) or size.y
		-- Single-line text visual height is font:getHeight() (without extra lineHeight leading)
		local visualH = size.y
		if curFont then
			local lineStep = curFont:getHeight() * curFont:getLineHeight() * scale
			if size.y <= lineStep + 0.5 then
				visualH = fontH
			end
		end

		local topY = pos.y + padding.y
		local bottomY = math.max(topY, pos.y + self.size.y - padding.w - visualH)
		local alignT = self.textAlignment.y * 0.5 + 0.5
		local drawY = math.floor(topY + (bottomY - topY) * alignT + self.textOffset.y + 0.5) - 2

		local drawX = pos.x + padding.x + self.textOffset.x
		local alignMode = "left"
		if shouldWrap then
			alignMode = self.textAlignment.x == -1 and "left" or (self.textAlignment.x == 0 and "center" or "right")
		else
			local alignX = self.textAlignment.x * 0.5 + 0.5
			drawX = math.floor(pos.x + padding.x + (finalWidth - size.x) * alignX + self.textOffset.x + 0.5)
		end

		love.graphics.printf(
			self.coloredText,
			drawX,
			drawY,
			wrapLimit,
			alignMode,
			0,
			scale,
			scale
		)
	end
end
