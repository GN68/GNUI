---@diagnostic disable: duplicate-doc-field
---@class GNUI.LayoutAPI
local LayoutAPI = {}

---@class GNUI.Layout
---@field [integer] GNUI.Layout|GNUI.Layout[]?
---@field children GNUI.Layout[]?
---@field style string|GNUI.StyleEntry?
---@field ref (fun(widget: GNUI.Box))?
---@field events table<string, function>?

local elements = {}

---@param type string
---@param callback fun(layout:GNUI.Layout,canvas:GNUI.Canvas,children:GNUI.Box[]):GNUI.Box
function LayoutAPI.registerType(type, callback)
	elements[type] = callback
end

---@param tbl table
---@return boolean
local function isLayoutList(tbl)
	if type(tbl) ~= "table" then return false end
	-- A layout node has string keys like type/text/style/sizing/etc.
	-- A plain list of children only has integer keys (or is empty).
	for k in pairs(tbl) do
		if type(k) ~= "number" then
			return false
		end
	end
	return true
end

---@param canvas GNUI.Canvas
---@param layout GNUI.Layout
---@return GNUI.Box
local function parseEntry(canvas, layout)
	assert(layout, "No layout given")
	assert(canvas, "No canvas given")
	local widgetType = layout.type or "box"
	local parser = elements[widgetType]
	if not parser then
		error("Unknown element type: " .. tostring(widgetType), 2)
	end

	local children = {}
	-- Support three clean child styles without mutating the input table:
	-- 1) children = { child1, child2, ... }
	-- 2) { { child1, child2, ... } } (legacy nested list in [1])
	-- 3) { child1, child2, ... } (direct array entries in layout)
	local childSpecs = nil
	if type(layout.children) == "table" then
		childSpecs = layout.children
	elseif type(layout[1]) == "table" then
		if #layout == 1 and isLayoutList(layout[1]) then
			childSpecs = layout[1]
		else
			childSpecs = layout
		end
	end

	if childSpecs then
		for i = 1, #childSpecs do
			local childLayout = childSpecs[i]
			if type(childLayout) == "table" then
				children[#children + 1] = parseEntry(canvas, childLayout)
			end
		end
	end

	local ok, box = pcall(parser, layout, canvas, children)
	if not ok then
		error("Failed to parse layout: " .. tostring(widgetType) .. "\n" .. tostring(box), 2)
	end

	-- Optional generic event map: events = { PRESSED = fn, MOUSE_INPUT = fn, ... }
	if type(layout.events) == "table" then
		for eventName, fn in pairs(layout.events) do
			if box[eventName] and box[eventName].register and type(fn) == "function" then
				box[eventName]:register(fn)
			end
		end
	end

	-- Optional ref callback for capturing a widget handle inline
	if type(layout.ref) == "function" then
		layout.ref(box)
	end

	return box
end

---@param canvas GNUI.Canvas
---@param layout GNUI.Layout
---@return GNUI.Box
function LayoutAPI.parse(canvas, layout)
	return parseEntry(canvas, layout)
end

return LayoutAPI
