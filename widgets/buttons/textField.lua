--[[______   __
  / ____/ | / /  by: GNanimates / https://gnon.top / Discord: @gn68s
 / / __/  |/ / name: GNUI TextField Class
/ /_/ / /|  /  desc: the text field widget for GNUI
\____/_/ |_/ source: link ]]

local BASE = ((...):gsub("/", ".")):match(".+%.GNUI")
local cfg = require(BASE .. ".config") ---@type GNUI.config

local Box = require(cfg.WIDGETS .. ".box") ---@type GNUI.BoxAPI
local Event = require(cfg.EVENT)
local Button = require(cfg.WIDGETS .. ".button") ---@type GNUI.Widget.ButtonAPI

local Style = require(cfg.THEME .. ".init") ---@type GNUI.ThemeAPI
local Layout = require(cfg.LAYOUT .. ".init") ---@type GNUI.LayoutAPI

local utils = require(cfg.UTILS) ---@type GNUI.utils

---@class GNUI.Widget.TextFieldAPI.Event.Confirmed : GN.Event
---@field register fun(self, func: fun(field: string), id: any?)

---@class GNUI.Widget.TextFieldAPI.Event.Discard : GN.Event
---@field register fun(self, func: fun(discarded: string), id: any?)

---@class GNUI.Widget.TextFieldAPI.Event.FieldChanged : GN.Event
---@field register fun(self, func: fun(field: string), id: any?)

---@class GNUI.Widget.TextFieldAPI.Event.CursorChanged : GN.Event
---@field register fun(self, func: fun(cursor: integer, line: integer, col: integer), id: any?)

---@class GNUI.Widget.TextFieldAPI
local TextFieldAPI = {}

---@alias GNUI.TextField.Verifier string
---| "decimal"
---| "integer"
---| "hex"
---| "email"
---| "username"
---| "url"

TextFieldAPI.validators = {
	decimal = function(field)
		return tonumber(field) ~= nil
	end,
	integer = function(field)
		local result = tonumber(field)
		return result ~= nil and result % 1 == 0
	end,
	hex = function(field) return field:match("^#?%x%x%x%x%x%x$") ~= nil end,
	email = function(field) return field:match("^[a-zA-Z0-9_.+-]+@[a-zA-Z0-9-]+%.[a-zA-Z0-9-.]+$") ~= nil end,
	username = function(field) return field:match("^[a-zA-Z0-9_]+$") ~= nil end,
	url = function(field) return field:match("^https?://[%w-_%.%?%.:/%+=&%()%#]+$") ~= nil end,
}

-- Pure-Lua UTF-8 helpers (Figura & LÖVE safe)
local function utf8PrevPos(s, pos)
	if pos <= 0 then return 0 end
	local i = pos - 1
	while i > 0 do
		local b = s:byte(i + 1)
		if not b or b < 128 or b >= 192 then
			break
		end
		i = i - 1
	end
	return i
end

local function utf8NextPos(s, pos)
	local len = #s
	if pos >= len then return len end
	local i = pos + 1
	while i < len do
		local b = s:byte(i + 1)
		if not b or b < 128 or b >= 192 then
			break
		end
		i = i + 1
	end
	return i
end

local function findLineBounds(s, pos)
	local lineStart = 0
	for i = pos, 1, -1 do
		if s:byte(i) == 10 then -- '\n'
			lineStart = i
			break
		end
	end
	local lineEnd = #s
	for i = pos + 1, #s do
		if s:byte(i) == 10 then
			lineEnd = i - 1
			break
		end
	end
	return lineStart, lineEnd
end

---@class GNUI.Widget.TextField : GNUI.Widget.Button
---@field toggle boolean
---@field cursor integer
---@field selectionAnchor integer?
---@field field string
---@field prefix string?
---@field suffix string?
---@field editingField string
---@field placeholder string
---@field validField boolean
---@field multiline boolean
---@field readOnly boolean
---@field maxLength integer?
---@field tabString string
---@field validator (fun(field: string):boolean)?
---@field _undoStack table[]
---@field _redoStack table[]
---@field _lastEmittedField string
---@field FIELD_CONFIRMED GNUI.Widget.TextFieldAPI.Event.Confirmed
---@field FIELD_DISCARDED GNUI.Widget.TextFieldAPI.Event.Discard
---@field FIELD_CHANGED GNUI.Widget.TextFieldAPI.Event.FieldChanged
---@field CURSOR_CHANGED GNUI.Widget.TextFieldAPI.Event.CursorChanged
local TextField = {}
TextField.__index = function(t, i)
	return rawget(t, i)
		or TextField[i]
		or Button.index(t, i)
		or Box.index(t, i)
end
TextField.__style = "textField"
TextField.__type = "TextField"

function TextField.index(t, i)
	return TextField.__index(t, i)
end

TextFieldAPI.index = TextField.index

setmetatable(TextFieldAPI, {
	__index = function(t, i)
		return rawget(t, i) or TextField[i] or Button.index(t, i) or Box.index(t, i)
	end,
})

local MAX_UNDO = 100

---@param box GNUI.Box
---@param canvas GNUI.Canvas
---@param children GNUI.Box[]?
---@return GNUI.Widget.TextField
function TextFieldAPI.new(box, canvas, children)
	local self = Button.new(box, canvas, children)
	---@cast self GNUI.Widget.TextField
	setmetatable(self, TextField)

	self.cursor = 0
	self.selectionAnchor = nil
	self.field = ""
	self.editingField = ""
	self._lastEmittedField = ""
	self.placeholder = ""
	self.toggle = true
	self.validField = true
	self.multiline = false
	self.readOnly = false
	self.maxLength = nil
	self.tabString = "  "
	self._undoStack = {}
	self._redoStack = {}
	self:setWrapText(false)

	self.FIELD_CONFIRMED = Event.new()
	self.FIELD_DISCARDED = Event.new()
	self.FIELD_CHANGED = Event.new()
	self.CURSOR_CHANGED = Event.new()

	self.BUTTON_DOWN:register(function()
		self.editingField = self.field
		self._lastEmittedField = self.editingField
		self.selectionAnchor = nil
		self._undoStack = {}
		self._redoStack = {}
		if self.canvas and self.canvas.setFocus then
			self.canvas:setFocus(self)
		end

		-- Place cursor at click position if cursorPos is available
		if self.canvas and self.canvas.cursorPos and self:isPosInboundingBox(self.canvas.cursorPos) then
			self:_placeCursorFromPoint(self.canvas.cursorPos, false)
		else
			self.cursor = #self.editingField
		end

		self.canvas.CHAR_INPUT:register(function(char)
			if self.readOnly then return true end
			self:_pushUndo()
			self:_insertText(char)
			self:updateTextField(true)
			return true
		end, self.id)

		self.canvas.KEY_INPUT:register(function(scancode, state)
			if state ~= 1 and state ~= 2 then
				return true
			end
			local ctrl = self.canvas and self.canvas.isCtrlDown and self.canvas:isCtrlDown()
			local shift = self.canvas and self.canvas.isShiftDown and self.canvas:isShiftDown()
			local textChanged = false

			if scancode == 263 then -- Left
				self:_moveCursorHorizontal(-1, ctrl, shift)
			elseif scancode == 262 then -- Right
				self:_moveCursorHorizontal(1, ctrl, shift)
			elseif scancode == 265 then -- Up
				self:_moveCursorVertical(-1, shift)
			elseif scancode == 264 then -- Down
				self:_moveCursorVertical(1, shift)
			elseif scancode == 268 then -- Home
				self:_updateSelectionBeforeMove(shift)
				if ctrl then
					self.cursor = 0
				else
					local lineStart = findLineBounds(self.editingField, self.cursor)
					self.cursor = lineStart
				end
			elseif scancode == 269 then -- End
				self:_updateSelectionBeforeMove(shift)
				if ctrl then
					self.cursor = #self.editingField
				else
					local _, lineEnd = findLineBounds(self.editingField, self.cursor)
					self.cursor = lineEnd
				end
			elseif scancode == 65 and ctrl then -- Ctrl+A
				self:selectAll()
			elseif scancode == 67 and ctrl then -- Ctrl+C
				local sel = self:getSelectedText()
				if sel == "" then sel = self.editingField end
				if utils.setClipboard then
					utils.setClipboard(sel)
				end
			elseif scancode == 88 and ctrl then -- Ctrl+X
				if not self.readOnly then
					local sel = self:getSelectedText()
					if sel ~= "" then
						if utils.setClipboard then utils.setClipboard(sel) end
						self:_pushUndo()
						self:deleteSelection()
						textChanged = true
					end
				end
			elseif scancode == 86 and ctrl then -- Ctrl+V
				if not self.readOnly then
					local clip = utils.getClipboard and utils.getClipboard() or ""
					if clip and #clip > 0 then
						clip = clip:gsub("\r\n", "\n"):gsub("\r", "\n")
						if not self.multiline then
							clip = clip:gsub("\n", " ")
						end
						self:_pushUndo()
						self:_insertText(clip)
						textChanged = true
					end
				end
			elseif scancode == 90 and ctrl then -- Ctrl+Z / Ctrl+Shift+Z
				if not self.readOnly then
					if shift then
						textChanged = self:redo()
					else
						textChanged = self:undo()
					end
				end
			elseif scancode == 89 and ctrl then -- Ctrl+Y
				if not self.readOnly then
					textChanged = self:redo()
				end
			elseif scancode == 258 then -- Tab
				if self.multiline and not self.readOnly then
					self:_pushUndo()
					self:_insertText(self.tabString or "  ")
					textChanged = true
				end
			elseif scancode == 257 or scancode == 335 then -- Enter / Keypad Enter
				if self.multiline then
					if not self.readOnly then
						self:_pushUndo()
						self:_insertText("\n")
						textChanged = true
					end
				else
					self:confirm()
					return true
				end
			elseif scancode == 256 then -- Escape
				self:discard()
				return true
			elseif scancode == 259 then -- Backspace
				if not self.readOnly then
					if self:hasSelection() then
						self:_pushUndo()
						self:deleteSelection()
						textChanged = true
					elseif self.cursor > 0 then
						self:_pushUndo()
						if ctrl then
							local before = self.editingField:sub(1, self.cursor)
							local from = before:find("%S+%s*$") or before:find("%s+$") or 1
							self.editingField = self.editingField:sub(1, from - 1) .. self.editingField:sub(self.cursor + 1)
							self.cursor = from - 1
						else
							local prev = utf8PrevPos(self.editingField, self.cursor)
							self.editingField = self.editingField:sub(1, prev) .. self.editingField:sub(self.cursor + 1)
							self.cursor = prev
						end
						textChanged = true
					end
				end
			elseif scancode == 261 then -- Delete
				if not self.readOnly then
					if self:hasSelection() then
						self:_pushUndo()
						self:deleteSelection()
						textChanged = true
					elseif self.cursor < #self.editingField then
						self:_pushUndo()
						if ctrl then
							local after = self.editingField:sub(self.cursor + 1)
							local _, to = after:find("^%s*%S+")
							if not to then _, to = after:find("^%s+") end
							to = to or 1
							self.editingField = self.editingField:sub(1, self.cursor) .. self.editingField:sub(self.cursor + to + 1)
						else
							local nxt = utf8NextPos(self.editingField, self.cursor)
							self.editingField = self.editingField:sub(1, self.cursor) .. self.editingField:sub(nxt + 1)
						end
						textChanged = true
					end
				end
			end

			self:updateTextField(textChanged)
			return true
		end, self.id)

		self.canvas.MOUSE_INPUT:register(function(button, state)
			if self.canvas.hoveredBox == self then
				if button == 0 and state == 1 and self.canvas.cursorPos then
					local shift = self.canvas.isShiftDown and self.canvas:isShiftDown()
					self:_placeCursorFromPoint(self.canvas.cursorPos, shift)
					self:updateTextField(false)
				end
				return true
			elseif state == 1 then
				self:confirm()
			end
		end, self.id)

		self:updateTextField(false)
	end, "__core")

	self.BUTTON_UP:register(function()
		if self.canvas then
			self.canvas.CHAR_INPUT:remove(self.id)
			self.canvas.MOUSE_INPUT:remove(self.id)
			self.canvas.KEY_INPUT:remove(self.id)
			if self.canvas.getFocus and self.canvas:getFocus() == self then
				self.canvas:setFocus(nil)
			end
		end
		self.selectionAnchor = nil
		self:updateTextField(false)
	end, "__core")

	return self
end

--────────────────────────-< Selection & Undo Helpers >-────────────────────────--

---@private
function TextField:_pushUndo()
	local stack = self._undoStack
	stack[#stack + 1] = { text = self.editingField, cursor = self.cursor, anchor = self.selectionAnchor }
	if #stack > MAX_UNDO then
		table.remove(stack, 1)
	end
	self._redoStack = {}
end

---@return boolean
function TextField:undo()
	local stack = self._undoStack
	if #stack == 0 then return false end
	self._redoStack[#self._redoStack + 1] = { text = self.editingField, cursor = self.cursor, anchor = self.selectionAnchor }
	local snap = table.remove(stack)
	self.editingField = snap.text
	self.cursor = math.clamp(snap.cursor, 0, #self.editingField)
	self.selectionAnchor = snap.anchor
	return true
end

---@return boolean
function TextField:redo()
	local stack = self._redoStack
	if #stack == 0 then return false end
	self._undoStack[#self._undoStack + 1] = { text = self.editingField, cursor = self.cursor, anchor = self.selectionAnchor }
	local snap = table.remove(stack)
	self.editingField = snap.text
	self.cursor = math.clamp(snap.cursor, 0, #self.editingField)
	self.selectionAnchor = snap.anchor
	return true
end

---@return boolean
function TextField:hasSelection()
	return self.selectionAnchor ~= nil and self.selectionAnchor ~= self.cursor
end

---@return integer, integer
function TextField:getSelectionRange()
	if not self.selectionAnchor then
		return self.cursor, self.cursor
	end
	if self.selectionAnchor < self.cursor then
		return self.selectionAnchor, self.cursor
	else
		return self.cursor, self.selectionAnchor
	end
end

---@return string
function TextField:getSelectedText()
	if not self:hasSelection() then return "" end
	local a, b = self:getSelectionRange()
	return self.editingField:sub(a + 1, b)
end

---@generic self
---@param self self
---@return self
function TextField:selectAll()
	---@cast self GNUI.Widget.TextField
	self.selectionAnchor = 0
	self.cursor = #self.editingField
	return self
end

---@generic self
---@param self self
---@return self
function TextField:clearSelection()
	---@cast self GNUI.Widget.TextField
	self.selectionAnchor = nil
	return self
end

function TextField:deleteSelection()
	if not self:hasSelection() then return end
	local a, b = self:getSelectionRange()
	self.editingField = self.editingField:sub(1, a) .. self.editingField:sub(b + 1)
	self.cursor = a
	self.selectionAnchor = nil
end

---@private
---@param str string
function TextField:_insertText(str)
	if self:hasSelection() then
		self:deleteSelection()
	end
	if self.maxLength then
		local remain = self.maxLength - #self.editingField
		if remain <= 0 then return end
		if #str > remain then
			str = str:sub(1, remain)
		end
	end
	self.editingField = self.editingField:sub(1, self.cursor) .. str .. self.editingField:sub(self.cursor + 1)
	self.cursor = self.cursor + #str
	self.selectionAnchor = nil
end

---@private
---@param shift boolean
function TextField:_updateSelectionBeforeMove(shift)
	if shift then
		if not self.selectionAnchor then
			self.selectionAnchor = self.cursor
		end
	else
		self.selectionAnchor = nil
	end
end

---@private
---@param dir integer -1 or 1
---@param ctrl boolean
---@param shift boolean
function TextField:_moveCursorHorizontal(dir, ctrl, shift)
	if not shift and self:hasSelection() then
		local a, b = self:getSelectionRange()
		self.cursor = dir < 0 and a or b
		self.selectionAnchor = nil
		return
	end
	self:_updateSelectionBeforeMove(shift)
	if dir < 0 then
		if ctrl then
			local before = self.editingField:sub(1, self.cursor)
			local from = before:find("%S+%s*$") or before:find("%s+$") or 1
			self.cursor = from - 1
		else
			self.cursor = utf8PrevPos(self.editingField, self.cursor)
		end
	else
		if ctrl then
			local after = self.editingField:sub(self.cursor + 1)
			local _, to = after:find("^%s*%S+")
			if not to then _, to = after:find("^%s+") end
			self.cursor = math.min(self.cursor + (to or 0), #self.editingField)
		else
			self.cursor = utf8NextPos(self.editingField, self.cursor)
		end
	end
end

---@private
---@param dir integer -1 (up) or 1 (down)
---@param shift boolean
function TextField:_moveCursorVertical(dir, shift)
	self:_updateSelectionBeforeMove(shift)
	local s = self.editingField
	local lineStart, lineEnd = findLineBounds(s, self.cursor)
	local colWidth = utils.getTextWidth(s:sub(lineStart + 1, self.cursor))

	if dir < 0 then
		if lineStart == 0 then
			self.cursor = 0
			return
		end
		local prevLineEnd = lineStart - 1
		local prevLineStart = findLineBounds(s, prevLineEnd)
		local prevLine = s:sub(prevLineStart + 1, prevLineEnd)
		local chars = utils.LengthToCharCount(prevLine, colWidth)
		self.cursor = prevLineStart + chars
	else
		if lineEnd >= #s then
			self.cursor = #s
			return
		end
		local nextLineStart = lineEnd + 1
		local _, nextLineEnd = findLineBounds(s, nextLineStart)
		local nextLine = s:sub(nextLineStart + 1, nextLineEnd)
		local chars = utils.LengthToCharCount(nextLine, colWidth)
		self.cursor = nextLineStart + chars
	end
end

---@private
---@param absPoint Vector2
---@param extendSelection boolean
function TextField:_placeCursorFromPoint(absPoint, extendSelection)
	self:_updateSelectionBeforeMove(extendSelection)
	local pad = self:getPadding()
	local scale = self.textScale or 1
	local localX = math.max(0, (absPoint.x - self.absPos.x - pad.x) / scale)
	local localY = math.max(0, (absPoint.y - self.absPos.y - pad.y) / scale)
	local prefixW = (self.prefix and #self.prefix > 0) and utils.getTextWidth(self.prefix) or 0

	if not self.multiline then
		local chars = utils.LengthToCharCount(self.editingField, math.max(0, localX - prefixW))
		self.cursor = math.clamp(chars, 0, #self.editingField)
		return
	end

	local lineH = utils.getLineHeight and utils.getLineHeight() or 10
	local targetLine = math.max(1, math.floor(localY / math.max(1, lineH)) + 1)

	local curLine = 1
	local pos = 0
	local s = self.editingField
	while curLine < targetLine and pos < #s do
		local nl = s:find("\n", pos + 1, true)
		if not nl then break end
		pos = nl
		curLine = curLine + 1
	end
	local lineStart, lineEnd = findLineBounds(s, pos)
	local lineText = s:sub(lineStart + 1, lineEnd)
	local chars = utils.LengthToCharCount(lineText, localX)
	self.cursor = math.clamp(lineStart + chars, 0, #s)
end

--────────────────────────-< Public API >-────────────────────────--

---Returns 1-based (line, col) of the current cursor position.
---@return integer line, integer col
function TextField:getLineAndCol()
	local s = self:getActiveField()
	local cur = math.clamp(self.cursor, 0, #s)
	local line = 1
	local lastNl = 0
	for i = 1, cur do
		if s:byte(i) == 10 then
			line = line + 1
			lastNl = i
		end
	end
	return line, (cur - lastNl) + 1
end

---@param field string
---@generic self
---@param self self
---@return self
function TextField:setField(field)
	---@cast self GNUI.Widget.TextField
	field = tostring(field or "")
	if self.field ~= field then
		self.field = field
		if not self.down then
			self.editingField = field
			self.cursor = #self.field
			self.selectionAnchor = nil
		end
		self:updateTextField(false)
	end
	return self
end

---@param field string
---@generic self
---@param self self
---@return self
function TextField:setEditingField(field)
	---@cast self GNUI.Widget.TextField
	field = tostring(field or "")
	if self.down and self.editingField ~= field then
		self.editingField = field
		self.cursor = math.min(self.cursor, #self.editingField)
		self.selectionAnchor = nil
		self:updateTextField(true)
	end
	return self
end

---@param placeholder string
---@generic self
---@param self self
---@return self
function TextField:setPlaceholder(placeholder)
	---@cast self GNUI.Widget.TextField
	if self.placeholder ~= placeholder then
		self.placeholder = placeholder
		self:updateTextField(false)
	end
	return self
end

---@param isMultiline boolean
---@generic self
---@param self self
---@return self
function TextField:setMultiline(isMultiline)
	---@cast self GNUI.Widget.TextField
	self.multiline = isMultiline and true or false
	if self.multiline then
		self:setTextAlignment(-1, -1)
		self:setWrapText(true)
	else
		self:setWrapText(false)
	end
	self:updateTextField(false)
	return self
end

---@param readOnly boolean
---@generic self
---@param self self
---@return self
function TextField:setReadOnly(readOnly)
	---@cast self GNUI.Widget.TextField
	self.readOnly = readOnly and true or false
	return self
end

---@param maxLength integer?
---@generic self
---@param self self
---@return self
function TextField:setMaxLength(maxLength)
	---@cast self GNUI.Widget.TextField
	self.maxLength = maxLength
	return self
end

---@generic self
---@param self self
---@return self
function TextField:discard()
	---@cast self GNUI.Widget.TextField
	if self.down then
		local discarded = self.editingField
		self.editingField = self.field
		self.cursor = #self.field
		self.selectionAnchor = nil
		self.FIELD_DISCARDED:invoke(discarded)
		self:release()
	end
	return self
end

---@generic self
---@param self self
---@return self
function TextField:confirm()
	---@cast self GNUI.Widget.TextField
	if self.down then
		if not self.validator or self.validator(self.editingField) then
			self.field = self.editingField
			self.selectionAnchor = nil
			self.FIELD_CONFIRMED:invoke(self.field)
			self:release()
		else
			self:discard()
		end
	end
	return self
end

---@return string
function TextField:getActiveField()
	if self.down then
		return self.editingField
	else
		return self.field
	end
end

---@param prefix string?
---@generic self
---@param self self
---@return self
function TextField:setPrefix(prefix)
	---@cast self GNUI.Widget.TextField
	self.prefix = prefix
	self:updateTextField(false)
	return self
end

---@param suffix string?
---@generic self
---@param self self
---@return self
function TextField:setSuffix(suffix)
	---@cast self GNUI.Widget.TextField
	self.suffix = suffix
	self:updateTextField(false)
	return self
end

---@param textChanged boolean?
---@generic self
---@param self self
---@return self
function TextField:updateTextField(textChanged)
	---@cast self GNUI.Widget.TextField
	local prefix = self.prefix or ""
	local suffix = self.suffix or ""
	if self.down then
		if textChanged and self.editingField ~= self._lastEmittedField then
			self._lastEmittedField = self.editingField
			if not self.validator or self.validator(self.editingField) then
				self.FIELD_CHANGED:invoke(self.editingField)
			end
		end
		local line, col = self:getLineAndCol()
		self.CURSOR_CHANGED:invoke(self.cursor, line, col)

		if self:hasSelection() then
			local a, b = self:getSelectionRange()
			local before = self.editingField:sub(1, a)
			local selected = self.editingField:sub(a + 1, b)
			local after = self.editingField:sub(b + 1)
			local spans = {}
			if #prefix > 0 then spans[#spans + 1] = { text = prefix } end
			if #before > 0 then spans[#spans + 1] = { text = before } end
			if self.cursor == a then
				spans[#spans + 1] = { text = "|", color = "#55ff99" }
			end
			spans[#spans + 1] = { text = selected, color = "#66d9ff" }
			if self.cursor == b then
				spans[#spans + 1] = { text = "|", color = "#55ff99" }
			end
			if #after > 0 then spans[#spans + 1] = { text = after } end
			if #suffix > 0 then spans[#spans + 1] = { text = suffix } end
			self:setText(spans)
		else
			local before = self.editingField:sub(1, self.cursor)
			local after = self.editingField:sub(self.cursor + 1)
			self:setText({
				{ text = prefix .. before },
				{ text = "|", color = "#55ff99" },
				{ text = after .. suffix },
			})
		end
	else
		if #self.field == 0 then
			self:setText(self.placeholder)
		else
			self:setText(prefix .. self.field .. suffix)
		end
	end

	local isValid = true
	if self.validator then
		isValid = self.validator(self:getActiveField())
	end

	if isValid ~= self.validField then
		self.validField = isValid
		self:applyApropriateStyle()
	end

	return self
end

---@generic self
---@param self self
---@return self
function TextField:applyApropriateStyle()
	---@cast self GNUI.Widget.TextField
	if self.sprites[2] then
		self.sprites[2]:setVisible(self.isHovered and not self.down)
	end
	if not self.sprites[1] then return self end
	if self.down then
		if self.validField then
			self.sprites[1]:setStyle(Style.getStyleFromBox(self, "active"))
		else
			self.sprites[1]:setStyle(Style.getStyleFromBox(self, "invalid"))
		end
	else
		if #self.field == 0 then
			self.sprites[1]:setStyle(Style.getStyleFromBox(self, "empty"))
		else
			self.sprites[1]:setStyle(Style.getStyleFromBox(self, "normal"))
		end
	end
	return self
end

function TextField:free()
	if self.canvas then
		self.canvas.CHAR_INPUT:remove(self.id)
		self.canvas.MOUSE_INPUT:remove(self.id)
		self.canvas.KEY_INPUT:remove(self.id)
		if self.canvas.getFocus and self.canvas:getFocus() == self then
			self.canvas:setFocus(nil)
		end
	end
	Box.free(self)
end

--────────────────────────-< Layout Parser >-────────────────────────--

---@diagnostic disable: duplicate-doc-field
---@class GNUI.Layout
---@field type "textField"?
---@field field string?
---@field placeholder string?
---@field multiline boolean?
---@field readOnly boolean?
---@field maxLength integer?
---@field validator (GNUI.TextField.Verifier|fun(field: string):boolean)?
---@field prefix string?
---@field suffix string?
---@field onChanged (fun(field: string))?
---@field onConfirmed (fun(field: string))?
---@field onDiscarded (fun(discarded: string))?

---@param layout any
---@param canvas GNUI.Canvas
---@param children GNUI.Box[]
---@param textField GNUI.Widget.TextField?
---@return GNUI.Widget.TextField
function TextFieldAPI.parse(layout, canvas, children, textField)
	local box = textField or Box.parse(layout, canvas, children, TextFieldAPI.new)
	---@cast box GNUI.Widget.TextField
	if layout.field ~= nil then box:setField(layout.field) end
	if layout.placeholder ~= nil then box:setPlaceholder(layout.placeholder) end
	if layout.multiline ~= nil then box:setMultiline(layout.multiline) end
	if layout.readOnly ~= nil then box:setReadOnly(layout.readOnly) end
	if layout.maxLength ~= nil then box:setMaxLength(layout.maxLength) end
	if layout.prefix ~= nil then box:setPrefix(layout.prefix) end
	if layout.suffix ~= nil then box:setSuffix(layout.suffix) end

	if layout.validator then
		if type(layout.validator) == "function" then
			box.validator = layout.validator
		else
			box.validator = TextFieldAPI.validators[layout.validator]
		end
	end
	if layout.onChanged then box.FIELD_CHANGED:register(layout.onChanged) end
	if layout.onConfirmed then box.FIELD_CONFIRMED:register(layout.onConfirmed) end
	if layout.onDiscarded then box.FIELD_DISCARDED:register(layout.onDiscarded) end

	box:updateTextField(false)
	box:applyApropriateStyle()
	return box
end

Layout.registerType("textField", TextFieldAPI.parse)

return TextFieldAPI
