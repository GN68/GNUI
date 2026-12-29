--[[______   __
  / ____/ | / /  by: GNanimates / https://gnon.top / Discord: @gn68s
 / / __/  |/ / name: GNUI Checkbox Widget
/ /_/ / /|  /  desc: A toggleable checkbox widget with a label
\____/_/ |_/ source: link ]]

local BASE = ((...):gsub("/", ".")):match(".+%.GNUI")
local cfg = require(BASE .. ".config") ---@type GNUI.config

local Box = require(cfg.WIDGETS .. ".box") ---@type GNUI.BoxAPI
local Button = require(cfg.WIDGETS .. ".button") ---@type GNUI.Widget.ButtonAPI
local Event = require(cfg.EVENT)
local Layout = require(cfg.LAYOUT .. ".init") ---@type GNUI.LayoutAPI

---@class GNUI.Widget.CheckboxAPI
local CheckboxAPI = {}

---@class Event.GNUI.Checkbox.ValueChanged : GN.Event
---@field register fun(self, func: fun(checked: boolean), id: any?)

---@class GNUI.Widget.Checkbox : GNUI.Widget.Button
---@field checked boolean
---@field label string
---@field VALUE_CHANGED Event.GNUI.Checkbox.ValueChanged
local Checkbox = {}
Checkbox.__index = function(t, i)
	return rawget(t, i)
		or Checkbox[i]
		or Button.index(t, i)
		or Box.index(t, i)
end
Checkbox.__style = "button"
Checkbox.__type = "Checkbox"

function CheckboxAPI.index(t, i)
	return Checkbox.__index(t, i)
end

---@param box GNUI.Box
---@param canvas GNUI.Canvas
---@param children GNUI.Box[]?
---@return GNUI.Widget.Checkbox
function CheckboxAPI.new(box, canvas, children)
	local self = Button.new(box, canvas, children)
	---@cast self GNUI.Widget.Checkbox
	setmetatable(self, Checkbox)

	self.toggle = true
	self.checked = false
	self.label = ""
	self.VALUE_CHANGED = Event.new()

	self.STATE_CHANGED:register(function(down)
		self.checked = down
		self:_updateLabel()
		self.VALUE_CHANGED:invoke(self.checked)
	end, "__checkbox")

	self:setTextAlignment(-1, 0)
	self:setWrapText(false)
	return self
end

---@private
function Checkbox:_updateLabel()
	local mark = self.checked and "[x] " or "[ ] "
	local txt = self.label or ""
	Box.setText(self, mark .. txt)
end

---@param checked boolean
---@param silent boolean?
---@generic self
---@param self self
---@return self
function Checkbox:setChecked(checked, silent)
	---@cast self GNUI.Widget.Checkbox
	checked = checked and true or false
	self.checked = checked
	self:setDown(checked, true)
	self:_updateLabel()
	if not silent then
		self.VALUE_CHANGED:invoke(checked)
	end
	return self
end

---@return boolean
function Checkbox:isChecked()
	return self.checked
end

---@param label string
---@generic self
---@param self self
---@return self
function Checkbox:setLabel(label)
	---@cast self GNUI.Widget.Checkbox
	self.label = tostring(label or "")
	self:_updateLabel()
	return self
end

--────────────────────────-< Layout Parser >-────────────────────────--

---@diagnostic disable: duplicate-doc-field
---@class GNUI.Layout
---@field type "checkbox"?
---@field checked boolean?
---@field label string?
---@field onChanged (fun(checked: boolean))?

---@param layout any
---@param canvas GNUI.Canvas
---@param children GNUI.Box[]
---@param checkbox GNUI.Widget.Checkbox?
---@return GNUI.Widget.Checkbox
function CheckboxAPI.parse(layout, canvas, children, checkbox)
	local self = checkbox or Box.parse(layout, canvas, children, CheckboxAPI.new)
	---@cast self GNUI.Widget.Checkbox

	if not layout.style then
		self:setStyleVariant("secondary")
	end
	self.label = tostring(layout.label or layout.text or "")
	self:setChecked(layout.checked == true, true)
	if layout.onChanged then
		self.VALUE_CHANGED:register(layout.onChanged)
	end

	return self
end

Layout.registerType("checkbox", CheckboxAPI.parse)

return CheckboxAPI
