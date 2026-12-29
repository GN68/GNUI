--[[______   __
  / ____/ | / /  by: GNanimates / https://gnon.top / Discord: @gn68s
 / / __/  |/ / name: Display API
/ /_/ / /|  /  desc: handles all the updating for all visuals
\____/_/ |_/ source: link ]]

---@class GNUI.Render.Visual.Task
---@field visible boolean
---@field pos Vector2
---@field size Vector2
---@field [any] any


---@class GNUI.Render.Visual
---@field id integer
---@field visible boolean
---@field index integer
---@field children GNUI.Render.Visual[]
---@field parent GNUI.Render.Visual?
---@field pos Vector2
---@field size Vector2
---@field crop Vector4?
---@field clipChildren boolean?
---@field _nextTaskID integer
---@field tasks GNUI.Render.Visual.Task[]


---@class GNUI.Render.Display
---@field visuals table<integer, GNUI.Render.Visual>
---@field _nextVisualID integer
local Display = {}
Display.__index = Display


function Display.newDisplay()
	local self = {}
	setmetatable(self, Display)
	---@cast self GNUI.Render.Display

	self.visuals = {}
	self._nextVisualID = 0
	self:newVisual()

	return self
end


---@return integer
function Display:newVisual()
	self._nextVisualID = self._nextVisualID + 1
	local id = self._nextVisualID
	local visual = {
		id = id,

		index = 1,
		children = {},

		visible = true,
		pos = vec(0, 0),
		size = vec(0, 0),
		crop = nil,
		clipChildren = false,

		_nextTaskID = 0,
		tasks = {},
	}

	self.visuals[id] = visual
	return id
end


---@param visualID integer
function Display:flash(visualID)
	--TODO: implement flashing for debugging
end

---NOTE: INTERNAL USE ONLY
---@param visualID integer
---@param spriteID integer
---@return GNUI.Render.Visual.Task?
function Display:getTask(visualID, spriteID)
	local visual = self.visuals[visualID]
	if not visual then return end
	local task = visual.tasks[spriteID]
	return task
end


---@param vis GNUI.Render.Visual
local function updateChildrenIndexes(vis)
	for i, child in ipairs(vis.children) do
		child.index = i
	end
end


---Updates the dimensions of the visual
---@param visualID integer
function Display:updateDimensions(visualID)
	-- useless for immediate renderer
end


---@param visualID integer
---@param childVisualID integer
---@return GNUI.Render.Visual?
function Display:addChild(visualID, childVisualID)
	local vis = self.visuals[visualID]
	local child = self.visuals[childVisualID]
	if not vis then return nil end
	assert(child, "Visual Quad " .. tostring(childVisualID) .. " not found")

	if child.parent then
		self:removeParent(childVisualID)
	end

	child.parent = vis
	local id = #vis.children + 1
	vis.children[id] = child
	child.index = id

	self:updateDimensions(child.id)
	self:updateDimensions(vis.id)
	return vis
end


function Display:setVisualChildIndex(visualID, index)
	local vis = self.visuals[visualID]
	if not vis then return end
	local parent = vis.parent
	if parent then
		index = math.clamp(index, 1, #parent.children)
		local ogIndex = vis.index
		if index ~= ogIndex then
			table.remove(parent.children, ogIndex)
			table.insert(parent.children, index, vis)
			updateChildrenIndexes(parent)
			for _, child in ipairs(parent.children) do
				self:updateDimensions(child.id)
			end
			self:updateDimensions(parent.id)
		end
	end
end


---Removes a child from the box
---@param visualID integer
---@param childVisualID integer
function Display:removeChild(visualID, childVisualID)
	local vis = self.visuals[visualID]
	local child = self.visuals[childVisualID]
	if not vis then return end
	if not child then return end

	if vis.children[child.index] == child then
		table.remove(vis.children, child.index)
		updateChildrenIndexes(vis)
		child.parent = nil
		self:updateDimensions(child.id)
		self:updateDimensions(vis.id)
	end
	return self
end


---Removes the parent of the box
---@param visualID integer
function Display:removeParent(visualID)
	local vis = self.visuals[visualID]
	if not vis then return end

	if vis.parent then
		self:removeChild(vis.parent.id, vis.id)
	end
	return self
end


function Display:removeVisual(visualID)
	local vis = self.visuals[visualID]
	if not vis then return end
	self:removeParent(visualID)
	-- Release any quads held by sprite tasks
	for _, task in pairs(vis.tasks) do
		if task.quad then
			task.quad:release()
			task.quad = nil
		end
	end
	self.visuals[visualID] = nil
end


---Sets the parent of the box
---@param visualID integer
---@param parentID integer
function Display:setParent(visualID, parentID)
	local vis = self.visuals[visualID]
	local parent = self.visuals[parentID]
	if not vis then return end
	if not parent then return end

	self:removeParent(visualID)
	self:addChild(parentID, visualID)
end


function Display:free(visualID)
	if visualID then
		self:removeVisual(visualID)
	else
		for id, vis in pairs(self.visuals) do
			for _, task in pairs(vis.tasks) do
				if task.quad then
					task.quad:release()
					task.quad = nil
				end
			end
		end
		self.visuals = {}
		self._nextVisualID = 0
	end
end


function Display:setPos(visualID, x, y)
	local vis = self.visuals[visualID]
	if not vis then return end
	vis.pos = vec(x, y)
	self:updateDimensions(vis.id)
	self:flash(visualID)
end


function Display:setSize(visualID, x, y)
	local vis = self.visuals[visualID]
	if not vis then return end
	vis.size = vec(x, y)
	for _, task in pairs(vis.tasks) do
		task:setSize(x, y)
	end
	self:updateDimensions(vis.id)
	self:flash(visualID)
end


function Display:setVisible(visualID, visible)
	local vis = self.visuals[visualID]
	if not vis then return end
	self:flash(visualID)
	vis.visible = visible
end


function Display:setColor(visualID, r, g, b, a)
	local vis = self.visuals[visualID]
	if not vis then return end

	for _, task in pairs(vis.tasks) do
		task:setColor(r, g, b, a)
	end
	self:flash(visualID)
end


---Optional renderer hook: sets whether this visual clips its children using scissor.
---@param visualID integer
---@param clip boolean
function Display:setClipChildren(visualID, clip)
	local vis = self.visuals[visualID]
	if not vis then return end
	vis.clipChildren = clip and true or false
end


---Optional renderer hook: sets crop margins on the visual (used for scissor-clipping labels).
---@param visualID integer
---@param l number
---@param t number
---@param r number
---@param b number
function Display:setVisualCrop(visualID, l, t, r, b)
	local vis = self.visuals[visualID]
	if not vis then return end
	if l > 0 or t > 0 or r > 0 or b > 0 then
		vis.crop = vec(l, t, r, b)
	else
		vis.crop = nil
	end
end


local function drawTasks(visual, offset)
	local curOffset = offset + visual.pos

	-- Draw sprite tasks (sorted by layer if present)
	for _, task in pairs(visual.tasks) do
		if task.visible and not task.isLabel then
			task:draw(curOffset, visual)
		end
	end

	-- Draw label tasks (scissor-clipped if this visual is partially cropped)
	local hasCrop = visual.crop ~= nil
	local px, py, pw, ph
	if hasCrop then
		px, py, pw, ph = love.graphics.getScissor()
		local c = visual.crop
		local x1 = curOffset.x + c.x
		local y1 = curOffset.y + c.y
		local x2 = curOffset.x + visual.size.x - c.z
		local y2 = curOffset.y + visual.size.y - c.w
		local sx1, sy1 = love.graphics.transformPoint(x1, y1)
		local sx2, sy2 = love.graphics.transformPoint(x2, y2)
		love.graphics.intersectScissor(sx1, sy1, math.max(0, sx2 - sx1), math.max(0, sy2 - sy1))
	end

	for _, task in pairs(visual.tasks) do
		if task.visible and task.isLabel then
			task:draw(curOffset, visual)
		end
	end

	if hasCrop then
		love.graphics.setScissor(px, py, pw, ph)
	end

	-- Draw children (scissor-clipped if clipChildren is enabled)
	local clipKids = visual.clipChildren
	local cpx, cpy, cpw, cph
	if clipKids then
		cpx, cpy, cpw, cph = love.graphics.getScissor()
		local sx1, sy1 = love.graphics.transformPoint(curOffset.x, curOffset.y)
		local sx2, sy2 = love.graphics.transformPoint(curOffset.x + visual.size.x, curOffset.y + visual.size.y)
		love.graphics.intersectScissor(sx1, sy1, math.max(0, sx2 - sx1), math.max(0, sy2 - sy1))
	end

	for _, childVis in ipairs(visual.children) do
		if childVis.visible then
			drawTasks(childVis, curOffset)
		end
	end

	if clipKids then
		love.graphics.setScissor(cpx, cpy, cpw, cph)
	end
end

function Display:draw()
	if self.visuals[1] and self.visuals[1].visible then
		drawTasks(self.visuals[1], vec(0, 0))
	end
end

return Display
