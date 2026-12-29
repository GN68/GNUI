--[[______   __
  / ____/ | / /  by: GNanimates / https://gnon.top / Discord: @gn68s
 / / __/  |/ / name: GNUI Sprite Module
/ /_/ / /|  /  desc: base class for all sprites
\____/_/ |_/ source: link ]]
local BASE = (...):match(".+[./]GNUI"):gsub("/", ".")
local cfg = require(BASE .. ".config") ---@type GNUI.config

local SpriteStyle = require(BASE .. ".shared.theme.styles.sprite") ---@type GNUI.Sprite.StyleAPI
local gncommon = require(cfg.GN_COMMON) ---@type GNCommon


---A base class for all sprites for boxes
---@class GNUI.Sprite
---@field style GNUI.Sprite.Style
---@field box GNUI.Box?
---@field index (integer|string)? # index of the sprite to the box it is attached to
---@field parentID integer
---@field boxColor Vector3
---
---@field flagApply boolean
---@field padding Vector4
---@field textColor Vector3
---@field textAlignment Vector2
---@field textOffset Vector2
---
---@field pos Vector2
---@field layer number
---@field size Vector2
---@field minSize Vector2
---@field crop Vector4
---@field textVisible boolean
---
---@field display GNUI.Render.Display
---@field taskID integer # Task ID
---@field labelID integer # Task ID
local Sprite = {}
Sprite.__index = Sprite


---@param box GNUI.Box
---@param layer (integer)?
---@return GNUI.Sprite
function Sprite.new(box, layer)
	assert(box, "no GNUI.Box given")
	layer = layer or 1
	local self = {
		pos = vec(0, 0),
		size = vec(0, 0),
		padding = vec(0, 0, 0, 0),
		crop = vec(0, 0, 0, 0),
		textVisible = true,
		layer = layer,

		minSize = vec(0,0),
		childIndex = 1,

		textColor = vec(1, 1, 1),
		textAlignment = vec(0, 0),
		textOffset = vec(0, 0),

		boxColor = vec(1, 1, 1),
		flagApply = false,

	}
	setmetatable(self, Sprite)
	self:setBox(box, layer)
	return self
end

SpriteStyle.setInstancer(Sprite.new)
---@return GNUI.Sprite.Style
function Sprite.newStyle()
	return SpriteStyle.new()
end

--────────────────────────-< API >-────────────────────────--


---@param box GNUI.Box
---@param layer (integer)?
function Sprite:setBox(box, layer)
	if self.taskID and self.box and self.display then
		self.display:removeSprite(self.box.visualID, self.taskID)
	end
	if self.labelID and self.box and self.display then
		self.display:removeLabel(self.box.visualID, self.labelID)
	end
	self.index = layer or #box.sprites + 1
	local existing = box.sprites[self.index]
	if existing and existing ~= self and existing.free then
		existing:free()
	end
	self.layer = layer
	self.display = box.canvas.display
	self.taskID = box.canvas.display:newSprite(box.visualID)
	self.labelID = box.canvas.display:newLabel(box.visualID)
	self.box = box

	box.sprites[self.index] = self
	box:recalculateMargin()
	box:recalculatePadding()
	box:recalculateChildGap()
	box:recalculateMinimumSize()

	if self.box then
		self:applyAll()
	end
end

---@overload fun(self: GNUI.Sprite)
---@param x number
---@param y number
function Sprite:setPos(x, y)
	if x then
		local pos = gncommon.vec2(x, y)
		local expand = self.style and self.style.expand.xy or vec(0, 0)

		if self.pos == pos then return end
		self.pos = pos - expand
	end
	self.display:setSpritePos(self.box.visualID, self.taskID, self.pos.x, self.pos.y, self.layer)
end


---@overload fun(self: GNUI.Sprite)
---@param x number
---@param y number
function Sprite:setSize(x, y)
	---@cast self GNUI.Sprite
	if x then
		local size = vec(x, y)
		if self.style then size = size + self.style.expand.xy + self.style.expand.zw end

		if size == self.size then return end
		self.size = size
	end
	self.display:setSpriteSize(self.box.visualID, self.taskID, self.size.x, self.size.y)
	return self
end

---@overload fun(self: GNUI.Sprite)
---@overload fun(self: GNUI.Sprite, crop: Vector4): GNUI.Sprite
---@param l number?
---@param t number?
---@param r number?
---@param b number?
---@return GNUI.Sprite
function Sprite:setCrop(l, t, r, b)
	---@cast self GNUI.Sprite
	if l then
		if t then
			if self.crop.x == l and self.crop.y == t and self.crop.z == r and self.crop.w == b then
				return self
			end
			self.crop = vec(l, t, r, b)
		else
			local crop = gncommon.vec4(l, t, r, b)
			if self.crop == crop then return self end
			self.crop = crop
		end
	end
	self.display:setSpriteCrop(self.box.visualID, self.taskID, self.crop.x, self.crop.y, self.crop.z, self.crop.w)
	return self
end

---@param visible boolean
function Sprite:setTextVisible(visible)
	if self.textVisible == visible then return self end
	self.textVisible = visible
	if self.labelID then
		self.display:setLabelVisible(self.box.visualID, self.labelID, visible)
	end
	return self
end

---@overload fun(self: GNUI.Sprite)
---@param text string
function Sprite:setText(text)
	---@cast self GNUI.Sprite
	if text then
		if self.text == text then return end
		self.text = text
	end
	self.display:setLabelText(self.box.visualID, self.labelID, self.text)
end

---@overload fun(self: GNUI.Sprite)
---@overload fun(self: GNUI.Sprite, rgb: Vector3)
---@param r number
---@param g number
---@param b number
function Sprite:setTextColor(r, g, b)
	if r then
		local color = gncommon.color(r, g, b).xyz
		if self.textColor == color then return end
		self.textColor = color
	end
	if self.textColor then
		self.display:setLabelColor(self.box.visualID, self.labelID, self.textColor.x, self.textColor.y, self.textColor.z)
	end
end

---@overload fun(self: GNUI.Sprite)
---@param l number
---@param t number
---@param r number
---@param b number
---@return GNUI.Sprite
function Sprite:setPadding(l, t, r, b)
	---@cast self GNUI.Sprite
	if l then
		local padding = vec(l, t, r, b)
		if padding == self.padding then return end
		self.padding = padding
	end

	local expand = self.style and self.style.expand or vec(0, 0, 0, 0)

	self.display:setLabelPadding(self.box.visualID, self.labelID,
		self.padding.x + expand.x,
		self.padding.y + expand.y,
		self.padding.z + expand.z,
		self.padding.w + expand.w
	)
	return self
end

---@param h (-1|0|1)?
---@param v (-1|0|1)?
function Sprite:setTextAlignment(h, v)
	---@cast self GNUI.Sprite
	local changed = false
	if h then
		self.textAlignment.x = h
		changed = true
	end
	if v then
		self.textAlignment.y = v
		changed = true
	end
	if changed then
		self.display:setLabelAlignment(self.box.visualID, self.labelID, self.textAlignment.x,
			self.textAlignment.y or 0)
	end
	return self
end


function Sprite:setTextScale(s)
	self.display:setLabelScale(self.box.visualID, self.labelID,s)
end


---@param x number
---@param y number
function Sprite:setTextOffset(x, y)
	self.display:setLabelOffset(self.box.visualID, self.labelID, x, y)
end


function Sprite:setVisible(visible)
	self.visible = visible
	self.display:setSpriteVisible(self.box.visualID, self.taskID, visible)
end

function Sprite:setWrapText(wrap)
	self.display:setLabelWrapText(self.box.visualID, self.labelID, wrap)
end

---@overload fun(self: GNUI.Sprite)
---@param style GNUI.Sprite.Style
function Sprite:setStyle(style)
	---@cast self GNUI.Sprite
	if style then
		if self.style == style then return end
		self.style = style
	end
	if self.box and self.box.clipDist then
		local dist = self.box.clipDist
		local expand = self.style and self.style.expand
		if expand then
			self.crop = vec(
				math.max(0, dist.x + expand.x),
				math.max(0, dist.y + expand.y),
				math.max(0, dist.z + expand.z),
				math.max(0, dist.w + expand.w)
			)
		else
			self.crop = self.box.crop:copy()
		end
	end
	self:applyAll(style)
	if self.box then
		self.box:recalculateMargin()
		self.box:recalculatePadding()
		self.box:recalculateChildGap()
		self.box:recalculateMinimumSize()
		self.box:update()
	end
	return self
end

--TODO: make reactive and only apply when a property is changed
---@param style GNUI.Sprite.Style?
function Sprite:applyAll(style)
	style = style or self.style
	self:setPos()
	self:setSize()
	self:setCrop()
	self:setText()
	local pad = (self.box and self.box.padding) or (style and style.padding) or self.padding
	self:setPadding(pad.x, pad.y, pad.z, pad.w)

	local textColor = (self.box and self.box.textColor) or (style and style.textColor and gncommon.color(style.textColor).xyz) or self.textColor
	self:setTextColor(textColor)

	local align = (self.box and self.box.textAlignment) or (style and style.textAlignment)
	if align then
		self:setTextAlignment(align.x, align.y)
	end
	if self.box then
		if self.box.wrapText ~= nil then self:setWrapText(self.box.wrapText) end
		if self.box.textScale ~= nil then self:setTextScale(self.box.textScale) end
	end
end

function Sprite:free()
	self.display:removeSprite(self.box.visualID, self.taskID)
	self.display:removeLabel(self.box.visualID, self.labelID)
end

return Sprite
