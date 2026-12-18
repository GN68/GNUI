--[[______   __
  / ____/ | / /  by: GNanimates / https://gnon.top / Discord: @gn68s
 / / __/  |/ / name: Internal Primitive BoxAPI
/ /_/ / /|  /  desc: meant to be used by widgets, use the Widget Box API for anything else
\____/_/ |_/ source: link ]] ---@diagnostic disable: duplicate-doc-field
local BASE = ((...):gsub("/", ".")):match(".+%.GNUI")
local cfg = require(BASE .. ".config") ---@type GNUI.config

local Style = require(cfg.THEME .. ".init") ---@type GNUI.ThemeAPI

local gncommon = require(cfg.GN_COMMON) ---@type GNCommon
local utils = require(cfg.UTILS) ---@type GNUI.utils
local Event = require(cfg.EVENT) ---@type GN.Event

local Layout = require(cfg.LAYOUT .. ".init") ---@type GNUI.LayoutAPI

local abs = math.abs

---@class GNUI.Primitive.BoxAPI
local BoxAPI = {}

---@alias GNUI.Box.SizingMode string
---| "FIXED"
---| "FIT"
---| "FILL"

---@alias GNUI.Box.LayoutMode string?
---| "VERTICAL"
---| "HORIZONTAL"
---| "VERTICAL_REVERSED"
---| "HORIZONTAL_REVERSED"
---| "VERTICAL_WRAP"
---| "HORIZONTAL_WRAP"
---| "FIXED"
---| {size?:fun(self:GNUI.Box,children:GNUI.Box[],isY:boolean):(Vector2|number)?,pos?:fun(self:GNUI.Box,children:GNUI.Box[],isY:boolean)}

---@class GNUI.Box.Event.CharInput : GN.Event
---@field register fun(self,func:fun(char: string))

---@class GNUI.Box.Event.KeyInput : GN.Event
---@field register fun(self,func:fun(scancode:integer, state:integer))

---@class GNUI.Box.Event.MouseInput : GN.Event
---@field register fun(self,func:fun(button:integer,state:integer))

---@class GNUI.Box.Event.ScrollInput : GN.Event
---@field register fun(self,func:(fun(x:integer,y:integer):boolean?),id:any?)

---@class GNUI.Box.Event.CursorPresenceChanged : GN.Event
---@field register fun(self,func:fun(inside: boolean))

---@alias GNUI.Box.Flags string
---| "dim"
---| "pos"
---| "extents"
---| "color"
---| "text"
---| "visibility"

---@class GNUI.Box
---@field display GNUI.Render.Display
---
---@field offsetPos Vector2
---@field pos Vector2
---@field size Vector2
---@field minSize Vector2
---@field maxSize Vector2
---@field padding Vector4
---@field margin Vector4
---
---@field finalPos Vector2
---@field finalSize Vector2
---@field finalMinSize Vector2
---@field finalMaxSize Vector2
---@field finalPadding Vector4
---@field finalMargin Vector4
---
---@field bounds Vector4
---
---@field SIZE_CHANGED GN.Event # called after size is changed for this element
---@field POSITION_CHANGED GN.Event # called after position is changed for this element
---
---@field sizing {x:GNUI.Box.SizingMode,y:GNUI.Box.SizingMode}
---
---@field childGap number
---
---@field layout GNUI.Box.LayoutMode?
---
---@field parent GNUI.Box?
---@field childIndex integer
---@field children GNUI.Box[]
---@field namedChildren table<string,GNUI.Box>
---@field childAlign Vector2
---@field growDirection Vector2
---@field childrenOffset Vector2
---@field clipChildren boolean
---@field isClipped boolean
---@field clipHidden boolean
---@field pendingClippedSprites boolean
---@field crop Vector4
---@field clipDist Vector4
---@field scroll Vector2
---
---@field visible boolean
---@field color Vector3
---@field id integer
---
---@field absPos Vector2
---@field absSize Vector2
---@field absMinSize Vector2
---@field absMaxSize Vector2
---@field absPadding Vector4
---@field absMargin Vector4
---@field absBounds Vector4
---
---@field text string[]
---@field textColor Vector3
---@field textScale number
---@field textAlignment Vector2
---@field wrapText boolean
---
---@field flaggedUpdate boolean
---@field canvas GNUI.Canvas
---
---@field variant string?
---@field visualID integer
---@field sprites table<any,GNUI.Sprite> # middle man style handling
---
---@field captureInput boolean
---@field isHovered boolean
---
---@field z number
---@field zScale number
---
---@field flags table<GNUI.Box.Flags,boolean?>
---
---@field prevFinalSize Vector2?
---
---@field CURSOR_PRESENCE_CHANGED GNUI.Box.Event.CursorPresenceChanged
---@field KEY_INPUT GNUI.Box.Event.KeyInput
---@field CHAR_INPUT GNUI.Box.Event.CharInput
---@field MOUSE_INPUT GNUI.Box.Event.MouseInput
---@field SCROLL_INPUT GNUI.Box.Event.ScrollInput
---
---@field UNHANDLED_KEY_INPUT GNUI.Box.Event.KeyInput
---@field UNHANDLED_CHAR_INPUT GNUI.Box.Event.CharInput
---@field UNHANDLED_MOUSE_INPUT GNUI.Box.Event.MouseInput
---@field UNHANDLED_SCROLL_INPUT GNUI.Box.Event.ScrollInput
---
---@field CHILD_ADDED GN.Event
---@field CHILD_REMOVED GN.Event
---@field CHILDREN_ORDER_CHANGED GN.Event
local Box = {}
Box.__index = function(t, i)
	return rawget(t, i) or Box[i] or rawget(t, "children")[i] or
		 rawget(t, "namedChildren")[i]
end
Box.__style = "box"


---Internal indexing function for Box instances.
---@param t GNUI.Box
---@param i any
---@return any
function BoxAPI.index(t, i)
	return Box.__index(t, i)
end


local nextFree = 1


---Creates a new box, the fundemental primitive element of GNUI.
---@param canvas GNUI.Canvas
---@return GNUI.Box
function BoxAPI.new(canvas)
	local self = {

		offsetPos = vec(0,0),
		pos = vec(0, 0),
		size = vec(-1, -1),
		minSize = nil,
		maxSize = vec(math.huge, math.huge),
		padding = nil,
		margin = nil,

		finalPos = vec(0, 0),
		finalSize = vec(0, 0),
		finalMinSize = vec(0, 0),
		finalMaxSize = vec(0, 0),
		finalPadding = vec(0, 0, 0, 0),
		finalMargin = vec(0, 0, 0, 0),
		finalChildGap = 0,

		bounds = vec(0, 0, 0, 0),

		SIZE_CHANGED = Event.new(),
		POSITION_CHANGED = Event.new(),

		sizing = { x = "FIXED", y = "FIXED" },

		childGap = nil,

		layout = "FIXED",

		parent = nil,
		childIndex = 0,
		children = {},
		namedChildren = {},
		childAlign = vec(-1, -1),
		growDirection = vec(1, 1),
		childrenOffset = vec(0, 0),
		clipChildren = false,
		isClipped = false,
		clipHidden = false,
		pendingClippedSprites = false,
		crop = vec(0, 0, 0, 0),
		clipDist = vec(-math.huge, -math.huge, -math.huge, -math.huge),

		visible = true,
		color = vec(1, 1, 1),
		id = nextFree,

		absPos = vec(0, 0),
		prevFinalSize = vec(0, 0),
		pendingDim = false,
		pendingPos = false,
		pendingVisual = false,

		text = {},
		textScale = 1,
		
		wrapText = true,

		canvas = canvas,
		visualID = canvas and canvas.display:newVisual(),

		sprites = {},
		tasks = {},

		captureInput = true,
		isHovered = false,

		z = 0,
		zScale = 1,

		flags = {},

		CURSOR_PRESENCE_CHANGED = Event.new(),
		KEY_INPUT = Event.new(),
		CHAR_INPUT = Event.new(),
		MOUSE_INPUT = Event.new(),
		SCROLL_INPUT = Event.new(),

		UNHANDLED_KEY_INPUT = Event.new(),
		UNHANDLED_CHAR_INPUT = Event.new(),
		UNHANDLED_MOUSE_INPUT = Event.new(),
		UNHANDLED_SCROLL_INPUT = Event.new(),
		
		CHILD_ADDED = Event.new(),
		CHILD_REMOVED = Event.new(),
		CHILDREN_ORDER_CHANGED = Event.new(),
	}
	nextFree = nextFree + 1

	setmetatable(self, Box)
	return self
end


---@param name string
---@return GNUI.Box
function Box:setName(name)
	if self.parent and self.name then
		self.parent.namedChildren[self.name] = nil
	end
	if self.parent and name then
		self.parent.namedChildren[name] = self
	end
	self.name = name
	return self
end


---Sets the position of the box,
---note that position only applies if the parent box dosent automatically handle it
---@overload fun(self: GNUI.Box ,pos : Vector2): GNUI.Box
---@param x number?
---@param y number?
---@generic self
---@param self self
---@return self
function Box:setPos(x, y)
	---@cast self GNUI.Box
	local newPos = gncommon.vec2(x, y, self.pos)
	if newPos ~= self.pos then
		self.pos = newPos
		self:update("pos")
	end
	return self
end


---Sets the offset position of the box,
---@overload fun(self: GNUI.Box ,pos : Vector2): GNUI.Box
---@param x number?
---@param y number?
---@generic self
---@param self self
---@return self
function Box:setOffsetPos(x, y)
	---@cast self GNUI.Box
	local newPos = gncommon.vec2(x, y, self.offsetPos)
	if newPos ~= self.offsetPos then
		local dx = newPos.x - self.offsetPos.x
		local dy = newPos.y - self.offsetPos.y
		self.offsetPos = newPos
---@diagnostic disable-next-line: undefined-field
		if self.parent and (type(self.parent.layout) == "table" or self.parent.__type == "Container") then
			self.parent:update("pos")
		else
			self.finalPos.x = self.finalPos.x + dx
			self.finalPos.y = self.finalPos.y + dy
			self:update("pos")
		end
	end
	return self
end


---Returns the local offset position of this box.
---@return Vector2
function Box:getOffsetPos()
	return self.offsetPos
end


---Returns the final calculated local position of this box.
---@return Vector2
function Box:getPos()
	return self.finalPos
end


---Returns the absolute global screen position of this box.
---@return Vector2
function Box:getGlobalPos()
	return self.absPos
end


---Recursively prints the box hierarchy tree to stdout.
---@param box GNUI.Box
---@param level integer
local function printTree(box,level)
	print(string.rep("\t",level) .. (box.name or (type(box)..box.id)))
	for key, value in pairs(box.children) do
		printTree(value,level+1)
	end
end


---Prints the entire box hierarchy tree starting from this box.
function Box:printTree()
	printTree(self,0)
	print("----------------")
end


---Returns the global bounding box (left, top, right, bottom) of this box and its children.
---@return Vector4
function Box:getGlobalBounds()
---@diagnostic disable-next-line: return-type-mismatch
	return self.bounds + self.absPos.xyxy
end


---@generic self
---@param self self
---@return self
---@overload fun(self: GNUI.Box ,leftTop: Vector2, rightBottom: Vector2): GNUI.Box
---@overload fun(self: GNUI.Box ,leftTopRightBottom: Vector4): GNUI.Box
---@param left number
---@param top number
---@param right number
---@param bottom number
function Box:setMargin(left, top, right, bottom)
	---@cast self GNUI.Box
	self.margin = left and gncommon.vec4(left, top, right, bottom) or nil
	self:recalculateMargin()
	self:recalculateMinimumSize()
	self:update("dim")
	return self
end


---Recalculates the final margin of this box, taking sprite styles into account.
function Box:recalculateMargin()
	if self.margin then
		self.finalMargin = self.margin:copy()
	else
		local margin = vec(0, 0, 0, 0)
		for key, sprite in pairs(self.sprites) do
			if sprite.style and sprite.style.margin then
				local styleMargin = sprite.style.margin
				margin.x = (abs(margin.x) <= abs(styleMargin.x)) and styleMargin.x or margin.x
				margin.y = (abs(margin.y) <= abs(styleMargin.y)) and styleMargin.y or margin.y
				margin.z = (abs(margin.z) <= abs(styleMargin.z)) and styleMargin.z or margin.z
				margin.w = (abs(margin.w) <= abs(styleMargin.w)) and styleMargin.w or margin.w
			end
		end
		self.finalMargin = margin
	end
end


---Returns the final margin of this box.
---@return Vector4
function Box:getMargin()
	return self.finalMargin
end


---@generic self
---@param self self
---@return self
---@overload fun(self: GNUI.Box ,leftTop: Vector2, rightBottom: Vector2): GNUI.Box
---@overload fun(self: GNUI.Box ,leftTopRightBottom: Vector4): GNUI.Box
---@param left number
---@param top number
---@param right number
---@param bottom number
function Box:setPadding(left, top, right, bottom)
	---@cast self GNUI.Box
	self.padding = left and gncommon.vec4(left, top, right, bottom) or nil
	self:recalculatePadding()
	self:recalculateMinimumSize()
	self:update("dim")
	return self
end


---Returns the final padding of this box.
---@return Vector4
function Box:getPadding()
	return self.finalPadding
end


---Recalculates the final padding of this box and propagates it to any text labels.
function Box:recalculatePadding()
	if self.padding then
		self.finalPadding = self.padding:copy()
	else
		local padding = vec(0, 0, 0, 0)
		for key, sprite in pairs(self.sprites) do
			if sprite.style and sprite.style.padding then
				local p = sprite.style.padding
				padding.x = math.max(padding.x, p.x)
				padding.y = math.max(padding.y, p.y)
				padding.z = math.max(padding.z, p.z)
				padding.w = math.max(padding.w, p.w)
			end
		end
		self.finalPadding = padding
	end
	for key, value in pairs(self.sprites) do
		if value.labelID then
			value:setPadding(self.finalPadding:unpack())
		end
	end
end


---@generic self
---@param self self
---@return self
---@param gap number
function Box:setChildGap(gap)
	---@cast self GNUI.Box
	self.childGap = gap
	self:recalculateChildGap()
	self:update("dim")
	return self
end


---Recalculates the child gap of this box, taking sprite styles into account.
function Box:recalculateChildGap()
	if self.childGap ~= nil then
		self.finalChildGap = self.childGap
	else
		local gap = 0
		for key, sprite in pairs(self.sprites) do
			if sprite.style and sprite.style.childGap then
				gap = sprite.style.childGap
			end
		end
		self.finalChildGap = gap
	end
end


---Returns the gap spacing between children in layout.
---@return number
function Box:getChildGap()
	return self.finalChildGap
end


---Sets the size of the box
---NOTE: setting an axis to -1 will make it automatically fit that given axis.
---@overload fun(self: GNUI.Box ,size : Vector2): GNUI.Box
---@param x number?
---@param y number?
---@generic self
---@param self self
---@return self
function Box:setSize(x, y)
	---@cast self GNUI.Box
	local newSize = gncommon.vec2(x, y, self.size)
	if newSize ~= self.size then
		local chgX = newSize.x ~= self.size.x
		local chgY = newSize.y ~= self.size.y
		self.size = newSize
		if chgX and chgY then
			self:update("dim")
		elseif chgX then
			self:update("dimX")
		elseif chgY then
			self:update("dimY")
		end
	end
	return self
end


---@overload fun(self: GNUI.Box ,size : Vector2): GNUI.Box
---@param x number?
---@param y number?
---@generic self
---@param self self
---@return self
function Box:setMinimumSize(x, y)
	---@cast self GNUI.Box
	self.minSize = (x or y) and gncommon.vec2(x, y, self.minSize or vec(0, 0)) or nil
	self:recalculateMinimumSize()
	self:update("dim")
	return self
end


---Returns the final minimum size of this box.
---@return Vector2
function Box:getMinimumSize()
	return self.finalMinSize
end


---Recalculates the minimum size of this box, taking padding and sprite styles into account.
function Box:recalculateMinimumSize()
	if self.minSize then
		self.finalMinSize = self.minSize:copy()
	else
		local minSize = vec(0, 0)
		for key, sprite in pairs(self.sprites) do
			if sprite.style then
				local style = sprite.style
				local styleMin = style.minSize or vec(0, 0)
				minSize.x = math.max(minSize.x, self.finalPadding.x + self.finalPadding.z,
					styleMin.x)
				minSize.y = math.max(minSize.y, self.finalPadding.y + self.finalPadding.w,
					styleMin.y)
			end
		end
		self.finalMinSize = minSize
	end
end


---@overload fun(self: GNUI.Box ,size : Vector2): GNUI.Box
---@param x number?
---@param y number?
---@generic self
---@param self self
---@return self
function Box:setMaximumSize(x, y)
	---@cast self GNUI.Box
	self.maxSize = gncommon.vec2(x, y, self.maxSize)
	self.finalMaxSize = self.maxSize -- lmao
	self:update("dim")
	return self
end


---Returns the maximum size of this box.
---@return Vector2
function Box:getMaximumSize()
	return self.finalMaxSize
end


---@generic self
---@param self self
---@return self
---@param x GNUI.Box.SizingMode?
---@param y GNUI.Box.SizingMode?
function Box:setSizing(x, y)
	---@cast self GNUI.Box
	self.sizing = { x = x or self.sizing.x, y = y or self.sizing.y }
	self:update("dim")
	return self
end


---Gets the stored size for this box, for the actual size used for displaying, use `Box:getFinalSize()`
---@return Vector2
function Box:getSize()
	local minSize = self:getMinimumSize()
	---@diagnostic disable-next-line: return-type-mismatch, param-type-mismatch
	return math.clamp(self.size, minSize, self.maxSize)
end


---Returns the final size used to display this box.
---
---NOTE: this gets the final size from the last frame.
---@return Vector2
function Box:getFinalSize()
	---@diagnostic disable-next-line: return-type-mismatch, param-type-mismatch
	return self.finalSize
end


---Sets the layout to use for its children,
---@generic self
---@param self self
---@return self
---@param layout GNUI.Box.LayoutMode?
function Box:setLayout(layout)
	---@cast self GNUI.Box
	self.layout = layout
	self:update("dim")
	return self
end


---@overload fun(self: GNUI.Box ,hv: Vector2): GNUI.Box
---@param h number
---@param v number
---@generic self
---@param self self
---@return self
function Box:setChildAlign(h, v)
	---@cast self GNUI.Box
	self.childAlign = gncommon.vec2(h, v, self.childAlign)
	self:update("dim")
	return self
end


---Returns the child alignment vector of this box.
---@return Vector2
function Box:getChildAlign()
	return self.childAlign
end


---@overload fun(self: GNUI.Box, hv: Vector2): GNUI.Box
---@param h number?
---@param v number?
---@generic self
---@param self self
---@return self
function Box:setGrowDirection(h, v)
	---@cast self GNUI.Box
	local newDir = gncommon.vec2(h, v, self.growDirection)
	if newDir ~= self.growDirection then
		self.growDirection = newDir
		self:update("pos")
	end
	return self
end


---Returns the grow direction vector of this box.
---@return Vector2
function Box:getGrowDirection()
	return self.growDirection
end


---Sets the offset applied to all children of the box
---@overload fun(self: GNUI.Box, offset: Vector2): GNUI.Box
---@param x number?
---@param y number?
---@generic self
---@param self self
---@return self
function Box:setChildrenOffset(x, y)
	---@cast self GNUI.Box
	local newOffset = gncommon.vec2(x, y, self.childrenOffset)
	if newOffset ~= self.childrenOffset then
		self.childrenOffset = newOffset
		self:update("pos")
	end
	return self
end


---Returns the children offset vector of this box.
---@return Vector2
function Box:getChildrenOffset()
	return self.childrenOffset
end


---Sets whether children completely out of bounds of this box stop rendering/updating,
---and restricts child input hit-testing to within this box's bounds.
---@param clip boolean
---@generic self
---@param self self
---@return self
function Box:setClipChildren(clip)
	---@cast self GNUI.Box
	if self.clipChildren ~= clip then
		self.clipChildren = clip
		self:update("pos")
	end
	return self
end


---Returns whether children outside this box are clipped from rendering.
---@return boolean
function Box:getClipChildren()
	return self.clipChildren
end


---@generic self
---@param self self
---@return self
---@param sprite GNUI.Sprite
---@param layer (integer)?
function Box:setSprite(sprite, layer)
	---@cast self GNUI.Box

	sprite:setBox(self, layer)
	self:recalculateMargin()
	self:recalculatePadding()
	self:recalculateChildGap()
	self:recalculateMinimumSize()
	self:update("dim")
	return self
end

---Gets the sprite of this box. boxes can have more than one sprite, so giving an index will give you that corresponding index's sprite, by default, it gives you the first one assigned to it.
---@param index integer?
---@return GNUI.Sprite?
function Box:getSprite(index)
	return self.sprites[index or 1]
end

---Sets the style of the sprite of this box, if no sprite exists, it will create one for that given style
---
---@generic self
---@param self self
---@return self
---@param variant string?
function Box:setStyleVariant(variant)
	variant = variant or "default"
	---@cast self GNUI.Box

	self.variant = variant
	local style = Style.getStyle(self, variant, "normal")
	local layer = #self.sprites + 1
	style:newInstance(self, layer)

	self:recalculateMargin()
	self:recalculatePadding()
	self:recalculateChildGap()
	self:recalculateMinimumSize()
	self:update("dim")
	return self
end


---Returns the model part of the box
---
---NOTE: this is Figura exclusive
function Box:getModelPart()
	self.canvas.display:getModelPart(self.visualID)
end


--────  Children Management  ────────────────────────────────────────────────────────--


---@param box GNUI.Box
local function recalculateChildrenIndexes(box)
	for id, child in ipairs(box.children) do
		child.childIndex = id
	end
	box.CHILDREN_ORDER_CHANGED:invoke(box)
end


---@param child GNUI.Box
---@generic self
---@param self self
---@return self
function Box:addChild(child)
	---@cast self GNUI.Box
	if child.parent then
		child.parent:removeChild(child)
	end
	
	child.parent = self
	local id = #self.children + 1
	self.children[id] = child
	child.childIndex = id
	if child.name then self.namedChildren[child.name] = child end
	self.canvas.display:addChild(self.visualID, child.visualID)
	
	self.CHILD_ADDED:invoke(child)
	self.CHILDREN_ORDER_CHANGED:invoke(child)
	self:recalculateMinimumSize()
	self:update("dim")
	return child
end


---Removes a child from the box
---@param box GNUI.Box
---@generic self
---@param self self
---@return self
function Box:removeChild(box)
	---@cast self GNUI.Box
	local childIndex = box.childIndex
	if self.children[childIndex] == box then
		
		table.remove(self.children, childIndex)
		self.CHILD_REMOVED:invoke(box)
		
		if box.name then self.namedChildren[box.name] = nil end
		if self.canvas and self.canvas.display then
			self.canvas.display:removeChild(self.visualID, box.visualID)
		end
		
		recalculateChildrenIndexes(self)
		box.parent = nil
		self.CHILDREN_ORDER_CHANGED:invoke()
	end
	self:recalculateMinimumSize()
	self:update("dim")
	return self
end


---@param box GNUI.Box
---@param name string
local function searchChild(box, name)
	if box == nil then return nil end
	if box.name == name then return box end
	for index, value in ipairs(box.children) do
		local result = searchChild(value, name)
		if result then return result end
	end
end


---@generic self
---@param self self
---@return self
function Box:setChildIndex(index)
	---@cast self GNUI.Box
	local parent = self.parent
	if parent then
		index = math.clamp(index, 1, #self.parent.children)
		local ogIndex = self.childIndex
		if index ~= ogIndex then
			table.remove(parent.children, ogIndex)
			table.insert(parent.children, index, self)
			recalculateChildrenIndexes(parent)
			local vis = self.visualID
			if self.canvas and self.canvas.display then
				self.canvas.display:setVisualChildIndex(vis, index)
			end
			self.parent:update("dim")
		end
	end
	return self
end


---Returns the first box with that given name, through its entirey hierarchy.
---@param name string
---@return GNUI.Box?
function Box:getChild(name) 
	return searchChild(self, name)
end


---Removes the parent of the box
---@generic self
---@param self self
---@return self
function Box:removeParent()
	---@cast self GNUI.Box
	if self.parent then 
		self.parent:removeChild(self)
		self:update("dim")
	end
	return self
end


---Sets the parent of the box
---@param parent GNUI.Box
---@return GNUI.Box
function Box:setParent(parent)
	if parent ~= self.parent then
		self:removeParent()
		parent:addChild(self)
		self:update("dim")
	end
	return self
end


---Returns the parent of the box
---@return GNUI.Box?
function Box:getParent()
	return self.parent
end


---@generic self
---@param self self
---@return self
---@param text string
---@param slot (integer|string)?
function Box:setText(text, slot)
	---@cast self GNUI.Box
	slot = slot or 1
	if self.text[slot] ~= text then
		self.text[slot] = text
		self:update("text")
	end
	return self
end


---@generic self
---@param self self
---@return self
function Box:setTextScale(scale)
	---@cast self GNUI.Box
	if scale ~= self.textScale then
		self.textScale = scale
		self:update("text")
		for key, value in pairs(self.sprites) do value:setTextScale(scale) end
	end
	
	return self
end


---Returns the text scaling factor of this box.
---@return number
function Box:getTextScale()
	return self.textScale
end


---@generic self
---@param self self
---@return self
---@param h -1|0|1
---@param v -1|0|1
function Box:setTextAlignment(h, v)
	---@cast self GNUI.Box
	local newAlignment = gncommon.vec2(h, v, self.textAlignment)
	if newAlignment ~= self.textAlignment then
		self.textAlignment = newAlignment
		self:update("text")
		for key, value in pairs(self.sprites) do value:setTextAlignment(newAlignment.x, newAlignment.y) end
	end
	return self
end


---Returns the text alignment vector of this box.
---@return Vector2
function Box:getTextAlignment()
	return self.textAlignment
end


---@generic self
---@param self self
---@return self
---@param r number
---@param g number
---@param b number
---@overload fun(self: self,rgb: Vector3): self
function Box:setTextColor(r, g, b)
	---@cast self GNUI.Box
	local newColor = gncommon.vec3(r, g, b)
	if newColor ~= self.textColor then
		self.textColor = newColor
		self:update("text")
		for key, value in pairs(self.sprites) do value:setTextColor(newColor) end
	end
	return self
end


---Returns the text color of this box.
---@return Vector3
function Box:getTextColor()
	return self.textColor
end


---@generic self
---@param self self
---@return self
---@param x -1|0|1
---@param y -1|0|1
function Box:setTextoffset(x, y)
	---@cast self GNUI.Box
	local newOffset = gncommon.vec2(x, y, self.textOffset)
	if newOffset ~= self.textOffset then
		self.textOffset = newOffset
		self:update("text")
		for key, value in pairs(self.sprites) do value:setTextOffset(newOffset.x, newOffset.y) end
	end
	return self
end
Box.setTextOffset = Box.setTextoffset


---Returns the text pixel offset vector of this box.
---@return Vector2
function Box:getTextOffset()
	return self.textOffset
end


---sets if the text should wrap around or not
---@generic self
---@param self self
---@return self
---@param wrap boolean
function Box:setWrapText(wrap)
	---@cast self GNUI.Box
	if self.wrapText ~= wrap then
		self.wrapText = wrap
		for index, value in ipairs(self.sprites) do
			value:setWrapText(self.wrapText)
		end
		self:update("text")
	end
	return self
end


---Returns whether text within this box wraps.
---@return boolean
function Box:getWrapText()
	return self.wrapText
end


---Sets the tint color of this box.
---@overload fun(self: self, rgb: Vector3): self
---@param r number|Vector3
---@param g number?
---@param b number?
---@generic self
---@param self self
---@return self
function Box:setColor(r, g, b)
	---@cast self GNUI.Box
	local clr = gncommon.vec3(r, g, b)
	if self.color ~= clr then
		self.color = clr
		self:update("color")
	end
	return self
end


---Returns the tint color of this box.
---@return Vector3
function Box:getColor()
	return self.color
end


---@generic self
---@param self self
---@return self
---@param visible boolean
function Box:setVisible(visible)
	---@cast self GNUI.Box
	if visible ~= self.visible then
		self.visible = visible
		self:update("visibility")
	end
	return self
end


---Returns whether this box is visible.
---@return boolean
function Box:getVisible()
	return self.visible
end
Box.isVisible = Box.getVisible


---Returns the sizing mode table for this box.
---@return {x:GNUI.Box.SizingMode,y:GNUI.Box.SizingMode}
function Box:getSizing()
	return self.sizing
end


---Returns the layout mode of this box.
---@return GNUI.Box.LayoutMode?
function Box:getLayout()
	return self.layout
end


---Returns whether this box captures mouse and keyboard input.
---@return boolean
function Box:getCaptureInputs()
	return self.captureInput
end


---@overload fun(self: GNUI.Box ,pos : Vector2): Vector2
---@param x number
---@param y number
---@return Vector2
function Box:toLocal(x, y)
	return gncommon.vec2(x, y) - self.absPos
end


-- ────────────────────────-<  >-────────────────────────--


---@param pos Vector2
---@return boolean
function Box:isPosInboundingBox(pos)
	local b = self.bounds
	local ax, ay = self.absPos.x, self.absPos.y
	return pos.x >= b.x + ax and pos.x <= b.z + ax and pos.y >= b.y + ay and pos.y <= b.w + ay
end


---@param pos Vector2
---@return boolean
function Box:isPosInBox(pos)
	local ax, ay = self.absPos.x, self.absPos.y
	return pos.x >= ax and pos.x <= ax + self.finalSize.x and pos.y >= ay and pos.y <= ay + self.finalSize.y
end


---@param captureInput boolean
---@generic self
---@param self self
---@return self
function Box:setCaptureInputs(captureInput)
	---@cast self GNUI.Box
	self.captureInput = captureInput
	return self
end


---Deletes this box and its children
function Box:free()
	self:removeParent()
	for i = #self.children, 1, -1 do
		self.children[i]:free()
	end
	if self.canvas then
		if self.flaggedUpdate then
			self.canvas.queueUpdate[self.flaggedUpdate] = nil
			self.flaggedUpdate = nil
		end
		if self.canvas.hoveredBox == self then
			self.canvas.hoveredBox = nil
		end
		if self.canvas.pressedButtons then
			for k, btn in pairs(self.canvas.pressedButtons) do
				if btn == self then
					self.canvas.pressedButtons[k] = nil
				end
			end
		end
		for index, sprite in pairs(self.sprites) do sprite:free() end
		if self.canvas.display and self.visualID then
			self.canvas.display:removeVisual(self.visualID)
		end
		self.canvas = nil
	end
end


---@param self GNUI.Box
local function calculateBounds(self)
	local size = self.finalSize
	local bx1, by1, bx2, by2 = 0, 0, size.x, size.y
	for _, value in ipairs(self.children) do
		if not value.isClipped then
			calculateBounds(value)
			if not self.clipChildren then
				local cb = value.bounds
				local fx, fy = value.finalPos.x, value.finalPos.y
				if cb.x + fx < bx1 then bx1 = cb.x + fx end
				if cb.y + fy < by1 then by1 = cb.y + fy end
				if cb.z + fx > bx2 then bx2 = cb.z + fx end
				if cb.w + fy > by2 then by2 = cb.w + fy end
			end
		end
	end
	self.bounds.x = bx1
	self.bounds.y = by1
	self.bounds.z = bx2
	self.bounds.w = by2
end


---@param box GNUI.Box
local function updateAncestorBounds(box)
	local p = box.parent
	while p do
		local size = p.finalSize
		local bx1, by1, bx2, by2 = 0, 0, size.x, size.y
		if not p.clipChildren then
			for _, value in ipairs(p.children) do
				if not value.isClipped then
					local cb = value.bounds
					local fx, fy = value.finalPos.x, value.finalPos.y
					if cb.x + fx < bx1 then bx1 = cb.x + fx end
					if cb.y + fy < by1 then by1 = cb.y + fy end
					if cb.z + fx > bx2 then bx2 = cb.z + fx end
					if cb.w + fy > by2 then by2 = cb.w + fy end
				end
			end
		end
		if p.bounds.x == bx1 and p.bounds.y == by1 and p.bounds.z == bx2 and p.bounds.w == by2 then
			break
		end
		p.bounds.x = bx1
		p.bounds.y = by1
		p.bounds.z = bx2
		p.bounds.w = by2
		p = p.parent
	end
end


---Calculates the bounding box for this box and its children, propagating changes up to ancestors.
---@generic self
---@param self self
---@return self
function Box:calculateBounds()
	calculateBounds(self)
	updateAncestorBounds(self)
	return self
end


---Parses the given layout data and parents it to this box, while returning the new box
---@param data GNUI.Layout
---@return GNUI.Box
function Box:parse(data)
	local box = Layout.parse(self.canvas,data)
	--self:forceUpdate() -- TODO: figure out why this is required
	self:addChild(box)
	return box
end


-- ────────────────────────-< UPDATERS >-────────────────────────--


---@param box  GNUI.Box
---@param dimX boolean
---@param dimY boolean
---@return GNUI.Box
local function findUpdateRoot(box, dimX, dimY)
	if not dimX and not dimY then
		return box
	end
	local chgX = dimX
	local chgY = dimY
	if chgX and box.sizing.y ~= "FIXED" and ((next(box.text) ~= nil and box.wrapText) or #box.children > 0 or type(box.layout) == "table") then
		chgY = true
	end
	if chgY and box.sizing.x ~= "FIXED" and (box.layout == "VERTICAL_WRAP" or #box.children > 0 or type(box.layout) == "table") then
		chgX = true
	end

	local root = box
	local cur = box
	local p = box.parent
	while p do
		local curIsFill = (cur.sizing.x == "FILL" or cur.sizing.y == "FILL")
---@diagnostic disable-next-line: undefined-field
		local pCustom = (p.__type == "Container" or type(p.layout) == "table")
		local pNonFixedLayout = (p.layout ~= "FIXED")

		local pXChanges = (p.sizing.x ~= "FIXED") and (chgX or p.layout == "VERTICAL_WRAP" or pCustom)
		local pYChanges = (p.sizing.y ~= "FIXED") and (chgY or p.layout == "HORIZONTAL_WRAP" or pCustom or (pXChanges and ((next(p.text) ~= nil and p.wrapText) or #p.children > 0)))

		if not curIsFill and not pCustom and not pNonFixedLayout and not pXChanges and not pYChanges then
			break
		end

		root = p
		chgX = pXChanges
		chgY = pYChanges

		if not chgX and not chgY and p.sizing.x ~= "FILL" and p.sizing.y ~= "FILL" then
			break
		end

		cur = p
		p = p.parent
	end
	return root
end


--- Queue a box for an update, merging flags if it was already queued.
--- This is the only place boxes are added to the canvas update queue.
---@param box GNUI.Box
---@param dim boolean
---@param pos boolean
---@param visual boolean
local function queueBox(box, dim, pos, visual)
	-- Merge so multiple changes before the flush are batched together
	box.pendingDim = box.pendingDim or dim
	box.pendingPos = box.pendingPos or pos
	box.pendingVisual = box.pendingVisual or visual

	if not box.flaggedUpdate and box.canvas then
		local q = box.canvas.queueUpdate
		local id = #q + 1
		q[id] = box
		box.flaggedUpdate = true
	end
end


---@param ... GNUI.Box.Flags|"dimX"|"dimY"
function Box:update(...)
	local dimX = false
	local dimY = false
	local hasPos = false
	local hasVisual = false

	for i = 1, select("#", ...) do
		local flag = select(i, ...)
		if flag == "dim" then
			dimX = true
			dimY = true
		elseif flag == "dimX" then
			dimX = true
		elseif flag == "dimY" then
			dimY = true
		elseif flag == "text" then
			if self.sizing.x ~= "FIXED" then dimX = true end
			if self.sizing.y ~= "FIXED" then dimY = true end
			if not dimX and not dimY then
				hasVisual = true
			end
		elseif flag == "pos" then
			hasPos = true
		elseif flag == "color" then
			hasVisual = true
		elseif flag == "visibility" then
			dimX = true
			dimY = true
			hasPos = true
		end
	end

	local hasDim = dimX or dimY

	-- A dimension change always forces a position re-solve too,
	-- because new sizes shift where everything sits.
	if hasDim then hasPos = true end

	if hasDim or hasPos then
		local root = findUpdateRoot(self, dimX, dimY)
		queueBox(root, hasDim, hasPos, false)
	end

	-- Visual-only change: no layout propagation needed, just re-push this node.
	if hasVisual and not hasDim and not hasPos then
		queueBox(self, false, false, true)
	end
end


--- Runs the full layout pipeline on this subtree, then clears dirty state.
--- The canvas flush loop should call this, don't call it directly. unless you know what youre doing.
---@param box GNUI.Box
---@param clearDim boolean
local function clearSubtreeQueue(box, clearDim)
	if clearDim or (not box.pendingDim and not box.pendingVisual) then
		if box.flaggedUpdate and box.canvas then
			box.canvas.queueUpdate[box.flaggedUpdate] = nil
		end
		box.flaggedUpdate = false
		box.pendingDim    = false
		box.pendingPos    = false
		box.pendingVisual = false
	end
	for _, child in ipairs(box.children) do
		clearSubtreeQueue(child, clearDim)
	end
end


---@param box GNUI.Box
---@return number, number, number, number
local function getAncestorClipBounds(box)
	local clipX1, clipY1 = -math.huge, -math.huge
	local clipX2, clipY2 = math.huge, math.huge
	local p = box.parent
	while p do
		if p.isClipped then
			return math.huge, math.huge, -math.huge, -math.huge
		end
		if p.clipChildren then
			local px1, py1 = p.absPos.x, p.absPos.y
			local px2, py2 = px1 + p.finalSize.x, py1 + p.finalSize.y
			if px1 > clipX1 then clipX1 = px1 end
			if py1 > clipY1 then clipY1 = py1 end
			if px2 < clipX2 then clipX2 = px2 end
			if py2 < clipY2 then clipY2 = py2 end
		end
		p = p.parent
	end
	return clipX1, clipY1, clipX2, clipY2
end


---Runs the full layout solve pipeline on this subtree immediately and updates display visuals.
---The canvas flush loop calls this; avoid calling directly unless necessary.
---@generic self
---@param self self
---@return self
function Box:forceUpdate()
	---@cast self GNUI.Box
	local doDim    = self.pendingDim
	local doPos    = self.pendingPos or doDim
	local doVisual = self.pendingVisual

	if doDim or doPos then
		clearSubtreeQueue(self, doDim)
	else
		if self.flaggedUpdate and self.canvas then
			self.canvas.queueUpdate[self.flaggedUpdate] = nil
		end
		self.flaggedUpdate = false
		self.pendingDim    = false
		self.pendingPos    = false
		self.pendingVisual = false
	end
	
	
	if doDim then
		self:_updateTexts()
		self:_solveFit(false)
		self:_solveFill(false)
		self:_solveFit(true)
		self:_solveFill(true)
	end

	if doPos then
		self:_solveLayout(false)
		self:_solveLayout(true)
		if self.parent and self.parent.layout == "FIXED" then
			local minX = self.minSize and self.minSize.x or 0
			local minY = self.minSize and self.minSize.y or 0
			local growX = math.max(0, self.finalSize.x - minX) * (self.growDirection.x - 1) * 0.5
			local growY = math.max(0, self.finalSize.y - minY) * (self.growDirection.y - 1) * 0.5
			self.finalPos.x = self.pos.x + self.offsetPos.x + self.parent.childrenOffset.x + growX
			self.finalPos.y = self.pos.y + self.offsetPos.y + self.parent.childrenOffset.y + growY
		end
		local parentAbs = (self.parent and self.parent.absPos) or vec(0, 0)
		local clipX1, clipY1, clipX2, clipY2 = getAncestorClipBounds(self)
		self:_calcAbsPos(parentAbs, clipX1, clipY1, clipX2, clipY2)
	end
	
	if doDim or doVisual then
		if not doPos then
			local p = self
			while p do
				if p.isClipped then
					p.pendingClippedSprites = true
					self.pendingClippedSprites = true
					return self
				end
				p = p.parent
			end
		end
		self:_updateSprites()
	elseif doPos then
		self:_updatePos()
	end

	
	if doPos then
		self:calculateBounds()
	end
	return self
end


---@param isY boolean
function Box:_solveFit(isY)
	local x = isY and "y" or "x"
	local z = isY and "w" or "z"
	for _, child in ipairs(self.children) do child:_solveFit(isY) end
	if not self.visible then
		self.finalSize[x] = 0
		return
	end
	local sz = self.sizing[x]

	if sz == "FIXED" then
		self.finalSize[x] = math.max(self.finalMinSize[x], self.size[x])
	elseif sz == "FIT" or sz == "FILL" then
		local padding = self:getPadding()
		local textComp = 0

		if next(self.text) ~= nil then
			local str = self.text[next(self.text)] or ""
			local availW = isY and ((self.finalSize.x - padding.x - padding.z) / self.textScale) or math.huge
			local effW = self.wrapText and availW or math.huge
			local c = isY and self._tmCacheY or self._tmCacheX
			local rawTs
			if c and c.str == str and c.w == effW and c.wrap == self.wrapText then
				rawTs = c.ts
			else
				rawTs = utils.getTextSize(str, availW, self.wrapText)
				if isY then
					self._tmCacheY = { str = str, w = effW, wrap = self.wrapText, ts = rawTs }
				else
					self._tmCacheX = { str = str, w = effW, wrap = self.wrapText, ts = rawTs }
				end
			end
			textComp = (isY and rawTs.y or rawTs.x) * self.textScale
		end

		local parallel = (self.layout == (isY and "VERTICAL" or "HORIZONTAL"))
			or (self.layout == (isY and "VERTICAL_REVERSED" or "HORIZONTAL_REVERSED"))
			or (self.layout == (isY and "VERTICAL_WRAP" or "HORIZONTAL_WRAP"))
		local crossWrap = (self.layout == (isY and "HORIZONTAL_WRAP" or "VERTICAL_WRAP"))
		local inner = 0

		if parallel then
			local visibleChildCount = 0
			for _, child in ipairs(self.children) do
				if child.visible then
					visibleChildCount = visibleChildCount + 1
					local m = child:getMargin()
					inner = inner + child.finalSize[x] + m[x] + m[z]
				end
			end
			
			inner = inner + self.finalChildGap * math.max(visibleChildCount - 1, 0)
		elseif crossWrap then
			local p = isY and "x" or "y"
			local pEnd = isY and "z" or "w"
			local availPrimary = (self.finalSize[p] > 0 and self.finalSize[p] or self.size[p]) - padding[p] - padding[pEnd]
			local cursorP = 0
			local lineMaxCross = 0
			local hasItem = false
			for _, child in ipairs(self.children) do
				if child.visible then
					local m = child:getMargin()
					local childP = child.finalSize[p] + m[p] + m[pEnd]
					local childC = child.finalSize[x] + m[x] + m[z]
					if hasItem and availPrimary > 0 and (cursorP + childP > availPrimary) then
						inner = inner + lineMaxCross + self.finalChildGap
						cursorP = 0
						lineMaxCross = 0
					end
					cursorP = cursorP + childP + self.finalChildGap
					lineMaxCross = math.max(lineMaxCross, childC)
					hasItem = true
				end
			end
			inner = inner + lineMaxCross
		else
			for _, child in ipairs(self.children) do
				if child.visible then
					local m = child:getMargin()
					inner = math.max(inner, child.finalSize[x] + m[x] + m[z])
				end
			end
		end

		self.finalSize[x] = math.max(self.finalMinSize[x], inner, textComp) +
			 padding[x] + padding[z]
	end
	if type(self.layout) == "table" and self.layout.size and sz == "FIT" then
		local res = self.layout.size(self, self.children, isY)
		if type(res) == "number" then
			self.finalSize[x] = math.max(self.finalMinSize[x], res)
		elseif res then
			self.finalSize[x] = math.max(self.finalMinSize[x], res[x])
		end
	end
end


---@param isY boolean
function Box:_solveFill(isY)
	local x = isY and "y" or "x"
	local z = isY and "w" or "z"
	local padding = self:getPadding()
	local parallel = (self.layout == (isY and "VERTICAL" or "HORIZONTAL"))
		or (self.layout == (isY and "VERTICAL_REVERSED" or "HORIZONTAL_REVERSED"))
		or (self.layout == (isY and "VERTICAL_WRAP" or "HORIZONTAL_WRAP"))
	if not self.visible then
		self.finalSize[x] = 0
		return
	end
	if parallel then
		local remaining = self.finalSize[x] - padding[x] - padding[z]
		local fillers = {}
		local minSizes = {}

		local visibleChildCount = 0
		for _, child in ipairs(self.children) do
			if child.visible then
				visibleChildCount = visibleChildCount + 1
				local m = child:getMargin()
				if child.sizing[x] == "FILL" then
					local idx = #fillers + 1
					fillers[idx] = child
					minSizes[idx] = math.max(child.finalMinSize[x] or 0, child.finalSize[x] or 0)
				else
					remaining = remaining - child.finalSize[x]
				end
				remaining = remaining - m[x] - m[z]
			end
		end
		
		remaining = remaining - self.finalChildGap * math.max(visibleChildCount - 1, 0)

		if #fillers > 0 then
			local locked = {}
			local unlockedCount = #fillers
			while unlockedCount > 0 do
				local share = math.max(0, remaining) / unlockedCount
				local anyLocked = false
				for i, child in ipairs(fillers) do
					if not locked[i] and minSizes[i] >= share then
						local allowed = math.max(0, remaining)
						child.finalSize[x] = math.min(minSizes[i], allowed)
						remaining = remaining - child.finalSize[x]
						locked[i] = true
						unlockedCount = unlockedCount - 1
						anyLocked = true
					end
				end
				if not anyLocked then
					for i, child in ipairs(fillers) do
						if not locked[i] then
							child.finalSize[x] = share
						end
					end
					break
				end
			end
		end
	else
		local maxAvail = math.max(0, self.finalSize[x] - padding[x] - padding[z])
		for _, child in ipairs(self.children) do
			if child.visible and child.sizing[x] == "FILL" then
				local m = child:getMargin()
				local childMax = math.max(0, maxAvail - m[x] - m[z])
				local minSz = math.max(child.finalMinSize[x] or 0, child.finalSize[x] or 0)
				local target = self.finalSize[x] - padding[x] - padding[z] - m[x] - m[z]
				child.finalSize[x] = math.min(math.max(minSz, target), childMax)
			end
		end
	end
	if type(self.layout) == "table" and self.layout.size and self.sizing[x] ~= "FIT" then
		self.layout.size(self, self.children, isY)
	end
	for _, child in ipairs(self.children) do child:_solveFill(isY) end
	if isY and self.layout == "VERTICAL_WRAP" and self.sizing.x == "FIT" then
		self:_solveFit(false)
	end
end


---@param isY boolean
function Box:_solveLayout(isY)
	local x = isY and "y" or "x"
	local z = isY and "w" or "z"
	local padding = self:getPadding()
	if not self.visible then
		return
	end
	
	if type(self.layout) == "table" then
		for _, child in ipairs(self.children) do
			if child.visible then
				local m = child:getMargin()
				child.finalPos[x] = math.lerp(
					padding[x] + m[x],
					self.finalSize[x] - child.finalSize[x] - padding[z] - m[z],
					self.childAlign[x] * 0.5 + 0.5)
					+ child.offsetPos[x] + self.childrenOffset[x]
			end
		end
		if isY and self.layout.pos then
			self.layout.pos(self, self.children, isY)
		end
	elseif self.layout == "FIXED" then
		for _, child in ipairs(self.children) do
			local minVal = child.minSize and child.minSize[x] or 0
			local growOffset = math.max(0, child.finalSize[x] - minVal) * (child.growDirection[x] - 1) * 0.5
			child.finalPos[x] = child.pos[x] + child.offsetPos[x] + self.childrenOffset[x] + growOffset
		end
	elseif self.layout == (isY and "VERTICAL" or "HORIZONTAL") then
		local cursor = padding[x]
		for _, child in ipairs(self.children) do
			if child.visible then
				local m = child:getMargin()
				child.finalPos[x] = cursor + m[x] + child.offsetPos[x] + self.childrenOffset[x]
				cursor = cursor + child.finalSize[x] + m[x] + m[z] + self.finalChildGap
			end
		end
	elseif self.layout == (isY and "VERTICAL_REVERSED" or "HORIZONTAL_REVERSED") then
		local cursor = self.finalSize[x] - padding[z]
		for _, child in ipairs(self.children) do
			if child.visible then
				local m = child:getMargin()
				child.finalPos[x] = cursor - m[z] - child.finalSize[x] + child.offsetPos[x] + self.childrenOffset[x]
				cursor = cursor - child.finalSize[x] - m[x] - m[z] - self.finalChildGap
			end
		end
	elseif self.layout == "HORIZONTAL_WRAP" or self.layout == "VERTICAL_WRAP" then
		if isY then
			local isVert = (self.layout == "VERTICAL_WRAP")
			local p = isVert and "y" or "x"
			local pEnd = isVert and "w" or "z"
			local c = isVert and "x" or "y"
			local cEnd = isVert and "z" or "w"
			local maxPrimary = self.finalSize[p] - padding[pEnd]
			local cursorP = padding[p]
			local cursorC = padding[c]
			local lineMaxCross = 0
			local hasItem = false
			for _, child in ipairs(self.children) do
				if child.visible then
					local m = child:getMargin()
					local childP = child.finalSize[p] + m[p] + m[pEnd]
					local childC = child.finalSize[c] + m[c] + m[cEnd]
					if hasItem and (cursorP + childP > maxPrimary) then
						cursorP = padding[p]
						cursorC = cursorC + lineMaxCross + self.finalChildGap
						lineMaxCross = 0
					end
					child.finalPos[p] = cursorP + m[p] + child.offsetPos[p] + self.childrenOffset[p]
					child.finalPos[c] = cursorC + m[c] + child.offsetPos[c] + self.childrenOffset[c]
					cursorP = cursorP + childP + self.finalChildGap
					lineMaxCross = math.max(lineMaxCross, childC)
					hasItem = true
				end
			end
		end
	else
		for _, child in ipairs(self.children) do
			if child.visible then
				local m = child:getMargin()
				child.finalPos[x] = math.lerp(
				padding[x] + m[x],
					self.finalSize[x] - child.finalSize[x] - padding[z] - m[z],
					self.childAlign[x] * 0.5 + 0.5)
					+ child.offsetPos[x] + self.childrenOffset[x]
			end
		end
	end
	for _, child in ipairs(self.children) do child:_solveLayout(isY) end
end


---@param parentAbs Vector2   absolute screen position of the parent
---@param clipX1 number?
---@param clipY1 number?
---@param clipX2 number?
---@param clipY2 number?
function Box:_calcAbsPos(parentAbs, clipX1, clipY1, clipX2, clipY2)
	clipX1 = clipX1 or -math.huge
	clipY1 = clipY1 or -math.huge
	clipX2 = clipX2 or math.huge
	clipY2 = clipY2 or math.huge

	local newX = parentAbs.x + self.finalPos.x
	local newY = parentAbs.y + self.finalPos.y
	local x2 = newX + self.finalSize.x
	local y2 = newY + self.finalSize.y

	local clipped = (x2 < clipX1) or (newX > clipX2) or (y2 < clipY1) or (newY > clipY2)
	self.isClipped = clipped

	if self.finalSize.x ~= self.prevFinalSize.x or self.finalSize.y ~=
		 self.prevFinalSize.y then
		self.prevFinalSize.x = self.finalSize.x
		self.prevFinalSize.y = self.finalSize.y
		self.SIZE_CHANGED:invoke(self.finalSize:copy())
	end

	if newX ~= self.absPos.x or newY ~= self.absPos.y then
		self.absPos.x = newX
		self.absPos.y = newY
		self.POSITION_CHANGED:invoke(self.absPos:copy())
	end

	if clipped then
		return
	end

	local distL = clipX1 - newX
	local distT = clipY1 - newY
	local distR = x2 - clipX2
	local distB = y2 - clipY2
	self.clipDist.x = distL
	self.clipDist.y = distT
	self.clipDist.z = distR
	self.clipDist.w = distB
	self.crop.x = math.max(0, distL)
	self.crop.y = math.max(0, distT)
	self.crop.z = math.max(0, distR)
	self.crop.w = math.max(0, distB)

	local cX1, cY1, cX2, cY2 = clipX1, clipY1, clipX2, clipY2
	if self.clipChildren then
		if newX > cX1 then cX1 = newX end
		if newY > cY1 then cY1 = newY end
		if x2 < cX2 then cX2 = x2 end
		if y2 < cY2 then cY2 = y2 end
	end

	for _, child in ipairs(self.children) do
		child:_calcAbsPos(self.absPos, cX1, cY1, cX2, cY2)
	end
end


---Updates visual positions and crop parameters in the display renderer for this box and its children.
function Box:_updatePos()
	if not self.canvas then return end
	if self.isClipped then
		if not self.clipHidden then
			self.canvas.display:setVisible(self.visualID, false)
			self.clipHidden = true
		end
		return
	end
	if self.pendingClippedSprites then
		self:_updateSprites()
		return
	end
	if self.clipHidden then
		self.canvas.display:setVisible(self.visualID, self.visible)
		self.clipHidden = false
	end
	self.canvas.display:setPos(self.visualID, self.finalPos.x, self.finalPos.y)
	local c = self.crop
	local dist = self.clipDist
	local textVis = (c.x + c.z < self.finalSize.x) and (c.y + c.w < self.finalSize.y)
	for _, sprite in pairs(self.sprites) do
		local expand = sprite.style and sprite.style.expand
		if expand then
			sprite:setCrop(
				math.max(0, dist.x + expand.x),
				math.max(0, dist.y + expand.y),
				math.max(0, dist.z + expand.z),
				math.max(0, dist.w + expand.w)
			)
		else
			sprite:setCrop(c.x, c.y, c.z, c.w)
		end
		sprite:setTextVisible(textVis)
	end
	for _, child in ipairs(self.children) do child:_updatePos() end
end


---Pushes dimension, position, color, and sprite updates to the display renderer for this box and its children.
function Box:_updateSprites()
	if not self.canvas then return end
	local d = self.canvas.display
	if self.isClipped then
		if not self.clipHidden then
			d:setVisible(self.visualID, false)
			self.clipHidden = true
		end
		self.pendingClippedSprites = true
		return
	end
	self.clipHidden = false
	self.pendingClippedSprites = false

	-- TODO: split to only update ones that are requireed
	d:setPos(self.visualID, self.finalPos.x, self.finalPos.y)
	d:setSize(self.visualID, self.finalSize.x, self.finalSize.y)
	
	d:setColor(self.visualID, self.color.x, self.color.y, self.color.z)
	d:setVisible(self.visualID, self.visible)
	
	d:setVisualChildIndex(self.visualID, self.childIndex)

	
	self:_updateTexts()
	local c = self.crop
	local dist = self.clipDist
	local textVis = (c.x + c.z < self.finalSize.x) and (c.y + c.w < self.finalSize.y)
	for _, sprite in pairs(self.sprites) do
		sprite:setSize(self.finalSize.x, self.finalSize.y)
		local expand = sprite.style and sprite.style.expand
		if expand then
			sprite:setCrop(
				math.max(0, dist.x + expand.x),
				math.max(0, dist.y + expand.y),
				math.max(0, dist.z + expand.z),
				math.max(0, dist.w + expand.w)
			)
		else
			sprite:setCrop(c.x, c.y, c.z, c.w)
		end
		sprite:setTextVisible(textVis)
	end
	for _, child in ipairs(self.children) do child:_updateSprites() end
end


---Updates text contents across all assigned text sprites for this box.
function Box:_updateTexts()
	for key, value in pairs(self.text) do
		if self.sprites[key] then
			self.sprites[key]:setText(value)
		end
	end
end


return BoxAPI
