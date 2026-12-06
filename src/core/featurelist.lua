local S = ...

local env = S.env
local util = S.util
local style = S.style
local config = S.config

local TextService = game:GetService("TextService")
local RunService = game:GetService("RunService")

local featurelist = {}
local manual = {}
local manual_mode = false
local features = {}
local feature_seq = 0
local attach_seq = 0
local entries = {}
local rows = {}
local exiting = {}
local shown = true
local all_mode = false
local left_mode = false
local scheduled = false
local sort_dirty = true
local last_order = {}
local last_widths = {}
local visual_height = 0
local animation_time = 0.2
local dragging = false
local drag_moved = false
local drag_from
local drag_at
local rgb_mode = false
local rgb_link
local rgb_last = 0

local function values()
	return style.values
end

local touch = env.uis and env.uis.TouchEnabled == true
local mobile = env.mobile or touch
local base_width = mobile and 190 or 260
local top_offset = mobile and 90 or 12
local right_margin = 12
local rail_width = mobile and 3 or 4
local rail_gap = 0
local row_gap = 0
local row_transparency = 0.26

local base_row_height = util.size(mobile and 18 or 20)
local base_text_size = util.size(mobile and 12 or 13)
local base_value_size = util.size(mobile and 12 or 13)
local base_pad_left = mobile and 8 or 10
local base_pad_right = mobile and 7 or 10
local base_label_gap = 6

local row_height = base_row_height
local pad_left = base_pad_left
local pad_right = base_pad_right
local label_gap = base_label_gap
local text_size = base_text_size
local value_size = base_value_size

local min_row_height = mobile and 9 or 13
local min_text_size = mobile and 8 or 10
local compact_after = mobile and 8 or 16
local density_step = mobile and 0.045 or 0.02
local min_scale = mobile and 0.32 or 0.58
local min_pad_left = mobile and 3 or 6
local min_pad_right = mobile and 3 or 5
local min_label_gap = mobile and 2 or 4

local function card_width()
	local view = env.viewport()
	return math.min(base_width, math.max(160, view.X - 24))
end

local function apply_density(count)
	local scale = 1
	if count > compact_after then
		scale = 1 - (count - compact_after) * density_step
	end
	if count > 0 then
		local view = env.viewport()
		local available = math.max(96, view.Y - top_offset - 16)
		local fit = (available - (count - 1) * row_gap) / (count * base_row_height)
		scale = math.min(scale, fit)
	end
	scale = math.clamp(scale, min_scale, 1)
	row_height = math.max(min_row_height, math.floor(base_row_height * scale + 0.5))
	text_size = math.max(min_text_size, math.floor(base_text_size * scale + 0.5))
	value_size = math.max(min_text_size, math.floor(base_value_size * scale + 0.5))
	pad_left = math.max(min_pad_left, math.floor(base_pad_left * scale + 0.5))
	pad_right = math.max(min_pad_right, math.floor(base_pad_right * scale + 0.5))
	label_gap = math.max(min_label_gap, math.floor(base_label_gap * scale + 0.5))
end

local function max_row_width()
	return math.max(80, card_width() - rail_width - rail_gap)
end

local card = util.new("Frame", {
	Name = "feature_list",
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -right_margin, 0, top_offset),
	Size = UDim2.fromOffset(card_width(), 0),
	Visible = false,
	ClipsDescendants = true,
	ZIndex = 2,
	Parent = env.overlay,
})

local input_guard = util.new("TextButton", {
	Name = "input_guard",
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Active = true,
	Selectable = false,
	Size = UDim2.fromScale(1, 1),
	Text = "",
	ZIndex = 1,
	Parent = card,
})

local content = util.new("Frame", {
	Name = "content",
	BackgroundTransparency = 1,
	Size = UDim2.new(1, -(rail_width + rail_gap), 1, 0),
	ZIndex = 2,
	Parent = card,
})

local RGB_SEQUENCE = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 82, 82)),
	ColorSequenceKeypoint.new(0.17, Color3.fromRGB(255, 178, 72)),
	ColorSequenceKeypoint.new(0.34, Color3.fromRGB(250, 242, 100)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(106, 230, 126)),
	ColorSequenceKeypoint.new(0.67, Color3.fromRGB(82, 198, 255)),
	ColorSequenceKeypoint.new(0.84, Color3.fromRGB(126, 120, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 82, 82)),
})

local ROW_SHEEN = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
	ColorSequenceKeypoint.new(0.55, Color3.fromRGB(238, 241, 245)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(205, 210, 217)),
})

local RAIL_SHADE = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(210, 215, 222)),
})

local rail = util.new("Frame", {
	Name = "rail",
	BackgroundColor3 = values().accent,
	BorderSizePixel = 0,
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, 0, 0, 0),
	Size = UDim2.new(0, rail_width, 1, 0),
	Active = true,
	Selectable = false,
	ZIndex = 4,
	Parent = card,
})
util.corner(rail, 0)
local rail_gradient = util.new("UIGradient", {
	Name = "shade",
	Color = RAIL_SHADE,
	Enabled = true,
	Rotation = 90,
	Parent = rail,
})

local function side_row(row)
	if left_mode then
		row.strip.AnchorPoint = Vector2.new(0, 0)
		row.strip.Position = UDim2.fromOffset(0, 0)
	else
		row.strip.AnchorPoint = Vector2.new(1, 0)
		row.strip.Position = UDim2.new(1, 0, 0, 0)
	end
end

local function apply_side()
	if left_mode then
		rail.AnchorPoint = Vector2.new(0, 0)
		rail.Position = UDim2.fromOffset(0, 0)
		content.Position = UDim2.fromOffset(rail_width + rail_gap, 0)
	else
		rail.AnchorPoint = Vector2.new(1, 0)
		rail.Position = UDim2.new(1, 0, 0, 0)
		content.Position = UDim2.fromOffset(0, 0)
	end
	content.Size = UDim2.new(1, -(rail_width + rail_gap), 1, 0)
	for _, row in ipairs(rows) do
		side_row(row)
	end
	for _, row in ipairs(exiting) do
		side_row(row)
	end
end

local function update_side(width, x)
	local view = env.viewport()
	width = width or card.Size.X.Offset
	x = x or card.Position.X.Offset
	local center = view.X + x - width / 2
	local left = center < view.X / 2
	if left ~= left_mode then
		left_mode = left
		apply_side()
	end
end

local function card_height()
	return math.max(card.Size.Y.Offset, visual_height)
end

local function clamp_position(width, height)
	local view = env.viewport()
	width = width or card.Size.X.Offset
	height = height or card_height()
	local x = math.clamp(card.Position.X.Offset, math.min(0, width - view.X), 0)
	local y = math.clamp(card.Position.Y.Offset, 0, math.max(0, view.Y - height))
	if x ~= card.Position.X.Offset or y ~= card.Position.Y.Offset then
		card.Position = UDim2.new(1, x, 0, y)
	end
	update_side(width, x)
end

local function remember()
	config.place_featurelist({
		x = card.Position.X.Offset,
		y = card.Position.Y.Offset,
	})
end

local function begin_drag(input)
	local kind = input.UserInputType
	if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
		dragging = true
		drag_moved = false
		drag_from = input.Position
		drag_at = Vector2.new(card.Position.X.Offset, card.Position.Y.Offset)
	end
end

local rail_drag = rail.InputBegan:Connect(begin_drag)

local drag_move = env.uis.InputChanged:Connect(function(input)
	if not dragging then
		return
	end
	local kind = input.UserInputType
	if kind ~= Enum.UserInputType.MouseMovement and kind ~= Enum.UserInputType.Touch then
		return
	end
	local delta = input.Position - drag_from
	if delta.Magnitude < 1 then
		return
	end
	drag_moved = true
	local view = env.viewport()
	local width = card.Size.X.Offset
	local height = card_height()
	local x = math.clamp(drag_at.X + delta.X, math.min(0, width - view.X), 0)
	local y = math.clamp(drag_at.Y + delta.Y, 0, math.max(0, view.Y - height))
	card.Position = UDim2.new(1, x, 0, y)
	update_side(width, x)
end)

local drag_end = env.uis.InputEnded:Connect(function(input)
	local kind = input.UserInputType
	if dragging and (kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch) then
		dragging = false
		clamp_position()
		if drag_moved then
			remember()
		end
	end
end)

local function shorten(value)
	local text = tostring(value):gsub("%s+", " ")
	if #text > 22 then
		text = string.sub(text, 1, 20) .. "..."
	end
	return text
end

local function normalize(value, label)
	if value == nil or value == false then
		return nil
	end
	if type(value) == "table" then
		if value.active == false then
			return nil
		end
		local text = value.value
		if text == nil then
			text = value.text
		end
		local name = value.label or label
		if name == nil then
			return nil
		end
		return {
			label = tostring(name),
			value = text ~= nil and shorten(text) or nil,
		}
	end
	if value == true then
		if label == nil then
			return nil
		end
		return { label = tostring(label) }
	end
	if type(value) == "string" or type(value) == "number" then
		local text = shorten(value)
		if text == "" or label == nil then
			return nil
		end
		return { label = tostring(label), value = text }
	end
	return nil
end

local measured = {}
local measured_count = 0

local function measure(text, size, font)
	local value = tostring(text)
	if value == "" then
		return 0
	end
	local key = tostring(font) .. "|" .. tostring(size) .. "|" .. value
	local cached = measured[key]
	if cached then
		return cached
	end
	local width
	local ok, box = pcall(function()
		return TextService:GetTextSize(value, size, font, Vector2.new(2048, 128))
	end)
	if ok and typeof(box) == "Vector2" then
		width = math.ceil(box.X)
	else
		width = math.ceil(#value * size * 0.56)
	end
	if measured_count >= 512 then
		table.clear(measured)
		measured_count = 0
	end
	measured[key] = width
	measured_count = measured_count + 1
	return width
end

local function row_metrics(entry)
	local available = max_row_width() - pad_left - pad_right
	local label_w = measure(entry.label, text_size, values().font_medium)
	local value_w = entry.value and measure(entry.value, value_size, values().font) or 0
	if value_w > 0 then
		value_w = math.min(value_w, math.max(20, available - label_gap - 36))
		label_w = math.min(label_w, math.max(20, available - label_gap - value_w))
	else
		label_w = math.min(label_w, math.max(20, available))
	end
	local width = pad_left + label_w + (value_w > 0 and (label_gap + value_w) or 0) + pad_right
	return label_w, value_w, math.min(width, max_row_width())
end

local function apply_row_layout(row, instant)
	local label_w, value_w, width = row_metrics(row.entry)
	row.root.Size = UDim2.new(1, 0, 0, row_height)
	row.label.Size = UDim2.fromOffset(label_w, row_height)
	row.value.Size = UDim2.fromOffset(value_w, row_height)
	row.value.Position = UDim2.fromOffset(pad_left + label_w + (value_w > 0 and label_gap or 0), 0)
	row.value.Visible = value_w > 0
	row.target_width = width
	if instant and not row.appearing then
		row.strip.Size = UDim2.fromOffset(width, row_height)
	end
end

local function height()
	local count = #entries
	if count == 0 then
		return 0
	end
	return count * row_height + (count - 1) * row_gap
end

local function place_row(row, index, animate)
	local target = UDim2.fromOffset(0, (index - 1) * (row_height + row_gap))
	local density_changed = row.layout_height ~= nil and row.layout_height ~= row_height
	local changed = row.slot ~= index or density_changed or row.layout_gap ~= row_gap
	row.slot = index
	row.layout_height = row_height
	row.layout_gap = row_gap
	if not changed then
		return
	end
	if density_changed or mobile or not animate or not row.root.Parent then
		util.cancel(row.root)
		row.root.Position = target
	else
		util.tween(row.root, animation_time, { Position = target }, Enum.EasingStyle.Quint)
	end
end

local function update_corners()
	for _, row in ipairs(rows) do
		local corner = row.corner
		if corner then
			corner.TopLeftRadius = UDim.new(0, 0)
			corner.TopRightRadius = UDim.new(0, 0)
			corner.BottomLeftRadius = UDim.new(0, 0)
			corner.BottomRightRadius = UDim.new(0, 0)
		end
	end
end

local function grow_row(row)
	if not row.strip.Parent then
		return
	end
	row.appearing = true
	row.grow_token = (row.grow_token or 0) + 1
	local token = row.grow_token
	util.tween(row.strip, animation_time, {
		Size = UDim2.fromOffset(row.target_width or 0, row_height),
	}, Enum.EasingStyle.Quint)
	task.delay(animation_time, function()
		if row.grow_token == token then
			row.appearing = false
		end
	end)
end

local function resize(hold, animate)
	local total = height()
	local rail_total = total
	if hold then
		total = math.max(total, visual_height)
	end
	local width = card_width()
	local changed = total ~= visual_height or card.Size.X.Offset ~= width
	visual_height = total
	if changed then
		local target = UDim2.fromOffset(width, total)
		if animate and card.Parent then
			util.tween(card, animation_time, { Size = target }, Enum.EasingStyle.Quint)
		else
			util.cancel(card)
			card.Size = target
		end
	end
	content.Size = UDim2.new(1, -(rail_width + rail_gap), 1, 0)
	local rail_target = UDim2.new(0, rail_width, 0, rail_total)
	if animate and card.Parent then
		util.tween(rail, animation_time, { Size = rail_target }, Enum.EasingStyle.Quint)
	else
		util.cancel(rail)
		rail.Size = rail_target
	end
	card.Visible = shown and total > 0
	clamp_position(width, total)
end

local function remove_exiting(row)
	for index, item in ipairs(exiting) do
		if item == row then
			table.remove(exiting, index)
			return
		end
	end
end

local function cancel_exit(row)
	if not row.removing then
		return
	end
	row.removing = false
	row.exit_token = (row.exit_token or 0) + 1
	remove_exiting(row)
	util.cancel(row.strip)
	util.cancel(row.label)
	util.cancel(row.value)
	row.root.Visible = true
	row.root.ZIndex = 3
	row.strip.ZIndex = 3
	row.label.ZIndex = 3
	row.value.ZIndex = 3
	row.strip.BackgroundTransparency = row_transparency
	row.label.TextTransparency = 0
	row.value.TextTransparency = 0
	row.appearing = true
end

local function start_exit(row)
	if row.removing then
		return
	end
	row.removing = true
	row.appearing = false
	row.grow_token = (row.grow_token or 0) + 1
	row.exit_token = (row.exit_token or 0) + 1
	if mobile then
		row.root.Visible = false
	end
	row.root.ZIndex = 2
	row.strip.ZIndex = 2
	row.label.ZIndex = 2
	row.value.ZIndex = 2
	local token = row.exit_token
	exiting[#exiting + 1] = row
	util.cancel(row.strip)
	util.tween(row.strip, animation_time, {
		Size = UDim2.fromOffset(0, row_height),
		BackgroundTransparency = 1,
	}, Enum.EasingStyle.Quint)
	util.tween(row.label, animation_time, { TextTransparency = 1 }, Enum.EasingStyle.Quint)
	util.tween(row.value, animation_time, { TextTransparency = 1 }, Enum.EasingStyle.Quint)
	if row.edge then
		util.tween(row.edge, animation_time, { Transparency = 1 }, Enum.EasingStyle.Quint)
	end
	task.delay(animation_time, function()
		if row.exit_token ~= token or not row.removing then
			return
		end
		row.removing = false
		remove_exiting(row)
		if row.drag_link then
			row.drag_link:Disconnect()
			row.drag_link = nil
		end
		if row.root.Parent then
			row.root:Destroy()
		end
		if card.Parent and #exiting == 0 then
			resize(false, true)
		end
	end)
end

local function rgb_gradient(row)
	if row.rgb_gradient and row.rgb_gradient.Parent then
		return row.rgb_gradient
	end
	row.rgb_gradient = util.new("UIGradient", {
		Name = "rgb",
		Color = RGB_SEQUENCE,
		Enabled = false,
		Rotation = 90,
		Parent = row.label,
	})
	return row.rgb_gradient
end

local function rgb_phase(phase)
	return (phase * 0.16) % 1
end

local RAIL_STEPS = 16

local function rail_sequence(base)
	local points = {}
	for index = 0, RAIL_STEPS do
		local position = index / RAIL_STEPS
		local hue = (base - position) % 1
		points[#points + 1] = ColorSequenceKeypoint.new(position, Color3.fromHSV(hue, 1, 1))
	end
	return ColorSequence.new(points)
end

local function paint_rgb(phase)
	local base = rgb_phase(phase or os.clock())
	rail.BackgroundColor3 = Color3.new(1, 1, 1)
	rail_gradient.Color = rail_sequence(base)
	rail_gradient.Enabled = true
	rail_gradient.Offset = Vector2.new(0, 0)
	local total = math.max(2, #rows + #exiting)
	local function paint_row(row, index)
		local hue = (base - index / total) % 1
		local next_hue = (base - (index + 1) / total) % 1
		row.label.TextColor3 = Color3.new(1, 1, 1)
		local gradient = rgb_gradient(row)
		gradient.Enabled = true
		gradient.Offset = Vector2.new(0, 0)
		gradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromHSV(hue, 0.92, 1)),
			ColorSequenceKeypoint.new(1, Color3.fromHSV(next_hue, 0.92, 1)),
		})
		if row.edge then
			row.edge.Color = Color3.new(1, 1, 1)
			row.edge.Transparency = 0.86
		end
	end
	for index, row in ipairs(rows) do
		paint_row(row, index)
	end
	for index, row in ipairs(exiting) do
		paint_row(row, #rows + index)
	end
end

local function stop_rgb()
	if rgb_link then
		rgb_link:Disconnect()
		rgb_link = nil
	end
end

local function start_rgb()
	if rgb_link or not card.Parent then
		return
	end
	rgb_last = 0
	rgb_link = RunService.Heartbeat:Connect(function()
		if not rgb_mode or not card.Parent then
			stop_rgb()
			return
		end
		local now = os.clock()
		if now - rgb_last < 0.03 then
			return
		end
		rgb_last = now
		if shown then
			paint_rgb(now)
		end
	end)
end

local function paint()
	rail.BackgroundColor3 = values().accent
	rail_gradient.Color = RAIL_SHADE
	rail_gradient.Offset = Vector2.new(0, 0)
	rail_gradient.Enabled = true
	for _, row in ipairs(rows) do
		side_row(row)
		row.root.ZIndex = 3
		row.strip.ZIndex = 3
		row.label.ZIndex = 3
		row.value.ZIndex = 3
		row.strip.BackgroundColor3 = values().panel
		row.strip.BackgroundTransparency = row_transparency
		row.label.Font = values().font_medium
		row.label.TextSize = text_size
		row.label.TextColor3 = values().accent
		row.label.TextTransparency = 0
		row.value.Font = values().font
		row.value.TextSize = value_size
		row.value.TextColor3 = values().text
		row.value.TextTransparency = 0
		apply_row_layout(row, true)
		if row.edge then
			row.edge.Color = values().line
			row.edge.Transparency = 0.8
		end
		if row.rgb_gradient then
			row.rgb_gradient.Enabled = false
		end
		if row.appearing then
			grow_row(row)
		end
	end
	for _, row in ipairs(exiting) do
		row.label.TextColor3 = values().accent
		row.value.TextColor3 = values().text
		if row.rgb_gradient then
			row.rgb_gradient.Enabled = false
		end
		if row.edge then
			row.edge.Color = values().line
			row.edge.Transparency = 0.8
		end
	end
	if rgb_mode then
		paint_rgb()
	end
end

local function dedupe(list)
	local unique = {}
	local slots = {}
	for _, entry in ipairs(list) do
		local key = string.lower((entry.label:gsub("^%s+", ""):gsub("%s+$", "")))
		entry.id = "label:" .. key
		local slot = slots[key]
		if slot then
			if entry.seq < slot.owner.seq then
				slot.owner = entry
			end
			if entry.seq > slot.value.seq then
				slot.value = entry
			end
			if entry.explicit_order ~= nil and (slot.pinned == nil or entry.explicit_order < slot.pinned.explicit_order) then
				slot.pinned = entry
			end
		else
			slots[key] = {
				index = #unique + 1,
				owner = entry,
				value = entry,
				pinned = entry.explicit_order ~= nil and entry or nil,
			}
			unique[#unique + 1] = entry
		end
	end
	for _, slot in pairs(slots) do
		local owner = slot.owner
		local newest = slot.value
		owner.label = newest.label
		owner.value = newest.value
		if owner.explicit_order == nil and slot.pinned ~= nil then
			owner.explicit_order = slot.pinned.explicit_order
			owner.order = slot.pinned.order
		end
		unique[slot.index] = owner
	end
	return unique
end

local function collect()
	if manual_mode then
		local out = {}
		for index, item in ipairs(manual) do
			local entry = {
				label = item.label,
				value = item.value,
				id = "manual:" .. index,
				seq = index,
			}
			out[#out + 1] = entry
		end
		out = dedupe(out)
		apply_density(#out)
		for _, entry in ipairs(out) do
			entry.width = select(3, row_metrics(entry))
		end
		last_widths = {}
		for _, entry in ipairs(out) do
			last_widths[entry.id] = entry.width
		end
		return out
	end

	local candidates = {}
	local has_explicit = false
	for _, feature in pairs(features) do
		local ok, value = pcall(feature.getter)
		if ok then
			local entry = normalize(value, feature.label)
			if entry then
				entry.id = feature.id
				entry.seq = feature.seq
				entry.order = feature.order
				entry.explicit_order = feature.explicit_order
				candidates[#candidates + 1] = entry
				if feature.explicit_order ~= nil then
					has_explicit = true
				end
			end
		end
	end
	candidates = dedupe(candidates)
	apply_density(#candidates)
	for _, entry in ipairs(candidates) do
		entry.width = select(3, row_metrics(entry))
	end

	local widths = {}
	local width_changed = false
	for _, entry in ipairs(candidates) do
		local previous = last_widths[entry.id]
		if previous ~= nil and previous ~= entry.width then
			width_changed = true
		end
		widths[entry.id] = entry.width
	end
	last_widths = widths
	if width_changed then
		sort_dirty = true
	end

	local same_set = #last_order == #candidates
	if same_set then
		local present = {}
		for _, id in ipairs(last_order) do
			present[id] = true
		end
		for _, entry in ipairs(candidates) do
			if not present[entry.id] then
				same_set = false
				break
			end
		end
	end

	local function by_width(list)
		table.sort(list, function(a, b)
			if a.width ~= b.width then
				return a.width > b.width
			end
			return a.seq < b.seq
		end)
	end

	local function by_last(list)
		local position = {}
		for index, id in ipairs(last_order) do
			position[id] = index
		end
		table.sort(list, function(a, b)
			local pa = position[a.id] or math.huge
			local pb = position[b.id] or math.huge
			if pa ~= pb then
				return pa < pb
			end
			return a.seq < b.seq
		end)
	end

	if has_explicit then
		local explicit_list = {}
		local auto_list = {}
		for _, entry in ipairs(candidates) do
			if entry.explicit_order ~= nil then
				explicit_list[#explicit_list + 1] = entry
			else
				auto_list[#auto_list + 1] = entry
			end
		end
		table.sort(explicit_list, function(a, b)
			if a.explicit_order ~= b.explicit_order then
				return a.explicit_order < b.explicit_order
			end
			return a.seq < b.seq
		end)
		if sort_dirty or not same_set then
			by_width(auto_list)
			sort_dirty = false
		else
			by_last(auto_list)
		end
		local merged = {}
		for _, entry in ipairs(explicit_list) do
			merged[#merged + 1] = entry
		end
		for _, entry in ipairs(auto_list) do
			merged[#merged + 1] = entry
		end
		candidates = merged
	else
		if sort_dirty or not same_set then
			by_width(candidates)
			sort_dirty = false
		else
			by_last(candidates)
		end
	end

	local ids = {}
	for index, entry in ipairs(candidates) do
		ids[index] = entry.id
	end
	last_order = ids
	return candidates
end

local function create_row(entry)
	local root = util.new("Frame", {
		Name = "feature_row",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, row_height),
		ZIndex = 3,
		Parent = content,
	})
	local strip = util.new("Frame", {
		Name = "strip",
		BackgroundColor3 = values().panel,
		BackgroundTransparency = row_transparency,
		BorderSizePixel = 0,
		Active = true,
		Selectable = false,
		AnchorPoint = left_mode and Vector2.new(0, 0) or Vector2.new(1, 0),
		Position = left_mode and UDim2.fromOffset(0, 0) or UDim2.new(1, 0, 0, 0),
		Size = UDim2.fromOffset(0, row_height),
		ClipsDescendants = true,
		ZIndex = 3,
		Parent = root,
	})
	local corner = util.new("UICorner", {
		CornerRadius = UDim.new(0, 0),
		Parent = strip,
	})
	local edge = util.stroke(strip, values().line, 0.8)
	local sheen = util.new("UIGradient", {
		Name = "sheen",
		Color = ROW_SHEEN,
		Rotation = 90,
		Parent = strip,
	})
	local label = util.new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(pad_left, 0),
		Size = UDim2.fromOffset(0, row_height),
		Font = values().font_medium,
		Text = entry.label,
		TextColor3 = values().accent,
		TextSize = text_size,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextStrokeColor3 = Color3.new(0, 0, 0),
		TextStrokeTransparency = 0.72,
		ZIndex = 3,
		Parent = strip,
	})
	local value = util.new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(pad_left, 0),
		Size = UDim2.fromOffset(0, row_height),
		Font = values().font,
		Text = entry.value or "",
		TextColor3 = values().text,
		TextSize = value_size,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextStrokeColor3 = Color3.new(0, 0, 0),
		TextStrokeTransparency = 0.8,
		Visible = false,
		ZIndex = 3,
		Parent = strip,
	})
	return {
		id = entry.id,
		entry = entry,
		root = root,
		strip = strip,
		corner = corner,
		edge = edge,
		sheen = sheen,
		label = label,
		value = value,
		appearing = false,
		removing = false,
		exit_token = 0,
		grow_token = 0,
		drag_link = strip.InputBegan:Connect(begin_drag),
	}
end

local function build()
	if not card.Parent then
		return
	end
	local next_entries = collect()
	local all = {}
	for _, row in ipairs(rows) do
		all[row.id] = row
	end
	for _, row in ipairs(exiting) do
		all[row.id] = row
	end

	local used = {}
	local next_rows = {}
	for index, entry in ipairs(next_entries) do
		local row = all[entry.id]
		if row then
			used[row] = true
			if row.removing then
				cancel_exit(row)
			end
			row.entry = entry
			row.label.Text = entry.label
			row.value.Text = entry.value or ""
			apply_row_layout(row, not row.appearing)
			next_rows[#next_rows + 1] = row
		else
			row = create_row(entry)
			row.entry = entry
			apply_row_layout(row, false)
			row.strip.Size = UDim2.fromOffset(0, row_height)
			row.root.Position = UDim2.fromOffset(0, (index - 1) * (row_height + row_gap))
			row.slot = index
			row.appearing = true
			next_rows[#next_rows + 1] = row
		end
	end

	for _, row in ipairs(rows) do
		if not used[row] then
			start_exit(row)
		end
	end

	rows = next_rows
	entries = next_entries
	update_corners()
	resize(#exiting > 0, true)
	paint()
	for index, row in ipairs(rows) do
		place_row(row, index, true)
	end
end

function featurelist.set(list)
	if type(list) == "string" then
		list = { list }
	end
	local next_manual = {}
	if type(list) == "table" then
		for _, item in ipairs(list) do
			local label
			local value
			if type(item) == "string" then
				label = item
			elseif type(item) == "table" then
				label = item.label or item.name or item[1]
				value = item.value
				if value == nil then
					value = item[2]
				end
			end
			if label ~= nil then
				next_manual[#next_manual + 1] = {
					label = tostring(label),
					value = value ~= nil and shorten(value) or nil,
				}
			end
		end
	end
	manual = next_manual
	manual_mode = #manual > 0
	sort_dirty = true
	if manual_mode then
		shown = true
	end
	build()
	return featurelist.get()
end

function featurelist.enabled(opts, auto)
	local spec = type(opts) == "table" and opts.feature
	if spec == false then
		return false
	end
	return auto == true or spec ~= nil or all_mode
end

function featurelist.bind(id, label, getter, opts)
	if type(id) ~= "string" or id == "" or type(getter) ~= "function" then
		return nil
	end
	opts = type(opts) == "table" and opts or {}
	feature_seq = feature_seq + 1
	local explicit = tonumber(opts.order)
	features[id] = {
		id = id,
		label = tostring(label or id),
		getter = getter,
		opts = opts,
		explicit_order = explicit,
		order = explicit or feature_seq,
		seq = feature_seq,
	}
	sort_dirty = true
	build()
	return {
		id = id,
		Update = function()
			featurelist.touch()
		end,
		Remove = function()
			featurelist.unbind(id)
		end,
	}
end

function featurelist.attach(win, kind, label, opts, getter, auto)
	local spec = type(opts) == "table" and opts.feature
	if spec == false then
		return nil
	end
	local settings = type(spec) == "table" and spec or {}
	local name = type(spec) == "string" and spec or settings.label or label
	attach_seq = attach_seq + 1
	local id = tostring(win and win._key or "window")
		.. "/"
		.. tostring(kind or "feature")
		.. "/"
		.. tostring(label)
		.. "/"
		.. attach_seq
	return featurelist.bind(id, name, function()
		if not featurelist.enabled(opts, auto) then
			return nil
		end
		return getter()
	end, {
		order = settings.order,
		kind = kind,
	})
end

function featurelist.unbind(id)
	if features[id] then
		features[id] = nil
		sort_dirty = true
		build()
	end
end

function featurelist.touch()
	if scheduled then
		return
	end
	scheduled = true
	task.defer(function()
		scheduled = false
		if card.Parent then
			build()
		end
	end)
end

function featurelist.touch_if(opts, auto)
	if featurelist.enabled(opts, auto) then
		featurelist.touch()
	end
end

function featurelist.all(state)
	if state ~= nil and state ~= all_mode then
		all_mode = state == true
		sort_dirty = true
		build()
	end
	return all_mode
end

function featurelist.restore()
	local saved = config.featurelist_state()
	if type(saved) == "table" and type(saved.x) == "number" and type(saved.y) == "number" then
		card.Position = UDim2.new(1, saved.x, 0, saved.y)
	end
	clamp_position()
end

function featurelist.rgb(state)
	if state ~= nil then
		local next_mode = state == true
		if next_mode ~= rgb_mode then
			rgb_mode = next_mode
			if rgb_mode then
				start_rgb()
				paint_rgb()
			else
				stop_rgb()
				paint()
			end
		end
	end
	return rgb_mode
end

function featurelist.visible(state)
	shown = state == true
	card.Visible = shown and visual_height > 0
	return shown
end

function featurelist.get()
	local copy = {}
	for index, entry in ipairs(entries) do
		copy[index] = {
			label = entry.label,
			value = entry.value,
		}
	end
	return copy, shown
end

style.paint(paint)
paint()
apply_side()

local camera_link
local function watch_viewport()
	if camera_link then
		camera_link:Disconnect()
		camera_link = nil
	end
	local camera = workspace.CurrentCamera
	if camera then
		camera_link = camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			if card.Parent then
				featurelist.touch()
				resize(#exiting > 0, false)
				paint()
			end
		end)
	end
end
watch_viewport()
card.Destroying:Connect(function()
	dragging = false
	rgb_mode = false
	stop_rgb()
	if camera_link then
		camera_link:Disconnect()
		camera_link = nil
	end
	if rail_drag then
		rail_drag:Disconnect()
		rail_drag = nil
	end
	for _, row in ipairs(rows) do
		if row.drag_link then
			row.drag_link:Disconnect()
			row.drag_link = nil
		end
	end
	for _, row in ipairs(exiting) do
		if row.drag_link then
			row.drag_link:Disconnect()
			row.drag_link = nil
		end
	end
	if drag_move then
		drag_move:Disconnect()
		drag_move = nil
	end
	if drag_end then
		drag_end:Disconnect()
		drag_end = nil
	end
end)

S.featurelist = featurelist
