local S = ...

local env = S.env
local util = S.util
local style = S.style
local icons = S.icons
local tooltip = S.tooltip
local sounds = S.sounds
local function bold()
	return style.values.font_bold
end
local function font()
	return style.values.font
end
local function mono()
	return style.values.font_mono
end
local text = {}

local function values()
	return style.values
end

local function label(parent, title)
	return util.new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.new(1, -90, 0, 14),
		Font = font(),
		Text = string.upper(tostring(title or "")),
		TextColor3 = values().text,
		TextSize = util.size(10),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 3,
		Parent = parent,
	})
end

function text.section(win, title, icon, opts)
	if type(icon) == "table" then
		opts = icon
		icon = opts.icon
	end
	opts = type(opts) == "table" and opts or {}
	if icon == nil then
		icon = opts.icon
	end
	icon = type(icon) == "string" and icon ~= "" and icon or nil
	local card = win._design == "slate"
	local height = win._mobile and (card and 36 or 34) or (card and 30 or 26)
	local holder = win._slot(height, true)
	local record = win._new_section(opts.open == true, title, opts.id)
	local band = util.new("Frame", {
		BackgroundColor3 = values().raised,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 2,
		Parent = holder,
	})
	util.depth(band, 0.55)
	local tick = util.new("Frame", {
		BackgroundColor3 = values().accent,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(10, height / 2 - 6),
		Size = UDim2.fromOffset(2, 12),
		ZIndex = 3,
		Parent = band,
	})
	local top = util.new("Frame", {
		Name = "edge_top",
		BackgroundColor3 = card and values().accent or values().line,
		BackgroundTransparency = card and 0.78 or 0.35,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 0, 0, 0),
		Size = UDim2.new(1, 0, 0, 1),
		ZIndex = 3,
		Parent = band,
	})
	local caption = util.new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(20, 0),
		Size = UDim2.new(1, -44, 1, 0),
		Font = bold(),
		Text = string.upper(tostring(title or "Section")),
		TextColor3 = values().text,
		TextSize = util.size(9),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 3,
		Parent = band,
	})
	local emblem
	if type(icon) == "string" and icon ~= "" then
		emblem = icons.image(band, icon, 14, values().accent)
		if emblem then
			tick.Visible = false
			emblem.Position = UDim2.fromOffset(10, height / 2 - 7)
			emblem.ZIndex = 3
			caption.Position = UDim2.fromOffset(29, 0)
			caption.Size = UDim2.new(1, -53, 1, 0)
		end
	end
	local bottom = util.new("Frame", {
		Name = "edge_bottom",
		BackgroundColor3 = card and values().accent or values().line,
		BackgroundTransparency = card and 0.78 or 0.3,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 0, 1, -1),
		Size = UDim2.new(1, 0, 0, 1),
		ZIndex = 3,
		Parent = band,
	})
	local chevron = util.chevron(band, 8, values().muted)
	chevron.AnchorPoint = Vector2.new(0.5, 0.5)
	chevron.Position = UDim2.new(1, -14, 0.5, 0)
	chevron.ZIndex = 4
	chevron.Rotation = record.open and 180 or 0
	record.chevron = chevron

	local hit = util.new("TextButton", {
		BackgroundColor3 = values().hover,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Size = UDim2.fromScale(1, 1),
		Text = "",
		ZIndex = 7,
		Parent = band,
	})
	local hovered = false
	local function band_face(on)
		if on then
			return values().hover
		end
		if card then
			return values().raised:Lerp(values().accent, 0.16)
		end
		return values().raised
	end
	local function tint_band(on)
		hovered = on
		util.tween(band, 0.1, { BackgroundColor3 = band_face(on) })
	end
	hit.MouseEnter:Connect(function()
		tint_band(true)
	end)
	hit.MouseLeave:Connect(function()
		tint_band(false)
	end)
	hit.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			tint_band(true)
		end
	end)
	hit.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			tint_band(false)
		end
	end)

	local function set_open(state, animate)
		if state == nil then
			state = not record.open
		end
		win._toggle_section(record, state)
		if animate and sounds then
			win._play_sound(state and "open" or "close")
		end
		if animate then
			util.tween(chevron, 0.15, { Rotation = state and 180 or 0 })
		else
			chevron.Rotation = state and 180 or 0
		end
	end

	util.tap(hit, function()
		set_open(nil, true)
	end)

	style.paint(function()
		band.BackgroundColor3 = band_face(hovered)
		tick.BackgroundColor3 = values().accent
		caption.TextColor3 = values().text
		top.BackgroundColor3 = card and values().accent or values().line
		bottom.BackgroundColor3 = card and values().accent or values().line
		if emblem then
			icons.tint(emblem, values().accent)
		end
	end)

	win._nav_register(holder, {
		kind = "section",
		label = title,
		is_enabled = function()
			return true
		end,
		activate = function()
			set_open(nil, true)
		end,
	})

	win._focus_section(record)
	win._fit(true)

	return {
		Header = caption,
		Toggle = function(_, state)
			set_open(state, true)
		end,
		Open = function()
			set_open(true, true)
		end,
		Close = function()
			set_open(false, true)
		end,
		IsOpen = function()
			return record.open
		end,
	}
end

function text.label(win, body)
	local holder = win._slot(0)
	holder.AutomaticSize = Enum.AutomaticSize.Y
	util.new("UIPadding", {
		PaddingTop = UDim.new(0, 7),
		PaddingBottom = UDim.new(0, 7),
		PaddingLeft = UDim.new(0, 10),
		PaddingRight = UDim.new(0, 12),
		Parent = holder,
	})
	local caption = util.new("TextLabel", {
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		Font = font(),
		Text = tostring(body or ""),
		TextColor3 = values().muted,
		TextSize = util.size(9),
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 2,
		Parent = holder,
	})

	style.paint(function()
		caption.TextColor3 = values().muted
	end)

	win._fit(true)
	return caption
end

function text.separator(win)
	local holder = win._slot(9)
	local bar = util.new("Frame", {
		BackgroundColor3 = values().line,
		BackgroundTransparency = 0.5,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.new(1, 0, 0, 1),
		Parent = holder,
	})

	style.paint(function()
		bar.BackgroundColor3 = values().line
	end)

	win._fit(true)
	return bar
end

function text.textbox(win, title, default, callback, icon, opts)
	if type(icon) == "table" and opts == nil then
		opts = icon
		icon = opts.icon
	end
	opts = type(opts) == "table" and opts or {}
	local disabled = opts.disabled == true
	local placeholder = type(opts.placeholder) == "string" and opts.placeholder ~= "" and opts.placeholder or "Enter text"
	local numeric = opts.numericOnly == true or opts.numbersOnly == true
	local max_length = tonumber(opts.maxLength)
	if max_length then
		max_length = math.max(1, math.floor(max_length))
	end
	local submit = opts.submitOnEnter ~= false
	local clear_focus = opts.clearOnFocus == true
	local mobile = win._mobile
	local row = win._row(mobile and 58 or 34)
	row.ClipsDescendants = true
	local initial = default
	local name = label(row, title)
	local emblem
	if type(icon) == "string" and icon ~= "" then
		emblem = icons.image(row, icon, 14, values().muted)
		if emblem then
			icons.layer(emblem, 4)
			if mobile then
				emblem.AnchorPoint = Vector2.new(0, 0)
				emblem.Position = UDim2.fromOffset(10, 7)
			else
				emblem.AnchorPoint = Vector2.new(0, 0.5)
				emblem.Position = UDim2.new(0, 10, 0.5, 0)
			end
		end
	end
	if mobile then
		name.Position = UDim2.fromOffset(emblem and 28 or 10, 7)
		name.Size = UDim2.new(1, emblem and -46 or -20, 0, 14)
	else
		name.Position = UDim2.fromOffset(emblem and 28 or 10, 0)
		name.Size = UDim2.new(0.4, emblem and -34 or -16, 1, 0)
	end
	local box
	local focus_guard
	if mobile then
		box = util.new("TextBox", {
			Name = "textbox",
			BackgroundColor3 = values().raised,
			BorderSizePixel = 0,
			ClearTextOnFocus = clear_focus,
			Active = not disabled,
			TextEditable = not disabled,
			Font = mono(),
			PlaceholderColor3 = values().muted,
			PlaceholderText = placeholder,
			Position = UDim2.new(0, 10, 0, 27),
			Size = UDim2.new(1, -20, 0, 26),
			Text = tostring(default or ""),
			TextColor3 = values().text,
			TextSize = util.size(10),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 3,
			Parent = row,
		})
	else
		box = util.new("TextBox", {
			Name = "textbox",
			BackgroundColor3 = values().raised,
			BorderSizePixel = 0,
			ClearTextOnFocus = clear_focus,
			Active = not disabled,
			TextEditable = not disabled,
			Font = mono(),
			PlaceholderColor3 = values().muted,
			PlaceholderText = placeholder,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, 0),
			Size = UDim2.new(0.52, 0, 0, 21),
			Text = tostring(default or ""),
			TextColor3 = values().text,
			TextSize = util.size(10),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 3,
			Parent = row,
		})
	end
	if mobile or env.uis.TouchEnabled then
		focus_guard = util.new("TextButton", {
			Name = "focus_guard",
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Active = not disabled,
			Visible = not disabled,
			Selectable = false,
			AnchorPoint = box.AnchorPoint,
			Position = box.Position,
			Size = box.Size,
			Text = "",
			ZIndex = 4,
			Parent = row,
		})
		util.tap(focus_guard, function()
			if not disabled then
				box:CaptureFocus()
			end
		end)
	end

	util.corner(box)
	util.inset(box, 0.62)
	util.shadow(box, 8, 0.52)
	util.new("UIPadding", {
		PaddingLeft = UDim.new(0, 8),
		PaddingRight = UDim.new(0, 8),
		Parent = box,
	})
	local edge = util.stroke(box, values().line, 0.15)
	local stored
	local fixing = false

	box:GetPropertyChangedSignal("Text"):Connect(function()
		if fixing or disabled then
			return
		end
		local current = box.Text
		local next_text = current
		if numeric then
			next_text = string.gsub(next_text, "[^%d%.%-]", "")
			local dot = string.find(next_text, "%.", 1, false)
			if dot then
				next_text = string.sub(next_text, 1, dot) .. string.gsub(string.sub(next_text, dot + 1), "%.", "")
			end
			local minus = string.find(next_text, "-", 1, false)
			if minus then
				next_text = (minus == 1 and "-" or "") .. string.gsub(next_text, "%-", "")
			end
		end
		if max_length and #next_text > max_length then
			next_text = string.sub(next_text, 1, max_length)
		end
		if next_text ~= current then
			fixing = true
			box.Text = next_text
			fixing = false
		end
	end)
	if S.featurelist then
		box:GetPropertyChangedSignal("Text"):Connect(function()
			S.featurelist.touch_if(opts, false)
		end)
	end

	box.Focused:Connect(function()
		edge.Color = values().accent
		edge.Transparency = 0.2
		if focus_guard then
			focus_guard.Visible = false
		end
	end)
	box.FocusLost:Connect(function(enter_pressed)
		edge.Color = values().line
		edge.Transparency = 0.2
		if focus_guard then
			focus_guard.Visible = not disabled
		end
		if disabled then
			return
		end
		if enter_pressed and not submit then
			return
		end
		win._store(stored, box.Text)
		if callback then
			callback(box.Text)
		end
	end)

	win._link(env.uis.InputBegan, function(input)
		if not box:IsFocused() then
			return
		end
		local code = input.KeyCode
		local kind = input.UserInputType
		local keyboard_release = kind == Enum.UserInputType.Keyboard
			and (code == Enum.KeyCode.Escape or (submit and (code == Enum.KeyCode.Return or code == Enum.KeyCode.KeypadEnter)))
		local gamepad_release = string.match(kind.Name, "^Gamepad") and code == Enum.KeyCode.ButtonB
		if keyboard_release or gamepad_release then
			box:ReleaseFocus()
		end
	end)

	style.paint(function()
		box.BackgroundColor3 = values().raised
		box.TextColor3 = disabled and values().muted or values().text
		box.PlaceholderColor3 = values().muted
		edge.Color = box:IsFocused() and values().accent or values().line
		name.TextColor3 = disabled and values().muted or values().text
		if emblem then
			icons.tint(emblem, disabled and values().line or values().muted)
		end
	end)

	local function set_disabled(value)
		disabled = value == true
		box.TextEditable = not disabled
		box.Active = not disabled
		if focus_guard then
			focus_guard.Active = not disabled
			focus_guard.Visible = not disabled and not box:IsFocused()
		end
		if disabled and box:IsFocused() then
			box:ReleaseFocus()
		end
		box.TextColor3 = disabled and values().muted or values().text
		name.TextColor3 = disabled and values().muted or values().text
		if emblem then
			icons.tint(emblem, disabled and values().line or values().muted)
		end
		if S.featurelist then
			S.featurelist.touch_if(opts, false)
		end
		if win._nav_refresh then
			win._nav_refresh()
		end
	end

	stored = win._bind("text", title, {
		set = function(value)
			box.Text = tostring(value)
		end,
		apply = function(value)
			box.Text = tostring(value)
			if callback then
				local next = box.Text
				task.defer(function()
					callback(next)
				end)
			end
		end,
	})
	win._options(row, title, function()
		return {
			{ label = "Clear text", icon = "close", run = function()
				if disabled then
					return
				end
				box.Text = ""
				win._store(stored, "")
				if callback then
					callback("")
				end
			end },
			{ label = "Reset to default", icon = "arrow", run = function()
				if disabled then
					return
				end
				box.Text = tostring(initial or "")
				win._store(stored, box.Text)
				if callback then
					callback(box.Text)
				end
			end },
		}
	end)
	win._nav_register(row, {
		kind = "textbox",
		label = title,
		is_enabled = function()
			return not disabled
		end,
		activate = function()
			if not disabled then
				box:CaptureFocus()
			end
		end,
	})
	if tooltip and opts.tooltip then
		tooltip.attach(row, opts.tooltip)
	end
	win._fit(true)

	if S.featurelist then
		local binder = S.featurelist.attach(win, "textbox", title, opts, function()
			if disabled then
				return nil
			end
			local value = box.Text
			if value == "" then
				return nil
			end
			return value
		end)
		if binder then
			row.Destroying:Connect(binder.Remove)
		end
	end

	return {
		Set = function(_, value)
			box.Text = tostring(value)
		end,
		Get = function()
			return box.Text
		end,
		Focus = function()
			if not disabled then
				box:CaptureFocus()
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

S.text = text
