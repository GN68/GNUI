--[[______   __
  / ____/ | / /  by: GNanimates / https://gnon.top / Discord: @gn68s
 / / __/  |/ / name: GNUI Button Class
/ /_/ / /|  /  desc: the button widget for GNUI
\____/_/ |_/ source: link ]]

local BASE = ((...):gsub("/",".")):match(".+%.GNUI")
local cfg = require(BASE..".config") ---@type GNUI.config

local Box = require(BASE..".widgets.box") ---@type GNUI.BoxAPI
local Event = require(cfg.EVENT)

local Theme = require(cfg.THEME..".init") ---@type GNUI.ThemeAPI
local Layout = require(cfg.LAYOUT..".init") ---@type GNUI.LayoutAPI

---@class GNUI.Widget.ButtonAPI
local ButtonAPI = {}


---@class Event.GNUI.Button.STATE_CHANGED : GN.Event
---@field register fun(self,func:fun(down: boolean))|fun(func:fun(toggle: boolean))

---@class GNUI.Widget.Button : GNUI.Box
---@field down boolean
---@field toggle boolean
---
---@field BUTTON_DOWN GN.Event
---@field BUTTON_UP GN.Event
---@field STATE_CHANGED Event.GNUI.Button.STATE_CHANGED
---
---@field PRESSED GN.Event
local Button = {}
Button.__index = function(t, i)
	return rawget(t, i)
		or Button[i]
		or Box.index(t, i)
end
Button.__style = "button"
Button.__type = "Button"


function ButtonAPI.index(t, i)
	return Button.__index(t, i)
end

setmetatable(ButtonAPI, {
	__index = function(t, i)
		return rawget(t, i)
			or Button[i]
			or Box.index(t, i)
	end,
})


---@param box GNUI.Box
---@param canvas GNUI.Canvas
---@param children GNUI.Box[]?
---@return GNUI.Widget.Button
function ButtonAPI.new(box, canvas, children)
	local self = box
	---@cast self GNUI.Widget.Button
	setmetatable(self, Button)

	self.down = false
	self.toggle = false
	self.PRESSED = Event.new()
	self.BUTTON_DOWN = Event.new()
	self.BUTTON_UP = Event.new()
	self.STATE_CHANGED = Event.new()

	self.MOUSE_INPUT:register(function(button, state)
		self:applyButtonAction(button, state)
	end)
	self.CURSOR_PRESENCE_CHANGED:register(function(inside)
		self:applyApropriateStyle()
	end)

	return self
end


---Applies the given button action to this button.
---@param button GNUI.InputButton.Type
---@param state GNUI.InputButton.State
---@generic self
---@param self self
---@return self
function Button:applyButtonAction(button, state)
	---@cast self GNUI.Widget.Button
	if button == 0 then
		local lastDown = self.down
		if state == 1 then
			if self.toggle then
				self.down = not self.down
				self.STATE_CHANGED:invoke(self.down)
			else
				if not self.down then
					self.down = true
					self.STATE_CHANGED:invoke(true)
				end
			end
		elseif state == 0 and self.down then
			if not self.toggle then
				self.down = false
				self.STATE_CHANGED:invoke(false)
				local cursorPos = self.canvas and self.canvas.cursorPos
				if not cursorPos or self:isPosInboundingBox(cursorPos) then
					self.PRESSED:invoke()
				end
			end
		end
		if lastDown ~= self.down then
			if self.down then
				self.BUTTON_DOWN:invoke()
			else
				self.BUTTON_UP:invoke()
			end
		end
		self:applyApropriateStyle()
	end
	return self
end


---Applies the appropriate style to the button, based on its state.
---This is called automatically by built-in events.
---@generic self
---@param self self
---@return self
function Button:applyApropriateStyle()
	---@cast self GNUI.Widget.Button
	if self.sprites[2] then
		self.sprites[2]:setVisible(self.isHovered or (self.down and not self.toggle))
	end
	if self.sprites[1] then
		if self.down then
			self.sprites[1]:setStyle(Theme.getStyleFromBox(self, "pressed"))
		elseif self.isHovered then
			self.sprites[1]:setStyle(Theme.getStyleFromBox(self, "hovered"))
		else
			self.sprites[1]:setStyle(Theme.getStyleFromBox(self, "normal"))
		end
	end
	return self
end


---Presses the button and immediately unpresses it.
---@generic self
---@param self self
---@return self
function Button:interact()
	---@cast self GNUI.Widget.Button
	self:applyButtonAction(0, 1)
	if not self.toggle then
		self:applyButtonAction(0, 0)
	end
	return self
end


---Presses the button, holding it down.
---@generic self
---@param self self
---@return self
function Button:press()
	---@cast self GNUI.Widget.Button
	if not self.down then
		self:applyButtonAction(0, 1)
	end
	return self
end


---Releases the button, if it was pressed down in the first place.
---@generic self
---@param self self
---@return self
function Button:release()
	---@cast self GNUI.Widget.Button
	if self.down then
		if self.toggle then
			self:applyButtonAction(0, 1)
		else
			self:applyButtonAction(0, 0)
		end
	end
	return self
end


---Sets if the button should act as a toggle or not.
---@param toggle boolean
---@generic self
---@param self self
---@return self
function Button:setToggle(toggle)
	---@cast self GNUI.Widget.Button
	self.toggle = toggle
	return self
end


---Sets the toggle/pressed state directly and updates visuals.
---@param down boolean
---@param silent boolean?
---@generic self
---@param self self
---@return self
function Button:setDown(down, silent)
	---@cast self GNUI.Widget.Button
	down = down and true or false
	if self.down ~= down then
		self.down = down
		if not silent then
			self.STATE_CHANGED:invoke(down)
			if down then
				self.BUTTON_DOWN:invoke()
			else
				self.BUTTON_UP:invoke()
			end
		end
		self:applyApropriateStyle()
	end
	return self
end


---Sets the style of the sprite of this box, if no sprite exists, it will create one for that given style
---@generic self
---@param self self
---@param variant string?
---@return self
function Button:setStyleVariant(variant)
	variant = variant or "default"
	---@cast self GNUI.Box

	self.variant = variant
	local style = Theme.getStyle(self, variant, "normal")

	if self.sprites[1] then
		self.sprites[1]:setStyle(style)
	else
		style:newInstance(self, 1)
	end

	if not self.sprites[2] then
		Theme.getStyle("box", "highlight", "normal")
			:newInstance(self, 2):setVisible(false)
	end

	self:recalculateMargin()
	self:recalculatePadding()
	self:recalculateMinimumSize()
	self:update()
	return self
end


--────────────────────────-< Layout Parser >-────────────────────────--

---@diagnostic disable: duplicate-doc-field
---@class GNUI.Layout
---@field type "button"?
---@field toggle boolean?
---@field pressed boolean?
---@field onPressed (fun(self: GNUI.Widget.Button))?
---@field onStateChanged (fun(down: boolean))?
---@field onDown (fun())?
---@field onUp (fun())?

---@param layout any
---@param canvas GNUI.Canvas
---@param children GNUI.Box[]
---@param button GNUI.Widget.Button?
---@return GNUI.Widget.Button
function ButtonAPI.parse(layout, canvas, children, button)
	local self = button or Box.parse(layout, canvas, children, ButtonAPI.new)
	---@cast self GNUI.Widget.Button

	if layout.toggle then self:setToggle(layout.toggle) end
	if layout.pressed then self:setDown(true, true) end
	if layout.onPressed then self.PRESSED:register(function() layout.onPressed(self) end) end
	if layout.onStateChanged then self.STATE_CHANGED:register(layout.onStateChanged) end
	if layout.onDown then self.BUTTON_DOWN:register(layout.onDown) end
	if layout.onUp then self.BUTTON_UP:register(layout.onUp) end

	for _, child in ipairs(children) do
		self:addChild(child)
	end

	return self
end

Layout.registerType("button", ButtonAPI.parse)

return ButtonAPI
