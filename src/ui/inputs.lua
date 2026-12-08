local S = ...

local env = S.env
local util = S.util
local style = S.style
local icons = S.icons
local tooltip = S.tooltip
local sounds = S.sounds
local keybind_modal = S.keybind_modal
local function bold()
	return style.values.font_bold
end
local function font()
	return style.values.font
end
local function mono()
	return style.values.font_mono
end
local inputs = {}

local function capturing()
	return S.binding == true or (keybind_modal ~= nil and keybind_modal.capturing())
end

local function capture_on()
	if keybind_modal then
		keybind_modal.hold()
	else
		S.binding = true
	end
end

local function capture_off()
	if keybind_modal then
		keybind_modal.release()
	else
		S.binding = false
	end
end

local function values()
	return style.values
end

local function label(parent, text, y, height)
	return util.new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(10, y or 0),
		Size = UDim2.new(1, -90, 0, height or 14),
		Font = font(),
		Text = string.upper(tostring(text or "")),
		TextColor3 = values().text,
		TextSize = util.size(10),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 3,
		Parent = parent,
	})
end

local function row_emblem(parent, icon, size, color, y)
	if type(icon) ~= "string" or icon == "" then
		return nil
	end
	local emblem = icons.image(parent, icon, size or 14, color or values().muted)
	if not emblem then
		return nil
	end
	if y then
		emblem.AnchorPoint = Vector2.new(0, 0)
		emblem.Position = UDim2.fromOffset(10, y)
	else
		emblem.AnchorPoint = Vector2.new(0, 0.5)
		emblem.Position = UDim2.new(0, 10, 0.5, 0)
	end
	icons.layer(emblem, 4)
	return emblem
end

function inputs.button(win, text, callback, icon, opts)
	if type(icon) == "table" and opts == nil then
		opts = icon
		icon = opts.icon
	end
	opts = type(opts) == "table" and opts or {}
	local disabled = opts.disabled == true
	local variant = tostring(opts.variant or opts.style or "primary"):lower()
	local danger = variant == "danger" or variant == "destructive"
	local primary = not danger and variant ~= "secondary" and variant ~= "surface"
	local confirm = type(opts.confirm) == "string" and opts.confirm ~= "" and opts.confirm
		or (opts.confirm == true and "Click again to confirm" or nil)
	local function danger_ink()
		return values().bad:Lerp(Color3.new(1, 1, 1), 0.35)
	end
	local front = disabled and values().muted
		or (primary and values().accent)
		or (danger and danger_ink())
		or values().text
	local mobile = win._mobile
	local holder = win._slot(mobile and 46 or 32)
	local btn = util.new("TextButton", {
		Name = "button",
		BackgroundColor3 = values().raised,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Active = not disabled,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -16, 0, mobile and 36 or 24),
		Font = bold(),
		Text = string.upper(tostring(text or "Button")),
		TextColor3 = front,
		TextSize = util.size(mobile and 10 or 9),
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = holder,
	})
	util.corner(btn)
	util.depth(btn, 0.8)
	util.shadow(btn, 11, 0.42)
	local edge = util.stroke(btn, values().line, 0.25)
	local held = false
	local function paint_edge()
		if disabled then
			edge.Color = values().line
			edge.Transparency = 0.25
			return
		end
		local tone = primary and values().accent or danger and values().bad
		edge.Color = tone or values().line
		edge.Transparency = tone and (held and 0.12 or 0.35) or 0.25
	end
	local emblem
	if type(icon) == "string" and icon ~= "" then
		emblem = icons.image(btn, icon, 14, front)
		if emblem then
			emblem.AnchorPoint = Vector2.new(0, 0.5)
			emblem.Position = UDim2.new(0, 10, 0.5, 0)
			icons.layer(emblem, 4)
		end
	end
	local pop = util.new("UIScale", { Parent = btn })
	local armed = false
	local arm_token = 0

	local function ink()
		if disabled then
			return values().muted
		end
		if held then
			if primary then
				return style.on(values().accent)
			end
			if danger then
				return style.on(values().bad)
			end
			return values().text
		end
		if primary then
			return values().accent
		end
		if danger then
			return danger_ink()
		end
		return values().text
	end

	local function face()
		if disabled then
			return values().raised
		end
		if held then
			if primary then
				return values().accent
			end
			if danger then
				return values().bad
			end
			return values().hover
		end
		return values().raised
	end

	local function paint()
		btn.BackgroundColor3 = face()
		btn.TextColor3 = ink()
		if emblem then
			icons.tint(emblem, ink())
		end
	end

	local function run()
		if disabled then
			return
		end
		if confirm and not armed then
			if sounds then
				win._play_sound("warning")
			end
			armed = true
			arm_token = arm_token + 1
			local mine = arm_token
			btn.Text = string.upper(confirm)
			task.delay(3, function()
				if btn.Parent and armed and arm_token == mine then
					armed = false
					btn.Text = string.upper(tostring(text or "Button"))
				end
			end)
			return
		end
		armed = false
		arm_token = arm_token + 1
		btn.Text = string.upper(tostring(text or "Button"))
		if sounds then
			win._play_sound("click")
		end
		if callback then
			callback()
		end
	end

	if tooltip and opts.tooltip then
		tooltip.attach(btn, opts.tooltip)
	end

	btn.MouseEnter:Connect(function()
		if disabled then
			return
		end
		held = true
		util.tween(btn, 0.12, { BackgroundColor3 = face(), TextColor3 = ink() })
		if emblem then
			icons.tint(emblem, ink())
		end
		paint_edge()
	end)
	btn.MouseLeave:Connect(function()
		held = false
		util.tween(btn, 0.15, { BackgroundColor3 = face(), TextColor3 = ink() })
		if emblem then
			icons.tint(emblem, ink())
		end
		paint_edge()
	end)
	util.tap(btn, run)
	btn.MouseButton1Down:Connect(function()
		if disabled then
			return
		end
		util.tween(pop, 0.08, { Scale = 0.97 }, Enum.EasingStyle.Quad)
	end)
	btn.MouseButton1Up:Connect(function()
		if disabled then
			return
		end
		util.tween(pop, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
	end)

	local function set_disabled(value)
		disabled = value == true
		btn.Active = not disabled
		if disabled then
			held = false
			armed = false
			btn.Text = string.upper(tostring(text or "Button"))
			util.tween(pop, 0.1, { Scale = 1 })
		end
		if btn:GetAttribute("SpectrumDisabled") ~= disabled then
			btn:SetAttribute("SpectrumDisabled", disabled)
		end
		paint()
		paint_edge()
		if win._nav_refresh then
			win._nav_refresh()
		end
	end

	btn:SetAttribute("SpectrumDisabled", disabled)
	btn:GetAttributeChangedSignal("SpectrumDisabled"):Connect(function()
		set_disabled(btn:GetAttribute("SpectrumDisabled") == true)
	end)
	paint_edge()
	style.paint(paint)
	style.paint(paint_edge)

	win._options(holder, text, function()
		return {
			{ label = "Run action", icon = "arrow", accent = true, run = run },
		}
	end)

	win._nav_register(holder, {
		kind = "button",
		label = text,
		is_enabled = function()
			return not disabled
		end,
		activate = run,
	})

	win._fit(true)
	return btn
end

function inputs.toggle(win, text, a, b, opts)
	local mobile = win._mobile
	local listeners = {}
	local state, changed
	if type(a) == "function" then
		changed = a
		state = false
	else
		state = a == true
		changed = b
	end
	if type(opts) == "string" then
		opts = { style = opts }
	elseif type(opts) ~= "table" then
		opts = {}
	end
	local kind = tostring(opts.style or "switch"):lower()
	local checkbox = kind == "checkbox" or kind == "check"
	local disabled = opts.disabled == true
	local pc = not mobile and not env.uis.TouchEnabled
	local row = win._row()
	local initial = state
	local heading = label(row, text, 0)
	local emblem = row_emblem(row, opts.icon, 14, values().muted)
	local inset = checkbox and 44 or 64
	if emblem then
		inset = inset + 18
		heading.Position = UDim2.fromOffset(28, 0)
	end
	heading.Size = UDim2.new(1, -inset, 1, 0)

	local hit = util.new("TextButton", {
		BackgroundColor3 = values().hover,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Active = not disabled,
		Size = UDim2.fromScale(1, 1),
		Text = "",
		ZIndex = 1,
		Parent = row,
	})
	if not win._card then
		util.hover(hit)
	end

	local bound_key
	local bind_listening = false
	local bind_id
	local bind_held = {}
	local badge
	local badge_edge

	local function sync_bind()
		if not badge then
			return
		end
		local active = bind_listening or bound_key ~= nil
		badge.Visible = active
		heading.Size = UDim2.new(1, -(inset + (active and 42 or 0)), 1, 0)
		badge.BackgroundColor3 = values().raised
		badge.BackgroundTransparency = 0.15
		if bind_listening then
			badge.Text = "..."
			badge.TextColor3 = values().accent
			badge_edge.Color = values().accent
			badge_edge.Transparency = 0.1
		elseif bound_key then
			badge.Text = util.input_label(bound_key)
			badge.TextColor3 = disabled and values().muted or values().text
			badge_edge.Color = values().line
			badge_edge.Transparency = 0.35
		end
	end

	if pc then
		badge = util.new("TextLabel", {
			Name = "toggle_key",
			BackgroundColor3 = values().raised,
			BackgroundTransparency = 0.15,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, checkbox and -31 or -45, 0.5, 0),
			Size = UDim2.fromOffset(40, mobile and 18 or 15),
			Font = mono(),
			Text = "",
			TextColor3 = values().text,
			TextSize = util.size(mobile and 9 or 8),
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextXAlignment = Enum.TextXAlignment.Center,
			Visible = false,
			ZIndex = 3,
			Parent = row,
		})
		util.corner(badge, 0)
		util.depth(badge, 0.55)
		badge_edge = util.stroke(badge, values().line, 0.35)
		sync_bind()
	end

	local pop
	local sync
	if checkbox then
		local size = mobile and 18 or 15
		local box = util.new("Frame", {
			Name = "checkbox",
			BackgroundColor3 = values().raised,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, 0),
			Size = UDim2.fromOffset(size, size),
			ZIndex = 3,
			Parent = row,
		})
		util.corner(box, 0)
		util.depth(box, 0.55)
		util.shadow(box, 5, 0.55)
		local edge = util.stroke(box, values().line, 0.15)
		pop = util.new("UIScale", { Parent = box })
		local check = util.new("Frame", {
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 4,
			Parent = box,
		})
		local short = util.new("Frame", {
			BackgroundColor3 = values().ink,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.34, 0.6),
			Rotation = 45,
			Size = UDim2.new(0, size * 0.3, 0, math.max(1, size * 0.11)),
			ZIndex = 5,
			Parent = check,
		})
		local long = util.new("Frame", {
			BackgroundColor3 = values().ink,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.59, 0.51),
			Rotation = -45,
			Size = UDim2.new(0, size * 0.52, 0, math.max(1, size * 0.11)),
			ZIndex = 5,
			Parent = check,
		})

		sync = function()
			check.Visible = state
			local accent = disabled and values().muted or values().accent
			local tint = state and accent or values().raised
			util.tween(box, 0.12, { BackgroundColor3 = tint })
			edge.Color = state and accent or values().line
			edge.Transparency = state and 1 or 0.15
			local ink = state and (disabled and values().ink or style.on(values().accent)) or values().ink
			short.BackgroundColor3 = ink
			long.BackgroundColor3 = ink
		end
	else
		local width = mobile and 34 or 30
		local height = mobile and 16 or 14
		local thumb_size = height - 2
		local track = util.new("Frame", {
			Name = "switch_track",
			BackgroundColor3 = state and values().accent or values().raised,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, 0),
			Size = UDim2.fromOffset(width, height),
			ZIndex = 3,
			Parent = row,
		})
		util.corner(track, 0)
		util.inset(track, 0.65)
		util.shadow(track, 5, 0.58)
		local edge = util.stroke(track, state and values().accent or values().line, 0.25)
		local thumb = util.new("Frame", {
			Name = "switch_thumb",
			BackgroundColor3 = state and values().ink or values().muted,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, state and (width - thumb_size - 2) or 2, 0.5, 0),
			Size = UDim2.fromOffset(thumb_size, thumb_size),
			ZIndex = 4,
			Parent = track,
		})
		util.corner(thumb, 0)
		util.depth(thumb, 0.7)
		util.shadow(thumb, 4, 0.5)
		pop = util.new("UIScale", { Parent = track })

		sync = function()
			local x = state and (width - thumb_size - 2) or 2
			local accent = disabled and values().muted or values().accent
			util.tween(thumb, 0.16, {
				Position = UDim2.new(0, x, 0.5, 0),
				BackgroundColor3 = state and (disabled and values().muted or values().ink) or values().muted,
			}, Enum.EasingStyle.Quart)
			util.tween(track, 0.14, { BackgroundColor3 = state and accent or values().raised })
			edge.Color = state and accent or values().line
			edge.Transparency = 0.25
		end
	end

	local key
	local function set(value, fire)
		if disabled and fire then
			return
		end
		state = value == true
		sync()
		pop.Scale = 0.9
		util.tween(pop, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
		if fire then
			win._store(key, state)
			if changed then
				changed(state)
			end
			if sounds then
				win._play_sound(state and "toggle_on" or "toggle_off")
			end
		end
		for _, listener in ipairs(listeners) do
			pcall(listener, state)
		end
		if S.featurelist then
			S.featurelist.touch_if(opts, true)
		end
	end

	util.tap(hit, function()
		if disabled then
			return
		end
		set(not state, true)
	end)

	local function set_disabled(value)
		disabled = value == true
		hit.Active = not disabled
		if disabled and bind_listening then
			if keybind_modal and keybind_modal.is_owner(row) then
				keybind_modal.close()
			end
			bind_listening = false
			bind_held = {}
		end
		heading.TextColor3 = disabled and values().muted or values().text
		if emblem then
			icons.tint(emblem, disabled and values().line or values().muted)
		end
		sync()
		sync_bind()
		if S.featurelist then
			S.featurelist.touch_if(opts, true)
		end
		if win._nav_refresh then
			win._nav_refresh()
		end
	end

	style.paint(function()
		row.BackgroundColor3 = values().hover
		hit.BackgroundColor3 = values().hover
		heading.TextColor3 = disabled and values().muted or values().text
		if emblem then
			icons.tint(emblem, disabled and values().line or values().muted)
		end
		sync()
		sync_bind()
	end)

	sync()
	key = win._bind("toggle", text, {
		save = opts.save,
		set = function(value)
			set(value, false)
		end,
		apply = function(value)
			set(value, false)
			if changed then
				local next = state
				task.defer(function()
					if changed then
						changed(next)
					end
				end)
			end
		end,
	})
	if pc then
		bind_id = win._bind("bind", text, {
			save = opts.save,
			set = function(value)
				bound_key = type(value) == "string" and value ~= "" and value or nil
				sync_bind()
			end,
			reset = function()
				if keybind_modal and keybind_modal.is_owner(row) then
					keybind_modal.close()
				end
				bound_key = nil
				bind_listening = false
				bind_held = {}
				sync_bind()
			end,
		})
	end

	local function cancel_bind(silent)
		if not bind_listening then
			return
		end
		if keybind_modal and keybind_modal.is_owner(row) then
			keybind_modal.close()
		end
		bind_listening = false
		bind_held = {}
		sync_bind()
		if not silent and sounds then
			win._play_sound("close")
		end
	end

	local function begin_bind()
		if not pc or disabled then
			return
		end
		if bind_listening then
			cancel_bind()
			return
		end
		if not keybind_modal or capturing() then
			return
		end
		bind_listening = true
		bind_held = {}
		sync_bind()
		if sounds then
			win._play_sound("open")
		end
		if keybind_modal then
			keybind_modal.open({
				owner = row,
				name = text,
				key = bound_key,
				on_bind = function(key)
					bound_key = key
					bind_listening = false
					bind_held = {}
					bind_held[key] = true
					sync_bind()
					if bind_id then
						win._store(bind_id, key)
					end
					if sounds then
						win._play_sound("toggle_on")
					end
				end,
				on_clear = function()
					bound_key = nil
					bind_listening = false
					bind_held = {}
					sync_bind()
					if bind_id then
						win._store(bind_id, nil)
					end
					if sounds then
						win._play_sound("click")
					end
				end,
				on_cancel = function()
					bind_listening = false
					bind_held = {}
					sync_bind()
					if sounds then
						win._play_sound("close")
					end
				end,
			})
		end
	end

	local function clear_bind()
		if not pc or disabled then
			return
		end
		if keybind_modal and keybind_modal.is_owner(row) then
			keybind_modal.close()
		end
		bound_key = nil
		bind_listening = false
		bind_held = {}
		sync_bind()
		if bind_id then
			win._store(bind_id, nil)
		end
		if sounds then
			win._play_sound("click")
		end
	end

	win._options(row, text, function()
		local actions = {
			{ label = state and "Turn off" or "Turn on", icon = "sliders", accent = true, run = function() set(not state, true) end },
			{ label = "Reset to default", icon = "arrow", run = function() set(initial, true) end },
		}
		if pc and not disabled then
			local bind_label = "Bind key"
			if bind_listening then
				bind_label = "Cancel binding"
			elseif bound_key then
				bind_label = "Change key (" .. util.input_label(bound_key) .. ")"
			end
			actions[#actions + 1] = {
				label = bind_label,
				icon = "key",
				accent = not bind_listening and bound_key == nil,
				run = begin_bind,
			}
			if bound_key and not bind_listening then
				actions[#actions + 1] = { label = "Clear key", icon = "close", run = clear_bind }
			end
		end
		return actions
	end)

	if pc then
		local bind_input = win._link(env.uis.InputBegan, function(input)
			if disabled or capturing() or S.splash_open or util.focused_text_box() then
				return
			end
			local id = util.input_id(input)
			if not id or id ~= bound_key or bind_held[id] then
				return
			end
			bind_held[id] = true
			set(not state, true)
		end)
		local bind_release = win._link(env.uis.InputEnded, function(input)
			local id = util.input_id(input)
			if id then
				bind_held[id] = nil
			end
		end)
		local bind_visibility
		if win.Gui then
			bind_visibility = win._link(win.Gui:GetPropertyChangedSignal("Visible"), function()
				if bind_listening and not win.Gui.Visible then
					cancel_bind(true)
				end
			end)
		end
		row.Destroying:Connect(function()
			if keybind_modal and keybind_modal.is_owner(row) then
				keybind_modal.close()
			end
			bind_listening = false
			bind_held = {}
			if bind_input then
				bind_input:Disconnect()
			end
			if bind_release then
				bind_release:Disconnect()
			end
			if bind_visibility then
				bind_visibility:Disconnect()
			end
		end)
	end
	win._nav_register(row, {
		kind = "toggle",
		label = text,
		is_enabled = function()
			return not disabled
		end,
		activate = function()
			set(not state, true)
		end,
		adjust = function(direction)
			set(direction > 0, true)
		end,
	})
	if tooltip and opts.tooltip then
		tooltip.attach(row, opts.tooltip)
	end
	win._fit(true)

	if S.featurelist then
		local binder = S.featurelist.attach(win, "toggle", text, opts, function()
			if disabled then
				return nil
			end
			return state or nil
		end, true)
		if binder then
			row.Destroying:Connect(binder.Remove)
		end
	end

	return {
		Set = function(_, value, save)
			set(value, save == true)
		end,
		Get = function()
			return state
		end,
		Toggle = function()
			set(not state, true)
		end,
		OnChanged = function(_, fn)
			if type(fn) ~= "function" then
				return function() end
			end
			listeners[#listeners + 1] = fn
			return function()
				for index, entry in ipairs(listeners) do
					if entry == fn then
						table.remove(listeners, index)
						break
					end
				end
			end
		end,
		SetDisabled = function(_, value)
			set_disabled(value)
		end,
		GetDisabled = function()
			return disabled
		end,
		Gui = row,
	}
end

function inputs.slider(win, text, min, max, default, callback, step, icon, opts)
	opts = type(opts) == "table" and opts or {}
	local disabled = opts.disabled == true
	local mobile = win._mobile
	local compact = opts.compact == true
	local suffix = type(opts.suffix) == "string" and opts.suffix or ""
	local show_max = opts.showMax == true or opts.hideMax == false
	local row = win._row(compact and (mobile and 40 or 34) or (mobile and 46 or 40))
	local low = tonumber(min) or 0
	local high = tonumber(max) or 100
	if high <= low then
		high = low + 1
	end
	local notch = tonumber(step) or 1
	if notch <= 0 then
		notch = 1
	end
	local initial = math.clamp(tonumber(default) or low, low, high)
	local value = initial
	local feature_value = ""
	local precision = tonumber(opts.decimals)
	local decimals = math.clamp(
		math.floor(precision ~= nil and precision or (notch >= 1 and 0 or (notch >= 0.1 and 1 or 2))),
		0,
		3
	)
	local label_y = compact and 3 or (mobile and 7 or 5)
	local track_y = compact and (mobile and 24 or 22) or (mobile and 31 or 27)

	local emblem = row_emblem(row, icon, 14, values().muted, label_y)
	local name = label(row, text, label_y, 14)
	if emblem then
		name.Position = UDim2.fromOffset(28, label_y)
		name.Size = UDim2.new(1, -120, 0, 14)
	else
		name.Size = UDim2.new(1, -100, 0, 14)
	end

	local readout = util.new("TextLabel", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, compact and 2 or (mobile and 6 or 4)),
		Size = UDim2.fromOffset(88, 14),
		Font = mono(),
		Text = "",
		TextColor3 = values().muted,
		TextSize = util.size(9),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 3,
		Parent = row,
	})

	local track = util.new("Frame", {
		BackgroundColor3 = values().raised,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 10, 0, track_y),
		Size = UDim2.new(1, -20, 0, mobile and 4 or 3),
		ZIndex = 3,
		Parent = row,
	})
	util.corner(track, 0)
	util.inset(track, 0.68)
	util.shadow(track, 4, 0.62)

	local fill = util.new("Frame", {
		BackgroundColor3 = values().accent,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(0, 1),
		ZIndex = 4,
		Parent = track,
	})
	util.corner(fill, 0)

	local thumb = util.new("Frame", {
		BackgroundColor3 = values().accent,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.fromOffset(5, mobile and 15 or 12),
		ZIndex = 5,
		Parent = track,
	})
	util.corner(thumb, 0)
	util.depth(thumb, 0.7)
	util.shadow(thumb, 5, 0.46)

	local hit = util.new("TextButton", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Active = not disabled,
		Position = UDim2.new(0, 4, 0, math.max(0, track_y - 10)),
		Size = UDim2.new(1, -8, 0, 22),
		Text = "",
		ZIndex = 2,
		Parent = row,
	})

	local dragging = false
	local pending
	local key
	local function paint_value(fire)
		local alpha = (value - low) / (high - low)
		fill.Size = UDim2.fromScale(alpha, 1)
		thumb.Position = UDim2.new(alpha, 0, 0.5, 0)
		local shown = string.format("%." .. decimals .. "f", value) .. suffix
		if show_max then
			shown = shown .. " / " .. string.format("%." .. decimals .. "f", high) .. suffix
		end
		readout.Text = shown
		feature_value = string.format("%." .. decimals .. "f", value)
		readout.TextColor3 = disabled and values().muted or (dragging and values().accent or values().muted)
		if S.featurelist then
			S.featurelist.touch_if(opts, false)
		end
		if fire then
			win._store(key, value)
			if callback then
				callback(value)
			end
		end
	end

	local function apply(next, fire)
		value = math.clamp(tonumber(next) or value, low, high)
		paint_value(fire)
	end

	local function snap(x)
		local alpha = math.clamp((x - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X), 0, 1)
		local raw = low + (high - low) * alpha
		local stepped = math.floor((raw - low) / notch + 0.5) * notch + low
		return math.clamp(math.floor(stepped * 1000 + 0.5) / 1000, low, high)
	end

	local function start_drag(x)
		if sounds then
			win._play_sound("slider")
		end
		dragging = true
		win._scroll.ScrollingEnabled = false
		thumb.Size = UDim2.fromOffset(6, mobile and 16 or 13)
		value = snap(x)
		paint_value(true)
	end

	hit.InputBegan:Connect(function(input)
		if disabled then
			return
		end
		local kind = input.UserInputType
		if kind == Enum.UserInputType.Touch then
			pending = input.Position
		elseif kind == Enum.UserInputType.MouseButton1 then
			start_drag(input.Position.X)
		end
	end)

	win._link(env.uis.InputChanged, function(input)
		if disabled then
			return
		end
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseMovement or kind == Enum.UserInputType.Touch then
			if pending then
				local delta = input.Position - pending
				local dx = math.abs(delta.X)
				local dy = math.abs(delta.Y)
				if dx >= 8 and dx > dy * 1.35 then
					local origin = pending
					pending = nil
					start_drag(origin.X)
				elseif dy >= 8 then
					pending = nil
					return
				end
			end
			if dragging then
				value = snap(input.Position.X)
				paint_value(true)
			end
		end
	end)

	win._link(env.uis.InputEnded, function(input)
		local kind = input.UserInputType
		if kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch then
			return
		end
		if pending then
			local origin = pending
			pending = nil
			if not disabled then
				if sounds then
					win._play_sound("slider")
				end
				value = snap(origin.X)
				paint_value(true)
			end
			return
		end
		if dragging then
			dragging = false
			win._scroll.ScrollingEnabled = true
			thumb.Size = UDim2.fromOffset(5, mobile and 15 or 12)
			paint_value(false)
		end
	end)

	style.paint(function()
		track.BackgroundColor3 = values().raised
		fill.BackgroundColor3 = disabled and values().muted or values().accent
		thumb.BackgroundColor3 = disabled and values().muted or values().accent
		name.TextColor3 = disabled and values().muted or values().text
		readout.TextColor3 = disabled and values().muted or (dragging and values().accent or values().muted)
		if emblem then
			icons.tint(emblem, disabled and values().line or values().muted)
		end
	end)

	local function set_disabled(value)
		disabled = value == true
		hit.Active = not disabled
		if disabled then
			pending = nil
		end
		if disabled and dragging then
			dragging = false
			win._scroll.ScrollingEnabled = true
			thumb.Size = UDim2.fromOffset(5, mobile and 15 or 12)
		end
		fill.BackgroundColor3 = disabled and values().muted or values().accent
		thumb.BackgroundColor3 = disabled and values().muted or values().accent
		name.TextColor3 = disabled and values().muted or values().text
		if emblem then
			icons.tint(emblem, disabled and values().line or values().muted)
		end
		paint_value(false)
		if win._nav_refresh then
			win._nav_refresh()
		end
	end

	paint_value(false)
	key = win._bind("slider", text, {
		set = function(value)
			apply(value, false)
		end,
		apply = function(value)
			apply(value, false)
			if callback then
				local next = value
				task.defer(function()
					callback(next)
				end)
			end
		end,
	})
	win._options(row, text, function()
		return { -- you can change this if you want
			{ label = "Reset to default", icon = "arrow", run = function()
				if not disabled then
					apply(initial, true)
				end
			end },
			{ label = "Set minimum", run = function()
				if not disabled then
					apply(low, true)
				end
			end },
			{ label = "Set maximum", run = function()
				if not disabled then
					apply(high, true)
				end
			end },
		}
	end)
	win._nav_register(row, {
		kind = "slider",
		label = text,
		is_enabled = function()
			return not disabled
		end,
		adjust = function(direction)
			if not disabled then
				apply(math.clamp(value + direction * notch, low, high), true)
			end
		end,
	})
	if tooltip and opts.tooltip then
		tooltip.attach(row, opts.tooltip)
	end
	win._fit(true)

	if S.featurelist then
		local binder = S.featurelist.attach(win, "slider", text, opts, function()
			if disabled then
				return nil
			end
			return feature_value
		end)
		if binder then
			row.Destroying:Connect(binder.Remove)
		end
	end

	return {
		Set = function(_, next)
			apply(next, false)
		end,
		Get = function()
			return value
		end,
		SetDisabled = function(_, value)
			set_disabled(value)
		end,
		GetDisabled = function()
			return disabled
		end,
		Gui = row,
	}
end

function inputs.keybind(win, text, default, callback, icon, opts)
	if type(icon) == "table" and opts == nil then
		opts = icon
		icon = opts.icon
	end
	opts = type(opts) == "table" and opts or {}
	local on_change = type(opts.onChange) == "function" and opts.onChange or nil
	local on_press = type(opts.onPress) == "function" and opts.onPress or nil
	local on_release = type(opts.onRelease) == "function" and opts.onRelease or nil
	local mirror_toggle = type(opts.syncToggle) == "table" and opts.syncToggle or nil
	local mode = tostring(opts.mode or (on_release and "hold" or "toggle")):lower()
	if mode ~= "hold" and mode ~= "toggle" then
		mode = "hold"
	end
	local action = on_press ~= nil or on_release ~= nil or mirror_toggle ~= nil or opts.mode ~= nil
	local empty_text = type(opts.emptyText) == "string" and opts.emptyText ~= "" and opts.emptyText or "None"
	local disabled = opts.disabled == true
	local allow_mouse = opts.allowMouse ~= false
	local allow_gamepad = opts.allowGamepad ~= false
	local allow_hidden = opts.allowHidden == true
	local clear_on_delete = opts.clearOnDelete ~= false
	local mobile = win._mobile
	local row = win._row(mobile and 40 or 34)
	row.ClipsDescendants = true
	local initial = default
	local reset_key = opts.resetKey ~= nil and opts.resetKey or initial
	local emblem = row_emblem(row, icon, 14, values().muted)
	local caption = label(row, text, 0)
	if emblem then
		caption.Position = UDim2.fromOffset(28, 0)
		caption.Size = UDim2.new(1, -136, 1, 0)
	else
		caption.Size = UDim2.new(1, -128, 1, 0)
	end

	local pill = util.new("TextButton", {
		BackgroundColor3 = values().raised,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Active = not disabled,
		ClipsDescendants = true,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(mobile and 96 or 84, mobile and 28 or 21),
		Font = mono(),
		Text = default or empty_text,
		TextColor3 = values().muted,
		TextSize = util.size(9),
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextWrapped = false,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 3,
		Parent = row,
	})
	util.corner(pill, 0)
	util.depth(pill, 0.55)
	util.shadow(pill, 6, 0.48)
	local edge = util.stroke(pill, values().line, 0.35)
	util.hover(pill)

	local key = default
	local listening = false
	local held = {}
	local stored
	local active = false
	local toggled = false
	local combo = opts.combo == true
	local capture = {}
	local ordered = {}
	local bind_visibility

	local function display(value)
		if value == nil or value == "" then
			return empty_text
		end
		local label = util.input_label(value)
		if #label > 14 then
			label = string.sub(label, 1, 12) .. "..."
		end
		return label
	end

	local function sync()
		local fill = values().raised
		local tone = key and values().text or values().muted
		local border = values().line
		local border_alpha = 0.35
		if disabled then
			tone = values().muted
		elseif listening then
			tone = values().accent
			border = values().accent
			border_alpha = 0.2
		elseif active then
			tone = style.on(values().accent)
			fill = values().accent
			border = values().accent
			border_alpha = 1
		end
		if listening then
			if combo and #ordered > 0 then
				local parts = {}
				for _, id in ipairs(ordered) do
					parts[#parts + 1] = util.input_label(id)
				end
				pill.Text = table.concat(parts, "+")
			else
				pill.Text = "..."
			end
		else
			pill.Text = display(key)
		end
		pill.TextColor3 = tone
		pill.BackgroundColor3 = fill
		edge.Color = border
		edge.Transparency = border_alpha
		if S.featurelist then
			S.featurelist.touch_if(opts, false)
		end
	end

	local function release_action()
		if not active then
			return
		end
		active = false
		sync()
		if on_release then
			pcall(on_release)
		end
	end

	local function release_held()
		local was_held = next(held) ~= nil
		held = {}
		release_action()
		if was_held and key and callback then
			callback(key, false)
		end
	end

	local function press_action()
		if not action then
			return
		end
		if mode == "toggle" then
			toggled = not toggled
			active = toggled
			sync()
			if mirror_toggle then
				pcall(function()
					if type(mirror_toggle.Toggle) == "function" then
						mirror_toggle:Toggle()
					else
						mirror_toggle:Set(toggled)
					end
				end)
			end
			if on_press then
				pcall(on_press, toggled)
			end
		else
			active = true
			sync()
			if on_press then
				pcall(on_press, true)
			end
		end
	end

	local function mirror_state()
		if not mirror_toggle then
			return
		end
		local ok, value = pcall(function()
			return mirror_toggle:Get()
		end)
		if ok and type(value) == "boolean" and value ~= toggled then
			toggled = value
			if mode == "toggle" then
				active = value
				sync()
			end
		end
	end

	if mirror_toggle and type(mirror_toggle.OnChanged) == "function" then
		local stop = mirror_toggle:OnChanged(function(value)
			toggled = value == true
			if mode == "toggle" then
				active = toggled
				sync()
			end
		end)
		if type(stop) == "function" then
			row.Destroying:Connect(stop)
		end
	end

	local function toggle_capture()
		if disabled or not win.Gui.Visible then
			return
		end
		if not listening and capturing() then
			return
		end
		listening = not listening
		if sounds then
			win._play_sound(listening and "open" or "close")
		end
		if listening then
			capture_on()
		else
			capture_off()
		end
		capture = {}
		ordered = {}
		sync()
	end

	util.tap(pill, toggle_capture)

	row.Destroying:Connect(function()
		if bind_visibility then
			bind_visibility:Disconnect()
		end
		if listening then
			listening = false
			capture_off()
		end
		release_held()
	end)

	local function cancel_capture()
		local was_listening = listening
		listening = false
		capture = {}
		ordered = {}
		if was_listening then
			capture_off()
		end
		sync()
	end

	if win.Gui then
		bind_visibility = win._link(win.Gui:GetPropertyChangedSignal("Visible"), function()
			if listening and not win.Gui.Visible then
				cancel_capture()
			end
		end)
	end

	local function clear_key()
		key = nil
		toggled = false
		release_action()
		cancel_capture()
		win._store(stored, key)
		if on_change then
			on_change(nil)
		end
		if callback then
			callback(nil, false)
		end
	end

	win._link(env.uis.InputBegan, function(input, processed)
		if disabled then
			return
		end
		local id = util.input_id(input)
		if listening then
			if util.focused_text_box() then
				return
			end
			if S.splash_open or not win.Gui.Visible then
				cancel_capture()
				return
			end
			if not id then
				return
			end
			local kind_name = input.UserInputType.Name
			local is_keyboard = input.UserInputType == Enum.UserInputType.Keyboard
			if is_keyboard and input.KeyCode == Enum.KeyCode.Escape then
				cancel_capture()
				return
			end
			if is_keyboard and clear_on_delete and (input.KeyCode == Enum.KeyCode.Backspace or input.KeyCode == Enum.KeyCode.Delete) then
				clear_key()
				return
			end
			local is_mouse = string.match(kind_name, "^MouseButton%d+$") ~= nil
			local is_gamepad = string.match(kind_name, "^Gamepad%d+$") ~= nil
			if (is_mouse and not allow_mouse) or (is_gamepad and not allow_gamepad) then
				return
			end
			if combo then
				if not table.find(capture, id) then
					table.insert(capture, id)
				end
				if not table.find(ordered, id) then
					table.insert(ordered, id)
				end
				sync()
				return
			end
			key = id
			cancel_capture()
			win._store(stored, key)
			held[id] = true
			if on_change then
				on_change(key)
			end
			if callback then
				callback(key, true)
			end
			return
		end
		if capturing() then
			return
		end
		-- allowHidden keeps activation live while the window is closed and capture above stays gated had alittle problem with this for RandomAssistV1.2
		if processed or util.focused_text_box() or S.splash_open or (not win.Gui.Visible and not allow_hidden) then
			return
		end
		if key and id == key and not held[id] then
			held[id] = true
			mirror_state()
			press_action()
			if callback then
				callback(key, true)
			end
		end
	end)

	win._link(env.uis.InputEnded, function(input)
		if disabled then
			return
		end
		local id = util.input_id(input)
		if listening and combo and id then
			for index, entry in ipairs(capture) do
				if entry == id then
					table.remove(capture, index)
					break
				end
			end
			if #capture == 0 then
				if #ordered == 0 then
					sync()
					return
				end
				key = table.concat(ordered, "+")
				cancel_capture()
				win._store(stored, key)
				if on_change then
					on_change(key)
				end
				if callback then
					callback(key, true)
				end
				return
			end
			sync()
			return
		end
		if id and id == key and held[id] then
			held[id] = nil
			release_action()
			if callback then
				callback(key, false)
			end
		end
	end)

	style.paint(function()
		caption.TextColor3 = disabled and values().muted or values().text
		if emblem then
			icons.tint(emblem, disabled and values().line or values().muted)
		end
		sync()
	end)

	if tooltip and opts.tooltip then
		tooltip.attach(row, opts.tooltip)
	end

	local function set_disabled(value)
		disabled = value == true
		pill.Active = not disabled
		if disabled then
			if listening then
				listening = false
				capture_off()
			end
			release_held()
		end
		sync()
		if win._nav_refresh then
			win._nav_refresh()
		end
	end

	sync()
	stored = win._bind("key", text, {
		set = function(value)
			if key == value then
				return
			end
			key = value
			sync()
			if on_change then
				on_change(key)
			end
		end,
	})
	win._options(row, text, function()
		return {
			{ label = "Clear key", icon = "close", run = function()
				if disabled then
					return
				end
				key = nil
				toggled = false
				release_action()
				sync()
				win._store(stored, key)
				if on_change then
					on_change(nil)
				end
				if callback then
					callback(key, false)
				end
			end },
			{ label = "Reset to default", icon = "arrow", run = function()
				if disabled then
					return
				end
				key = reset_key
				sync()
				win._store(stored, key)
				if on_change then
					on_change(reset_key)
				end
			end },
		}
	end)
	win._nav_register(row, {
		kind = "keybind",
		label = text,
		is_enabled = function()
			return not disabled
		end,
		activate = toggle_capture,
	})
	win._fit(true)

	if S.featurelist then
		local binder = S.featurelist.attach(win, "keybind", text, opts, function()
			if disabled then
				return nil
			end
			return key
		end)
		if binder then
			row.Destroying:Connect(binder.Remove)
		end
	end

	return {
		Set = function(_, next)
			if key == next then
				return
			end
			key = next
			sync()
			win._store(stored, key)
			if on_change then
				on_change(key)
			end
		end,
		Get = function()
			return key
		end,
		SetDisabled = function(_, value)
			set_disabled(value)
		end,
		GetDisabled = function()
			return disabled
		end,
		Gui = row,
	}
end

S.inputs = inputs
