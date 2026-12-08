local S = ...

local env = S.env
local util = S.util
local style = S.style
local modal = S.modal
local icons = S.icons
local config = S.config
local tooltip = S.tooltip
local background = S.background
local sounds = S.sounds
local function bold()
	return style.values.font_bold
end
local function font()
	return style.values.font
end

local Window = {}
Window.roots = {}
Window.windows = {}
local DESIGN_SPECS = {
	spectrum = {
		name = "spectrum",
		label = "Spectrum",
		tabs = "top",
		head = 36,
		head_mobile = 40,
		row = 30,
		row_mobile = 36,
		width = 320,
		width_mobile = 272,
		min_width = 252,
		min_width_mobile = 210,
		pad = 0,
		gap = 0,
		card = false,
		cap = 0.56,
		side_width = 0,
	},
	slate = {
		name = "slate",
		label = "Slate",
		tabs = "side",
		head = 38,
		head_mobile = 44,
		row = 34,
		row_mobile = 40,
		width = 460,
		width_mobile = 460,
		min_width = 340,
		min_width_mobile = 280,
		pad = 8,
		gap = 5,
		card = true,
		cap = 0.66,
		top = 8,
		side_width = 108,
		solo_side_width = 84,
		min_width_solo = 380,
	},
}

local DESIGN_ALIASES = {
	spectrum = "spectrum",
	classic = "spectrum",
	original = "spectrum",
	design1 = "spectrum",
	["1"] = "spectrum",
	slate = "slate",
	sidebar = "slate",
	panel = "slate",
	kavo = "slate",
	design2 = "slate",
	["2"] = "slate",
}

local DESIGN_ORDER = { "spectrum", "slate" }
local default_design = "spectrum"
local design_global = false

local function design_spec(name)
	if type(name) == "number" then
		name = tostring(name)
	end
	if type(name) ~= "string" then
		return nil
	end
	local key = DESIGN_ALIASES[(string.lower(name):gsub("%s+", ""))]
	return key and DESIGN_SPECS[key] or nil
end

function Window.set_design(name, global)
	local spec = design_spec(name)
	if not spec then
		return false
	end
	default_design = spec.name
	if global ~= nil then
		design_global = global == true
	end
	return true
end

function Window.get_design()
	return default_design
end

function Window.is_design_global()
	return design_global
end

function Window.design_list()
	local list = {}
	for _, key in ipairs(DESIGN_ORDER) do
		local spec = DESIGN_SPECS[key]
		list[#list + 1] = { key = spec.name, label = spec.label }
	end
	return list
end

function Window.metrics(name, mobile, view)
	local spec = design_spec(name) or DESIGN_SPECS.spectrum
	view = view or Vector2.new(1280, 720)
	local min_width = math.min(mobile and spec.min_width_mobile or spec.min_width, math.max(160, view.X - 20))
	local natural = mobile and math.min(spec.width_mobile, view.X - 20) or spec.width
	local width = math.clamp(natural, min_width, math.max(min_width, view.X - 20))
	local side = spec.tabs == "side" and not mobile
	local out = {
		name = spec.name,
		label = spec.label,
		width = width,
		min_width = min_width,
		head = mobile and spec.head_mobile or spec.head,
		row = mobile and spec.row_mobile or spec.row,
		pad = spec.pad,
		gap = spec.gap,
		card = spec.card,
		cap = spec.cap,
		top = side and spec.top or 0,
		rail = side,
		rail_width = side and spec.side_width or 0,
		rail_width_solo = side and (spec.solo_side_width or spec.side_width) or 0,
		min_width_solo = side and spec.min_width_solo or nil,
	}
	out.content_left = out.rail_width + out.pad
	out.content_left_solo = out.rail_width_solo + out.pad
	return out
end

local nav = { owner = nil }

local function nav_claim(win)
	local previous = nav.owner
	if previous and previous ~= win and previous._nav_clear then
		previous._nav_clear()
	end
	nav.owner = win
end

local function nav_target()
	if nav.owner and nav.owner._nav_available and nav.owner._nav_available() then
		return nav.owner
	end
	local best
	for _, win in ipairs(Window.windows) do
		if win._nav_available and win._nav_available() and (not best or win.Gui.ZIndex > best.Gui.ZIndex) then
			best = win
		end
	end
	return best
end

local slots = 0
local top = 10
local GuiService = game:GetService("GuiService")
local inset_ok, inset = pcall(function()
	return GuiService:GetGuiInset()
end)
local safe_top = (inset_ok and inset and math.max(env.mobile and 70 or 80, math.floor(inset.Y + 2))) or (env.mobile and 70 or 80)

local function content_cap(view, header_height, factor)
	return math.max(120, math.floor(math.min(view.Y * (factor or 0.56), view.Y - safe_top - header_height - 16)))
end

local function max_body_height(view, header_height)
	return math.max(60, math.floor(view.Y - safe_top - header_height - 12))
end

local function values()
	return style.values
end

local function preferred_set(list)
	local set = {}
	if type(list) == "table" then
		for _, name in ipairs(list) do
			set[tostring(name)] = true
		end
	end
	return set
end

local function tab_preferred(spec)
	local source = type(spec) == "table" and spec or {}
	local open_list = source.open
	local closed_list = source.closed
	if type(source.sections) == "table" then
		open_list = open_list or source.sections.open
		closed_list = closed_list or source.sections.closed
	end
	return { open = preferred_set(open_list), closed = preferred_set(closed_list) }
end

local function spot(width)
	local vp = env.viewport()
	local per_row = math.max(1, math.floor((vp.X - 20) / (width + 8)))
	local index = slots
	slots = slots + 1
	local x = 10 + (index % per_row) * (width + 8)
	local base_y = safe_top + (env.mobile and 52 or 0)
	local y = base_y + math.floor(index / per_row) * 40
	if x + width > vp.X - 10 then
		x = math.max(10, vp.X - width - 10)
	end
	if y > vp.Y - 170 then
		y = base_y
	end
	return UDim2.fromOffset(x, y)
end

function Window.new(title, opts)
	opts = opts or {}
	title = title or "Window"
	local mobile = env.mobile
	local vp = env.viewport()
	local picked
	if not design_global or opts.global == false then
		picked = design_spec(opts.design)
	end
	local spec = picked or design_spec(default_design) or DESIGN_SPECS.spectrum
	local side_mode = spec.tabs == "side" and not mobile
	local solo_now = side_mode
	local key = config.window_key(title)
	local saved = config.window_state(key)
	local base = Window.metrics(spec.name, mobile, vp)
	local function min_width_at(view)
		local design_min = mobile and spec.min_width_mobile or (solo_now and spec.min_width_solo or spec.min_width)
		return math.min(design_min, math.max(160, view.X - 20))
	end
	local preferred = opts.width or base.width
	if saved and type(saved.width) == "number" then
		preferred = saved.width
	end
	local solo_widened = false
	local head = base.head
	local row_base = base.row
	local min_width = min_width_at(vp)
	local width = math.clamp(preferred, min_width, math.max(min_width, vp.X - 20))
	solo_widened = side_mode and width > preferred
	local cap = content_cap(vp, head, base.cap)
	local height_override
	if saved and type(saved.height) == "number" then
		height_override = math.clamp(saved.height, 34, max_body_height(vp, head))
	end
	local order = 0
	local open = not (saved and saved.open == false)
	local start = spot(width)
	if saved and type(saved.x) == "number" and type(saved.y) == "number" then
		start = UDim2.fromOffset(math.clamp(saved.x, -(width - 70), vp.X - 70), math.clamp(saved.y, safe_top, vp.Y - head - 4))
	end
	local links = {}
	local panels = {}
	local dragging = false
	local resizing = false
	local drag_from, drag_at
	local resize_from, resize_from_height, resize_at, resize_at_y

	local w = {}
	w._mobile = mobile
	w._design = spec.name
	w._card = base.card == true
	w._rowBase = row_base
	w._head = head
	w._scroll = nil
	w._key = key
	w._sound_muted = saved and saved.sound_muted == true

	function w._play_sound(name, opts)
		if not sounds or w._sound_muted then
			return false
		end
		return sounds.play(name, opts)
	end

	top = top + 1
	local root = util.new("Frame", {
		Name = "Window",
		Active = true,
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(width, head + 60),
		Position = start,
		ZIndex = top,
		Parent = env.windows,
	})
	Window.roots[#Window.roots + 1] = root
	w.Gui = root

	local body = util.new("Frame", {
		Name = "body",
		BackgroundColor3 = values().background,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 2,
		Parent = root,
	})
	local edge = util.stroke(body, values().line, 0.12)
	util.shadow(body, 30, 0.22)
	util.depth(body, 0.65)
	local input_guard = util.new("TextButton", {
		Name = "input_guard",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Active = true,
		Selectable = false,
		Size = UDim2.fromScale(1, 1),
		Text = "",
		ZIndex = 2,
		Parent = body,
	})

	local backdrop = util.new("Frame", {
		Name = "backdrop",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		ZIndex = 1,
		Parent = body,
	})
	local backdrop_image = util.new("ImageLabel", {
		Name = "image",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Image = "",
		ImageColor3 = Color3.new(1, 1, 1),
		ImageTransparency = 0.25,
		ScaleType = Enum.ScaleType.Crop,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 1,
		Parent = backdrop,
	})
	local backdrop_scrim = util.new("Frame", {
		Name = "scrim",
		BackgroundColor3 = values().background,
		BackgroundTransparency = 0.4,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 2,
		Parent = backdrop,
	})

	local function apply_backdrop(state)
		if not state.asset or state.status == "failed" then
			backdrop.Visible = false
			backdrop_image.Image = ""
			return
		end
		backdrop_image.Image = state.asset
		backdrop_image.ImageTransparency = state.transparency
		backdrop_image.ImageColor3 = state.tint
		backdrop_image.ScaleType = background.scale_type(state.scale)
		backdrop_scrim.BackgroundTransparency = state.scrim
		backdrop.Visible = true
	end

	if background then
		local stop = background.watch(apply_backdrop)
		links[#links + 1] = { Disconnect = stop }
	end

	local header = util.new("Frame", {
		Name = "header",
		BackgroundColor3 = values().panel,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, head),
		ZIndex = 3,
		Parent = body,
	})
	util.shadow(header, 12, 0.38)
	util.depth(header, 0.7)
	local seam = util.new("Frame", {
		BackgroundColor3 = values().line,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 0, 1, -1),
		Size = UDim2.new(1, 0, 0, 1),
		ZIndex = 4,
		Parent = header,
	})
	local mark = util.new("Frame", {
		BackgroundColor3 = values().accent,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(10, head / 2 - 6),
		Size = UDim2.fromOffset(3, 12),
		ZIndex = 4,
		Parent = header,
	})
	local caption = util.new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(19, 0),
		Size = UDim2.new(1, mobile and -148 or -112, 1, 0),
		Font = bold(),
		Text = string.upper(tostring(title or "Window")),
		TextColor3 = values().text,
		TextSize = util.size(10),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 4,
		Parent = header,
	})
	if type(opts.icon) == "string" and opts.icon ~= "" then
		local emblem = icons.image(header, opts.icon, 15, values().accent)
		if emblem then
			mark.Visible = false
			emblem.Position = UDim2.fromOffset(10, head / 2 - 7)
			emblem.ZIndex = 4
			caption.Position = UDim2.fromOffset(31, 0)
			caption.Size = UDim2.new(1, mobile and -160 or -124, 1, 0)
			style.paint(function()
				icons.tint(emblem, values().accent)
			end)
		end
	end

	style.paint(function()
		mark.BackgroundColor3 = values().accent
		caption.TextColor3 = values().text
	end)

	local function remember()
		config.place(key, {
			x = root.Position.X.Offset,
			y = root.Position.Y.Offset,
			width = width,
			height = height_override,
			open = open,
			sound_muted = w._sound_muted,
		})
	end

	local function ghost(offset)
		local hit = util.new("TextButton", {
			BackgroundColor3 = values().raised,
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, offset, 0.5, 0),
			Size = UDim2.fromOffset(mobile and 34 or 24, mobile and 34 or 24),
			Text = "",
			ZIndex = 5,
			Parent = header,
		})
		util.corner(hit, 0)
		util.hover(hit)
		return hit
	end

	local sound_hit = ghost(mobile and -82 or -60)
	local fold_hit = ghost(mobile and -44 or -33)
	local close_hit = ghost(-6)
	local sound_icon = icons.image(sound_hit, "volume", mobile and 16 or 14, values().muted)
	if sound_icon then
		sound_icon.AnchorPoint = Vector2.new(0.5, 0.5)
		sound_icon.Position = UDim2.fromScale(0.5, 0.5)
		icons.layer(sound_icon, 6)
	end
	local sound_slash = util.new("Frame", {
		BackgroundColor3 = values().bad,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Rotation = 45,
		Size = UDim2.fromOffset(mobile and 18 or 15, 1),
		Visible = false,
		ZIndex = 7,
		Parent = sound_hit,
	})
	local function paint_sound()
		local on = (not sounds or sounds.get_enabled()) and not w._sound_muted
		if sound_icon then
			icons.tint(sound_icon, on and values().accent or values().muted)
		end
		sound_slash.BackgroundColor3 = values().bad
		sound_slash.Visible = not on
	end
	if sounds and sounds.watch then
		local stop_sound_watch = sounds.watch(paint_sound)
		root.Destroying:Connect(stop_sound_watch)
	else
		paint_sound()
	end
	w._paint_sound = paint_sound

	local function toggle_window_sound()
		if not sounds then
			return
		end
		w._sound_muted = not w._sound_muted
		remember()
		paint_sound()
		if w._sound_muted then
			if sounds.get_enabled() then
				sounds.play("toggle_off", { force = true })
			end
		else
			w._play_sound("toggle_on")
		end
	end

	local function toggle_global_sound()
		if not sounds then
			return
		end
		if sounds.get_enabled() then
			sounds.set_enabled(false)
			sounds.play("toggle_off", { force = true })
		else
			sounds.set_enabled(true)
			sounds.play("toggle_on", { force = true })
		end
		paint_sound()
	end

	local hold_started = false
	local hold_fired = false
	local hold_token = 0
	sound_hit.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch then
			return
		end
		hold_started = true
		hold_fired = false
		hold_token = hold_token + 1
		local token = hold_token
		task.delay(0.55, function()
			if hold_started and hold_token == token and sound_hit.Parent and root.Parent then
				hold_started = false
				hold_fired = true
				toggle_global_sound()
			end
		end)
	end)
	sound_hit.InputEnded:Connect(function(input)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			hold_started = false
			hold_token = hold_token + 1
		end
	end)
	sound_hit.Activated:Connect(function()
		if hold_fired then
			hold_fired = false
			return
		end
		toggle_window_sound()
	end)
	if tooltip then
		tooltip.attach(sound_hit, "Tap to mute this window; hold to mute all sound")
	end
	local fold_bar_h = util.new("Frame", {
		BackgroundColor3 = values().muted,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(9, 1),
		Parent = fold_hit,
	})
	local fold_bar_v = util.new("Frame", {
		BackgroundColor3 = values().muted,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(1, open and 0 or 9),
		Parent = fold_hit,
	})
	local close_a = util.new("Frame", {
		BackgroundColor3 = values().muted,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Rotation = 45,
		Size = UDim2.fromOffset(9, 1),
		Parent = close_hit,
	})
	local close_b = util.new("Frame", {
		BackgroundColor3 = values().muted,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Rotation = -45,
		Size = UDim2.fromOffset(9, 1),
		Parent = close_hit,
	})
	close_hit.MouseEnter:Connect(function()
		close_a.BackgroundColor3 = values().bad
		close_b.BackgroundColor3 = values().bad
	end)
	close_hit.MouseLeave:Connect(function()
		close_a.BackgroundColor3 = values().muted
		close_b.BackgroundColor3 = values().muted
	end)

	local grab = util.new("TextButton", {
		Name = "grab",
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.new(1, -70, 1, 0),
		ZIndex = 4,
		Parent = header,
	})

	local scroll = util.new("ScrollingFrame", {
		Name = "content",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, head),
		Size = UDim2.new(1, 0, 0, 60),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.None,
		ClipsDescendants = true,
		Active = true,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = mobile and 4 or 3,
		ScrollBarImageColor3 = values().muted,
		ScrollBarImageTransparency = 0.2,
		VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
		ZIndex = 3,
		Parent = body,
	})
	w._scroll = scroll

	local list = util.new("UIListLayout", {
		Padding = UDim.new(0, base.gap),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = scroll,
	})

	local grip = util.new("TextButton", {
		Name = "resize",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, 0, 1, 0),
		Size = UDim2.fromOffset(mobile and 34 or 26, mobile and 14 or 16),
		Text = "",
		AutoButtonColor = false,
		ZIndex = 8,
		Parent = body,
	})
	local pips = {}
	for i = 1, 3 do
		pips[#pips + 1] = util.new("Frame", {
			BackgroundColor3 = values().muted,
			BackgroundTransparency = 0.55,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -3, 1, -3 - (i - 1) * 3),
			Size = UDim2.fromOffset(3 + i * 3, 1),
			Parent = grip,
		})
	end
	local grip_hot = false
	local function paint_grip()
		for _, pip in ipairs(pips) do
			pip.BackgroundColor3 = grip_hot and values().accent or values().muted
			pip.BackgroundTransparency = grip_hot and 0.25 or 0.55
		end
	end
	grip.MouseEnter:Connect(function()
		grip_hot = true
		paint_grip()
	end)
	grip.MouseLeave:Connect(function()
		grip_hot = false
		paint_grip()
	end)
	style.paint(paint_grip)

	local tab_h = mobile and (spec.tabs == "side" and 42 or 36) or 32
	local side_chip_h = 34
	local tabs = {}
	local section_records = {}
	local default_tab = {
		name = "Main",
		icon = nil,
		slots = {},
		section_of = {},
		section_ids = {},
		preferred = { open = {}, closed = {} },
		scroll = 0,
		order = 1,
		implicit = true,
	}
	tabs[1] = default_tab
	local active_tab = default_tab
	local strip_visible = false
	local side_visible = false

	local function new_rail(parent, vertical, pad_left, pad_right)
		local rail = util.new("ScrollingFrame", {
			Name = "rail",
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = vertical and Enum.AutomaticSize.Y or Enum.AutomaticSize.X,
			ClipsDescendants = true,
			ScrollBarThickness = 0,
			ScrollBarImageTransparency = 1,
			ScrollingDirection = vertical and Enum.ScrollingDirection.Y or Enum.ScrollingDirection.X,
			Size = UDim2.new(1, 0, 1, 0),
			ZIndex = 4,
			Parent = parent,
		})
		util.new("UIListLayout", {
			FillDirection = vertical and Enum.FillDirection.Vertical or Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, vertical and 2 or (spec.tabs == "side" and 6 or 4)),
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Left,
			VerticalAlignment = vertical and Enum.VerticalAlignment.Top or Enum.VerticalAlignment.Center,
			Parent = rail,
		})
		util.new("UIPadding", {
			PaddingTop = UDim.new(0, vertical and 5 or 0),
			PaddingBottom = UDim.new(0, vertical and 5 or 0),
			PaddingLeft = UDim.new(0, pad_left),
			PaddingRight = UDim.new(0, pad_right or 6),
			Parent = rail,
		})
		return rail
	end

	local strip, rail, side, side_rail, strip_seam, side_seam
	if side_mode then
		side = util.new("Frame", {
			Name = "rail",
			BackgroundColor3 = values().panel,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(0, head),
			Size = UDim2.new(0, base.rail_width, 1, -head),
			Visible = false,
			ZIndex = 3,
			Parent = body,
		})
		side_seam = util.new("Frame", {
			Name = "seam",
			BackgroundColor3 = values().line,
			BackgroundTransparency = 0.25,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 0, 0, 0),
			Size = UDim2.new(0, 1, 1, 0),
			ZIndex = 5,
			Parent = side,
		})
		side_rail = new_rail(side, true, 0, 0)
	else
		strip = util.new("Frame", {
			Name = "tabs",
			BackgroundColor3 = values().raised,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(0, head),
			Size = UDim2.new(1, 0, 0, tab_h),
			Visible = false,
			ZIndex = 3,
			Parent = body,
		})
		rail = new_rail(strip, false, spec.tabs == "side" and 8 or 6)
		strip_seam = util.new("Frame", {
			BackgroundColor3 = values().line,
			BackgroundTransparency = 0.2,
			BorderSizePixel = 0,
			Position = UDim2.new(0, 0, 1, -1),
			Size = UDim2.new(1, 0, 0, 1),
			ZIndex = 5,
			Parent = strip,
		})
		util.shadow(strip, 10, 0.5)
		util.depth(strip, 0.55)
	end

	local function content_top()
		return head + (side_mode and base.top or 0) + (strip_visible and tab_h or 0)
	end

	local function rail_width()
		if not side_mode then
			return 0
		end
		return solo_now and base.rail_width_solo or base.rail_width
	end

	local function content_left()
		return rail_width() + base.pad
	end

	local function chrome()
		return open and content_top() or head
	end

	local function size_content(height)
		scroll.Size = UDim2.new(1, -(content_left() + base.pad), 0, height)
	end

	local function place_content()
		scroll.Position = UDim2.fromOffset(content_left(), content_top())
		size_content(scroll.Size.Y.Offset)
	end

	local function layout_chrome()
		local was_solo = solo_now
		solo_now = side_mode and #tabs <= 1
		if was_solo and not solo_now and solo_widened then
			solo_widened = false
			local view = env.viewport()
			local min_width = min_width_at(view)
			width = math.clamp(preferred, min_width, math.max(min_width, view.X - 20))
			root.Size = UDim2.fromOffset(width, root.Size.Y.Offset)
		end
		local show = #tabs > 1 and open
		strip_visible = not side_mode and show
		side_visible = side_mode and open
		if strip then
			strip.Visible = strip_visible
		end
		if side then
			side.Visible = side_visible
			side.Size = UDim2.new(0, rail_width(), 1, -head)
		end
		place_content()
		w._head = content_top()
		for _, entry in ipairs(tabs) do
			if entry.facade then
				entry.facade._head = content_top()
			end
		end
	end

	local function fit(animate)
		cap = content_cap(env.viewport(), chrome(), base.cap)
		local floor = min_width_at(env.viewport())
		if width < floor then
			width = floor
		end
		local content_height = math.max(0, list.AbsoluteContentSize.Y + 2)
		local height
		if height_override then
			height = math.clamp(height_override, 34, max_body_height(env.viewport(), chrome()))
		else
			height = math.clamp(content_height, 34, cap)
		end
		scroll.CanvasSize = UDim2.fromOffset(0, content_height)
		place_content()
		size_content(height)
		grip.Visible = open
		local target = UDim2.fromOffset(width, chrome() + (open and height or 0))
		if animate then
			util.tween(root, 0.2, { Size = target })
		else
			root.Size = target
		end
	end

	local function paint_tab(tab)
		if not tab.chip then
			return
		end
		local on = tab == active_tab
		if side_mode then
			tab.chip.BackgroundColor3 = values().hover
			tab.chip.BackgroundTransparency = on and 0.06 or 1
			tab.chip.TextColor3 = on and values().accent or values().muted
			if tab.chip_edge then
				tab.chip_edge.Color = values().line
				tab.chip_edge.Transparency = 1
			end
			icons.tint(tab.emblem, on and values().accent or values().muted)
		elseif spec.tabs == "side" then
			tab.chip.BackgroundColor3 = on and values().accent or values().hover
			tab.chip.BackgroundTransparency = on and 0 or 1
			tab.chip.TextColor3 = on and style.on(values().accent) or values().muted
			if tab.chip_edge then
				tab.chip_edge.Color = on and values().accent or values().line
				tab.chip_edge.Transparency = 1
			end
			icons.tint(tab.emblem, on and style.on(values().accent) or values().muted)
		else
			tab.chip.BackgroundColor3 = values().raised
			tab.chip.BackgroundTransparency = on and 0.18 or 1
			tab.chip.TextColor3 = on and values().accent or values().muted
			if tab.chip_edge then
				tab.chip_edge.Color = on and values().accent or values().line
				tab.chip_edge.Transparency = on and 0.68 or 1
			end
			icons.tint(tab.emblem, on and values().accent or values().muted)
		end
	end

	local set_tab

	local function chip_for(tab)
		local vertical = side_mode
		local chip = util.new("TextButton", {
			Name = "tab",
			BackgroundColor3 = values().hover,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			AutomaticSize = vertical and Enum.AutomaticSize.None or Enum.AutomaticSize.X,
			LayoutOrder = tab.order,
			Size = vertical and UDim2.new(1, 0, 0, side_chip_h) or UDim2.fromOffset(0, tab_h - 2),
			Font = font(),
			Text = vertical and tab.name or string.upper(tab.name),
			TextColor3 = values().muted,
			TextSize = util.size(vertical and 11 or 9),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 4,
			Parent = vertical and side_rail or rail,
		})
		util.corner(chip, 0)
		local chip_edge = util.stroke(chip, values().line, 1)
		tab.chip_edge = chip_edge
		if not vertical then
			util.new("UISizeConstraint", {
				MaxSize = Vector2.new(mobile and 132 or 152, tab_h),
				Parent = chip,
			})
		end
		local has_icon = type(tab.icon) == "string" and tab.icon ~= ""
		local pad_left = vertical and (has_icon and 24 or 12) or (has_icon and 21 or 7)
		local pad_right = vertical and 8 or 7
		local padding = util.new("UIPadding", {
			PaddingLeft = UDim.new(0, pad_left),
			PaddingRight = UDim.new(0, pad_right),
			Parent = chip,
		})
		local emblem
		if has_icon then
			emblem = icons.image(chip, tab.icon, 11, values().muted)
			if emblem then
				emblem.AnchorPoint = Vector2.new(0, 0.5)
				emblem.Position = UDim2.new(0, (vertical and 9 or 7) - pad_left, 0.5, 0)
				icons.layer(emblem, 5)
			else
				padding.PaddingLeft = UDim.new(0, vertical and 8 or 7)
			end
		end
		tab.chip = chip
		tab.emblem = emblem
		chip.MouseEnter:Connect(function()
			if tab ~= active_tab then
				util.tween(chip, 0.1, { BackgroundTransparency = 0.86 })
			end
		end)
		chip.MouseLeave:Connect(function()
			if tab ~= active_tab then
				util.tween(chip, 0.12, { BackgroundTransparency = 1 })
			end
		end)
		util.tap(chip, function()
			if tab ~= active_tab then
				w._play_sound("tab")
			end
			set_tab(tab)
		end)
		if tooltip and tab.tooltip then
			tooltip.attach(chip, tab.tooltip)
		end
		return chip
	end

	set_tab = function(tab, force)
		if not tab or (tab == active_tab and not force) then
			paint_tab(active_tab)
			return
		end
		if active_tab then
			active_tab.scroll = scroll.CanvasPosition.Y
		end
		active_tab = tab
		for _, entry in ipairs(tabs) do
			for _, slot in ipairs(entry.slots) do
				if slot.Parent then
					local record = entry.section_of[slot]
					slot.Visible = entry == tab and (record == nil or record.open)
				end
			end
			paint_tab(entry)
		end
		layout_chrome()
		if tooltip then
			tooltip.hide()
		end
		modal.dismiss()
		if w._nav_clear then
			w._nav_clear()
		end
		fit(false)
		local target = tab.scroll or 0
		task.defer(function()
			if active_tab == tab and scroll.Parent then
				scroll.CanvasPosition = Vector2.new(0, target)
			end
		end)
	end

	local function make_tab(name, tab_icon, note, tab_order, tab_spec)
		if not default_tab.chip then
			chip_for(default_tab)
		end
		local tab = {
			name = name,
			icon = tab_icon,
			tooltip = note,
			slots = {},
			section_of = {},
			section_ids = {},
			preferred = tab_preferred(tab_spec),
			scroll = 0,
			order = tab_order,
			implicit = false,
		}
		tabs[#tabs + 1] = tab
		chip_for(tab)
		return tab
	end

	local function front()
		top = top + 1
		root.ZIndex = top
		nav_claim(w)
	end
	w._front = front
	input_guard.InputBegan:Connect(front)

	local function fold(state, save)
		if state == nil then
			state = not open
		end
		if state == open then
			return
		end
		open = state
		layout_chrome()
		scroll.Visible = true
		util.tween(fold_bar_v, 0.15, { Size = UDim2.fromOffset(1, open and 0 or 9) })
		fit(true)
		if not open then
			task.delay(0.24, function()
				if not open and scroll.Parent then
					scroll.Visible = false
				end
			end)
		end
		if save ~= false then
			remember()
		end
	end

	local function close()
		remember()
		modal.dismiss()
		if tooltip then
			tooltip.hide()
		end
		root:Destroy()
	end

	util.tap(fold_hit, function()
		w._play_sound("click")
		fold()
	end)
	util.tap(close_hit, function()
		w._play_sound("close")
		close()
	end)

	grab.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			dragging = true
			drag_from = input.Position
			drag_at = root.Position
			front()
			modal.dismiss()
		end
	end)

	grip.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			resizing = true
			util.cancel(root)
			resize_from = width
			resize_from_height = root.Size.Y.Offset - chrome()
			resize_at = input.Position.X
			resize_at_y = input.Position.Y
			front()
			modal.dismiss()
		end
	end)

	root.InputBegan:Connect(front)
	S.options.attach(grab, title, function()
		return {
			{ label = open and "Collapse window" or "Expand window", run = function() fold() end },
			{ label = "Close window", run = close },
		}
	end, w._play_sound)

	local resize_to
	local resize_pending = false

	local function commit_resize()
		resize_pending = false
		if not resizing or not resize_to then
			return
		end
		local view = env.viewport()
		local min_width = min_width_at(view)
		local next_width = math.clamp(resize_from + (resize_to.X - resize_at), min_width, math.max(min_width, view.X - 20))
		local delta_y = resize_to.Y - resize_at_y
		resize_to = nil
		local width_changed = math.abs(next_width - width) >= 1
		local height_changed = math.abs(delta_y) >= 1
		if not width_changed and not height_changed then
			return
		end
		if width_changed then
			width = next_width
			preferred = width
			solo_widened = false
		end
		if height_changed then
			height_override = math.clamp(resize_from_height + delta_y, 34, max_body_height(view, chrome()))
		end
		local body_height = height_override or math.max(34, root.Size.Y.Offset - chrome())
		body_height = math.clamp(body_height, 34, max_body_height(view, chrome()))
		place_content()
		size_content(body_height)
		root.Size = UDim2.fromOffset(width, chrome() + (open and body_height or 0))
	end

	local function schedule_resize()
		if resize_pending then
			return
		end
		resize_pending = true
		task.defer(commit_resize)
	end

	local function follow(input)
		local moving = input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch
		if not moving then
			return
		end
		local view = env.viewport()
		if dragging then
			local delta = input.Position - drag_from
			local x = math.clamp(drag_at.X.Offset + delta.X, -(width - 70), view.X - 70)
			local y = math.clamp(drag_at.Y.Offset + delta.Y, safe_top, view.Y - chrome() - 4)
			root.Position = UDim2.fromOffset(x, y)
		elseif resizing then
			resize_to = input.Position
			schedule_resize()
		end
	end

	w._link = function(signal, fn)
		local conn = signal:Connect(fn)
		links[#links + 1] = conn
		return conn
	end

	local stop = env.uis.InputEnded:Connect(function(input)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			local moved = dragging or resizing
			local was_resizing = resizing
			if was_resizing and resize_to then
				commit_resize()
			end
			dragging = false
			resizing = false
			resize_pending = false
			resize_to = nil
			if moved then
				if was_resizing then
					fit(false)
				end
				remember()
			end
		end
	end)
	links[#links + 1] = stop

	local moved = env.uis.InputChanged:Connect(follow)
	links[#links + 1] = moved

	local measured = list:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
		if resizing then
			return
		end
		fit(true)
	end)
	links[#links + 1] = measured

	local function refit()
		local view = env.viewport()
		if view.X <= 0 or view.Y <= 0 then
			return
		end
		local min_width = min_width_at(view)
		width = math.clamp(preferred, min_width, math.max(min_width, view.X - 20))
		cap = content_cap(view, chrome(), base.cap)
		if height_override then
			height_override = math.clamp(height_override, 34, max_body_height(view, chrome()))
		end
		root.Position = UDim2.fromOffset(
			math.clamp(root.Position.X.Offset, -math.max(0, width - 70), math.max(0, view.X - 70)),
			math.clamp(root.Position.Y.Offset, safe_top, math.max(safe_top, view.Y - chrome() - 4))
		)
		root.Size = UDim2.fromOffset(width, root.Size.Y.Offset)
		fit(false)
	end

	local camera_link
	local function watch_camera()
		if camera_link then
			camera_link:Disconnect()
			camera_link = nil
		end
		local camera = workspace.CurrentCamera
		if camera then
			camera_link = camera:GetPropertyChangedSignal("ViewportSize"):Connect(refit)
			links[#links + 1] = camera_link
		end
		refit()
	end
	watch_camera()
	local camera_switch = workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watch_camera)
	links[#links + 1] = camera_switch

	local function slot_for(tab, height, ungrouped)
		order = order + 1
		local slot = util.new("Frame", {
			Name = "slot",
			BackgroundTransparency = 1,
			LayoutOrder = order,
			Size = UDim2.new(1, 0, 0, height or row_base),
			Parent = scroll,
		})
		tab.slots[#tab.slots + 1] = slot
		if tab.cursor and not ungrouped then
			tab.cursor.slots[#tab.cursor.slots + 1] = slot
			tab.section_of[slot] = tab.cursor
		end
		local record = tab.section_of[slot]
		slot.Visible = tab == active_tab and (record == nil or record.open)
		return slot
	end

	local function toggle_section(record, state)
		if not record then
			return
		end
		if state == nil then
			state = not record.open
		end
		local changed = record.open ~= state
		record.open = state
		if changed and record.id then
			config.place_section(key, record.id, state)
		end
		for _, slot in ipairs(record.slots) do
			if slot.Parent then
				slot.Visible = state and record.tab == active_tab
			end
		end
		if w._nav_refresh then
			w._nav_refresh()
		end
		if w._fit then
			task.defer(function()
				if w.Gui and w.Gui.Parent and w._fit then
					w._fit(true)
				end
			end)
		end
	end

	local function new_section(tab, default_open, title, id)
		local name = tostring(title or "Section")
		local base = type(id) == "string" and id ~= "" and id or name
		local counts = tab.section_ids
		if not counts then
			counts = {}
			tab.section_ids = counts
		end
		local count = (counts[base] or 0) + 1
		counts[base] = count
		local ident = tostring(tab.name or "Tab") .. "/" .. (count == 1 and base or (base .. "#" .. count))
		local developer
		local preferred = tab.preferred
		if preferred then
			if preferred.closed and (preferred.closed[name] or preferred.closed[ident]) then
				developer = false
			elseif preferred.open and (preferred.open[name] or preferred.open[ident]) then
				developer = true
			end
		end
		if developer == nil then
			developer = default_open == true
		end
		local state = config.section_state(key, ident)
		if state == nil then
			state = developer
		end
		local record = { open = state == true, default_open = developer, slots = {}, tab = tab, id = ident }
		section_records[#section_records + 1] = record
		return record
	end

	function w._slot(height, ungrouped)
		return slot_for(active_tab, height, ungrouped)
	end

	function w._new_section(default_open, title, id)
		return new_section(active_tab, default_open, title, id)
	end

	function w._focus_section(record)
		active_tab.cursor = record
	end

	function w._toggle_section(record, state)
		toggle_section(record, state)
	end

	local function make_row(tab, height)
		local row = slot_for(tab, height or row_base, nil)
		if base.card then
			row.BackgroundColor3 = values().panel
			row.BackgroundTransparency = 0
			util.corner(row)
			local edge = util.stroke(row, values().line, 0.7)
			local hot = false
			local function tint(on)
				hot = on
				util.tween(row, on and 0.1 or 0.15, { BackgroundColor3 = on and values().hover or values().panel })
			end
			row.MouseEnter:Connect(function()
				tint(true)
			end)
			row.MouseLeave:Connect(function()
				tint(false)
			end)
			row.InputBegan:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.Touch then
					tint(true)
				end
			end)
			row.InputEnded:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.Touch then
					tint(false)
				end
			end)
			local function watch(child)
				local class = child.ClassName
				if class ~= "TextButton" and class ~= "ImageButton" then
					return
				end
				child.InputBegan:Connect(function(input)
					if input.UserInputType == Enum.UserInputType.Touch then
						tint(true)
					end
				end)
				child.InputEnded:Connect(function(input)
					if input.UserInputType == Enum.UserInputType.Touch then
						tint(false)
					end
				end)
			end
			for _, child in ipairs(row:GetChildren()) do
				watch(child)
			end
			row.ChildAdded:Connect(watch)
			style.paint(function()
				row.BackgroundColor3 = hot and values().hover or values().panel
				edge.Color = values().line
			end)
		else
			row.BackgroundColor3 = values().hover
			row.BackgroundTransparency = 1
			local line = util.divider(row)
			style.paint(function()
				row.BackgroundColor3 = values().hover
				line.BackgroundColor3 = values().line
			end)
		end
		return row
	end

	function w._row(height)
		return make_row(active_tab, height)
	end

	function w._options(row, title, build)
		if S.options then
			return S.options.attach(row, title, build, w._play_sound)
		end
	end

	function w._popover(panel)
		panels[#panels + 1] = panel
		return panel
	end

	w._fit = fit
	w._modal = modal

	function w._bind(kind, label, api)
		if type(api) == "table" and api.save == false then
			return nil
		end
		return config.bind(key, kind, label, api)
	end

	function w._store(id, value)
		if id then
			config.put(key, id, value)
		end
	end

	w._nav_available = function()
		return root.Visible and root.Parent ~= nil and open
	end

	local nav_items = {}
	local nav_current

	local function shown(object)
		local node = object
		while node do
			if node.Visible == false then
				return false
			end
			if node == scroll then
				return true
			end
			node = node.Parent
		end
		return true
	end

	local function nav_item_available(item)
		local row = item.row
		if not row or not row.Parent or not shown(row) or row.AbsoluteSize.Y <= 0 then
			return false
		end
		if item.is_enabled and not item.is_enabled() then
			return false
		end
		return true
	end

	local function nav_scroll(item)
		local row = item.row
		if not row or not row.Parent or not scroll.Parent then
			return
		end
		local top = row.AbsolutePosition.Y - scroll.AbsolutePosition.Y + scroll.CanvasPosition.Y
		local view_top = scroll.CanvasPosition.Y
		local view_bottom = view_top + scroll.AbsoluteSize.Y
		if top < view_top then
			scroll.CanvasPosition = Vector2.new(scroll.CanvasPosition.X, math.max(0, top - 2))
		elseif top + row.AbsoluteSize.Y > view_bottom then
			scroll.CanvasPosition = Vector2.new(scroll.CanvasPosition.X, math.max(0, top + row.AbsoluteSize.Y - scroll.AbsoluteSize.Y + 2))
		end
	end

	local function nav_clear()
		if nav_current then
			if nav_current.edge then
				nav_current.edge.Transparency = 1
			end
			if nav_current.bar then
				nav_current.bar.Visible = false
			end
		end
		nav_current = nil
	end

	w._nav_clear = nav_clear

	local function nav_focus(item)
		if nav_current and nav_current ~= item then
			if nav_current.edge then
				nav_current.edge.Transparency = 1
			end
			if nav_current.bar then
				nav_current.bar.Visible = false
			end
		end
		nav_current = item
		if item.edge then
			item.edge.Transparency = 0.15
		end
		if item.bar then
			item.bar.Visible = true
		end
		nav_scroll(item)
	end

	local function nav_walk(index, direction)
		local count = #nav_items
		if count == 0 then
			return
		end
		for _ = 1, count do
			index = index + direction
			if index > count then
				index = 1
			elseif index < 1 then
				index = count
			end
			local item = nav_items[index]
			if nav_item_available(item) then
				nav_focus(item)
				return
			end
		end
		nav_clear()
	end

	local function nav_step(direction)
		local index = nav_current and nav_current.index or (direction > 0 and 0 or #nav_items + 1)
		nav_walk(index, direction)
	end

	local function nav_edge(direction)
		nav_walk(direction > 0 and 0 or #nav_items + 1, direction)
	end

	local function nav_activate()
		local item = nav_current
		if not item or not item.activate or not nav_item_available(item) then
			nav_clear()
			return
		end
		task.defer(function()
			if nav_current == item and nav_item_available(item) then
				item.activate()
			end
		end)
	end

	local function nav_adjust(direction)
		local item = nav_current
		if item and item.adjust and nav_item_available(item) then
			item.adjust(direction)
		end
	end

	function w._nav_register(row, opts)
		opts = opts or {}
		local nav_edge = util.new("UIStroke", {
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Color = values().accent,
			Thickness = 1,
			Transparency = 1,
			Parent = row,
		})
		local bar = util.new("Frame", {
			Name = "nav_focus_bar",
			BackgroundColor3 = values().accent,
			Active = false,
			BorderSizePixel = 0,
			Size = UDim2.new(0, 2, 1, 0),
			Visible = false,
			ZIndex = 20,
			Parent = row,
		})
		style.paint(function()
			nav_edge.Color = values().accent
			bar.BackgroundColor3 = values().accent
		end)
		local item = {
			row = row,
			edge = nav_edge,
			bar = bar,
			activate = opts.activate,
			adjust = opts.adjust,
			is_enabled = opts.is_enabled,
			kind = opts.kind,
			label = opts.label,
			index = #nav_items + 1,
		}
		nav_items[#nav_items + 1] = item
		return item
	end

	function w._nav_refresh()
		if nav_current and not nav_item_available(nav_current) then
			nav_clear()
		end
	end

	local function nav_ready()
		return root.Visible and root.Parent ~= nil and open and not S.splash_open and not util.focused_text_box() and not S.binding and not modal.current
	end

	local function nav_here()
		if nav_target() ~= w then
			return false
		end
		if nav.owner ~= w then
			nav_claim(w)
		end
		return true
	end

	local nav_input = env.uis.InputBegan:Connect(function(input, processed)
		if processed or not nav_ready() or not nav_here() then
			return
		end
		local code = input.KeyCode
		local kind = input.UserInputType
		if kind == Enum.UserInputType.Keyboard then
			if code == Enum.KeyCode.Down or code == Enum.KeyCode.Tab then
				nav_step(1)
			elseif code == Enum.KeyCode.Up then
				nav_step(-1)
			elseif code == Enum.KeyCode.Home then
				nav_edge(1)
			elseif code == Enum.KeyCode.End then
				nav_edge(-1)
			elseif code == Enum.KeyCode.Return or code == Enum.KeyCode.KeypadEnter then
				nav_activate()
			elseif code == Enum.KeyCode.Left then
				nav_adjust(-1)
			elseif code == Enum.KeyCode.Right then
				nav_adjust(1)
			elseif code == Enum.KeyCode.Escape then
				nav_clear()
			end
		elseif string.match(kind.Name, "^Gamepad") then
			if code == Enum.KeyCode.DPadDown then
				nav_step(1)
			elseif code == Enum.KeyCode.DPadUp then
				nav_step(-1)
			elseif code == Enum.KeyCode.DPadLeft then
				nav_adjust(-1)
			elseif code == Enum.KeyCode.DPadRight then
				nav_adjust(1)
			elseif code == Enum.KeyCode.ButtonA then
				nav_activate()
			elseif code == Enum.KeyCode.ButtonB then
				nav_clear()
			end
		end
	end)
	links[#links + 1] = nav_input

	local stick_latched = false
	local stick_next = 0
	local nav_changed = env.uis.InputChanged:Connect(function(input)
		if not string.match(input.UserInputType.Name, "^Gamepad") then
			stick_latched = false
			return
		end
		if not nav_ready() or not nav_here() then
			stick_latched = false
			return
		end
		local y = input.Position.Y
		local direction = y > 0.55 and -1 or (y < -0.55 and 1 or 0)
		if direction == 0 then
			stick_latched = false
			return
		end
		local now = os.clock()
		if stick_latched and now < stick_next then
			return
		end
		nav_step(direction)
		stick_latched = true
		stick_next = now + 0.18
	end)
	links[#links + 1] = nav_changed

	local function surface(tab)
		local api = {}
		api._tab = tab
		tab.facade = api
		api._mobile = mobile
		api._design = spec.name
		api._card = base.card == true
		api._head = chrome()
		api._scroll = scroll
		api.Gui = root

		function api._slot(height, ungrouped)
			return slot_for(tab, height, ungrouped)
		end

		function api._row(height)
			return make_row(tab, height)
		end

		function api._options(row, caption, build)
			if S.options then
				return S.options.attach(row, caption, build, w._play_sound)
			end
		end

		function api._play_sound(name, opts)
			return w._play_sound(name, opts)
		end

		function api._popover(panel)
			panels[#panels + 1] = panel
			return panel
		end

		api._fit = fit
		api._modal = modal

		function api._bind(kind, caption, handler)
			return w._bind(kind, caption, handler)
		end

		function api._store(id, value)
			w._store(id, value)
		end

		function api._link(signal, fn)
			return w._link(signal, fn)
		end

		function api._nav_register(row, spec)
			return w._nav_register(row, spec)
		end

		function api._nav_refresh()
			w._nav_refresh()
		end

		function api._nav_clear()
			w._nav_clear()
		end

		function api._new_section(default_open, title, id)
			return new_section(tab, default_open, title, id)
		end

		function api._focus_section(record)
			tab.cursor = record
		end

		function api._toggle_section(record, state)
			toggle_section(record, state)
		end

		return api
	end

	local function decorate(target)
		target.button = function(self, text, callback, icon, spec)
			return S.inputs.button(self, text, callback, icon, spec)
		end
		target.toggle = function(self, text, a, b, spec)
			return S.inputs.toggle(self, text, a, b, spec)
		end
		target.slider = function(self, text, min, max, default, callback, step, icon, spec)
			return S.inputs.slider(self, text, min, max, default, callback, step, icon, spec)
		end
		target.keybind = function(self, text, default, callback, icon, spec)
			return S.inputs.keybind(self, text, default, callback, icon, spec)
		end
		target.dropdown = function(self, text, options, default, callback, multi, icon, spec)
			return S.selects.dropdown(self, text, options, default, callback, multi, icon, spec)
		end
		target.colorpicker = function(self, text, default, callback, icon, spec)
			return S.selects.colorpicker(self, text, default, callback, icon, spec)
		end
		target.textbox = function(self, text, default, callback, icon, spec)
			return S.text.textbox(self, text, default, callback, icon, spec)
		end
		target.section = function(self, text, icon, opts)
			return S.text.section(self, text, icon, opts)
		end
		target.label = function(self, text)
			return S.text.label(self, text)
		end
		target.separator = function(self)
			return S.text.separator(self)
		end
		return target
	end

	function w.Tab(self, name, tab_spec)
		tab_spec = type(tab_spec) == "table" and tab_spec or {}
		local label = tostring(name or "Tab")
		local tab_icon = type(tab_spec.icon) == "string" and tab_spec.icon ~= "" and tab_spec.icon or nil
		local note = type(tab_spec.tooltip) == "string" and tab_spec.tooltip ~= "" and tab_spec.tooltip or nil
		local tab
		if #tabs == 1 and default_tab.implicit and #default_tab.slots == 0 then
			tab = default_tab
			tab.name = label
			tab.icon = tab_icon
			tab.tooltip = note
			tab.preferred = tab_preferred(tab_spec)
			tab.implicit = false
			if tab.chip and tab.chip.Parent then
				tab.chip:Destroy()
			end
			chip_for(tab)
		else
			tab = make_tab(label, tab_icon, note, #tabs + 1, tab_spec)
		end
		layout_chrome()
		set_tab(tab, true)
		return decorate(surface(tab))
	end

	function w:SetTitle(text)
		caption.Text = tostring(text)
	end

	function w:Toggle(state)
		fold(state)
	end

	function w:Destroy()
		remember()
		root:Destroy()
	end

	function w:Close()
		close()
	end

	decorate(w)

	config.attach_window(key, {
		restore = function(state)
			local view = env.viewport()
			if type(state.width) == "number" then
				local min_width = min_width_at(view)
				width = math.clamp(state.width, min_width, math.max(min_width, view.X - 20))
				root.Size = UDim2.fromOffset(width, root.Size.Y.Offset)
			end
			if type(state.height) == "number" then
				height_override = math.clamp(state.height, 34, max_body_height(view, chrome()))
			end
			if type(state.x) == "number" and type(state.y) == "number" then
				root.Position = UDim2.fromOffset(math.clamp(state.x, -(width - 70), view.X - 70), math.clamp(state.y, safe_top, math.max(safe_top, view.Y - chrome() - 4))
				)
			end
			if state.open ~= nil then
				open = state.open ~= false
				scroll.Visible = open
				fold_bar_v.Size = UDim2.fromOffset(1, open and 0 or 9)
			end
			w._sound_muted = state.sound_muted == true
			if w._paint_sound then
				w._paint_sound()
			end
			for _, record in ipairs(section_records) do
				local saved = config.section_state(key, record.id)
				if saved ~= nil then
					record.open = saved
				else
					record.open = record.default_open == true
				end
				if record.chevron then
					record.chevron.Rotation = record.open and 180 or 0
				end
				for _, slot in ipairs(record.slots) do
					if slot.Parent then
						slot.Visible = record.tab == active_tab and record.open
					end
				end
			end
			fit(false)
		end,
	})

	root.Destroying:Connect(function()
		remember()
		modal.dismiss()
		if tooltip then
			tooltip.hide()
		end
		for index, entry in ipairs(Window.windows) do
			if entry == w then
				table.remove(Window.windows, index)
				break
			end
		end
		for index, entry in ipairs(Window.roots) do
			if entry == root then
				table.remove(Window.roots, index)
				break
			end
		end
		if nav.owner == w then
			nav.owner = nil
		end
		for _, conn in ipairs(links) do
			if conn then
				pcall(function()
					conn:Disconnect()
				end)
			end
		end
		for _, panel in ipairs(panels) do
			if panel.Parent then
				panel:Destroy()
			end
		end
	end)

	style.paint(function()
		body.BackgroundColor3 = values().background
		header.BackgroundColor3 = values().panel
		if strip then
			strip.BackgroundColor3 = values().raised
			strip_seam.BackgroundColor3 = values().line
		end
		if side then
			side.BackgroundColor3 = values().panel
			side_seam.BackgroundColor3 = values().line
		end
		backdrop_scrim.BackgroundColor3 = values().background:Lerp(Color3.new(0, 0, 0), 0.7)
		caption.TextColor3 = values().text
		mark.BackgroundColor3 = values().accent
		seam.BackgroundColor3 = values().line
		edge.Color = values().line
		fold_bar_h.BackgroundColor3 = values().muted
		fold_bar_v.BackgroundColor3 = values().muted
		close_a.BackgroundColor3 = values().muted
		close_b.BackgroundColor3 = values().muted
		paint_sound()
		scroll.ScrollBarImageColor3 = values().muted
		for _, pip in ipairs(pips) do
			pip.BackgroundColor3 = values().muted
		end
		for _, entry in ipairs(tabs) do
			paint_tab(entry)
		end
	end)

	if side_mode and not default_tab.chip then
		chip_for(default_tab)
		paint_tab(default_tab)
	end
	layout_chrome()
	fit(false)
	Window.windows[#Window.windows + 1] = w
	return w
end

S.window = Window
