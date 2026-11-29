local S = ...

local env = S.env
local util = S.util
local style = S.style
local icons = S.icons
local modal = S.modal

local keybind_modal = {}
local active
local capture
local capture_state = 0
local captures = 0
local dismiss

local dim
local card
local pop
local edge
local rail
local title_label
local name_label
local key_box
local key_edge
local key_icon
local key_label
local prompt_label
local hint_label
local close_hit
local close_icon

local function values()
	return style.values
end

local function bold()
	return style.values.font_bold
end

local function font()
	return style.values.font
end

local function mono()
	return style.values.font_mono
end

local function paint()
	if not card or not card.Parent then
		return
	end
	card.BackgroundColor3 = values().panel
	edge.Color = values().line
	edge.Transparency = 0.05
	rail.BackgroundColor3 = values().accent
	title_label.TextColor3 = values().muted
	name_label.TextColor3 = values().text
	key_box.BackgroundColor3 = values().raised
	key_edge.Color = values().line
	key_edge.Transparency = 0.35
	key_label.TextColor3 = values().text
	prompt_label.TextColor3 = values().accent
	hint_label.TextColor3 = values().muted
	if key_icon then
		icons.tint(key_icon, values().muted)
	end
	if close_icon then
		icons.tint(close_icon, values().muted)
	end
end

local function ensure()
	if card and card.Parent then
		return
	end

	dim = util.new("TextButton", {
		Name = "bind_backdrop",
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Active = true,
		Size = UDim2.fromScale(1, 1),
		Text = "",
		Visible = false,
		ZIndex = 29,
		Parent = env.modal,
	})
	dim.Activated:Connect(function()
		if active then
			keybind_modal.cancel()
		end
	end)

	card = util.new("Frame", {
		Name = "bind_modal",
		Active = true,
		BackgroundColor3 = values().panel,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(320, 178),
		Visible = false,
		ZIndex = 30,
		Parent = env.modal,
	})
	util.corner(card, 0)
	util.depth(card, 0.75)
	edge = util.stroke(card, values().line, 0.05)
	util.shadow(card, 32, 0.18)
	pop = util.new("UIScale", { Parent = card })

	util.new("TextButton", {
		Name = "shield",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Active = true,
		Size = UDim2.fromScale(1, 1),
		Text = "",
		ZIndex = 30,
		Parent = card,
	})

	rail = util.new("Frame", {
		Name = "accent",
		BackgroundColor3 = values().accent,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 13),
		Size = UDim2.fromOffset(2, 20),
		ZIndex = 32,
		Parent = card,
	})

	title_label = util.new("TextLabel", {
		Name = "title",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(16, 0),
		Size = UDim2.new(1, -60, 0, 36),
		Font = bold(),
		Text = "BIND KEY",
		TextColor3 = values().muted,
		TextSize = util.size(9),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 32,
		Parent = card,
	})

	close_hit = util.new("TextButton", {
		Name = "close",
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -6, 0, 18),
		Size = UDim2.fromOffset(26, 26),
		Text = "",
		ZIndex = 34,
		Parent = card,
	})
	util.corner(close_hit, 0)
	util.hover(close_hit)
	close_icon = icons.image(close_hit, "close", 9, values().muted)
	if close_icon then
		close_icon.AnchorPoint = Vector2.new(0.5, 0.5)
		close_icon.Position = UDim2.fromScale(0.5, 0.5)
		icons.layer(close_icon, 35)
	end
	util.tap(close_hit, function()
		if active then
			keybind_modal.cancel()
		end
	end)

	util.new("Frame", {
		Name = "divider",
		BackgroundColor3 = values().line,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 0, 0, 35),
		Size = UDim2.new(1, 0, 0, 1),
		ZIndex = 32,
		Parent = card,
	})

	name_label = util.new("TextLabel", {
		Name = "toggle_name",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(16, 46),
		Size = UDim2.new(1, -32, 0, 16),
		Font = bold(),
		Text = "",
		TextColor3 = values().text,
		TextSize = util.size(10),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 32,
		Parent = card,
	})

	key_box = util.new("Frame", {
		Name = "current_key",
		BackgroundColor3 = values().raised,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(16, 68),
		Size = UDim2.new(1, -32, 0, 38),
		ZIndex = 31,
		Parent = card,
	})
	util.corner(key_box, 0)
	util.depth(key_box, 0.55)
	key_edge = util.stroke(key_box, values().line, 0.35)
	key_icon = icons.image(key_box, "key", 12, values().muted)
	if key_icon then
		key_icon.AnchorPoint = Vector2.new(0, 0.5)
		key_icon.Position = UDim2.new(0, 12, 0.5, 0)
		icons.layer(key_icon, 33)
	end
	key_label = util.new("TextLabel", {
		Name = "key",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(key_icon and 32 or 12, 0),
		Size = UDim2.new(1, key_icon and -44 or -24, 1, 0),
		Font = mono(),
		Text = "UNBOUND",
		TextColor3 = values().text,
		TextSize = util.size(11),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 33,
		Parent = key_box,
	})

	prompt_label = util.new("TextLabel", {
		Name = "prompt",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(16, 119),
		Size = UDim2.new(1, -32, 0, 14),
		Font = bold(),
		Text = "PRESS A KEY TO BIND",
		TextColor3 = values().accent,
		TextSize = util.size(10),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 32,
		Parent = card,
	})

	hint_label = util.new("TextLabel", {
		Name = "hint",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(16, 141),
		Size = UDim2.new(1, -32, 0, 12),
		Font = font(),
		Text = "ESC CANCEL",
		TextColor3 = values().muted,
		TextSize = util.size(8),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 32,
		Parent = card,
	})

	paint()
end

local function stop_capture()
	if capture then
		capture:Disconnect()
		capture = nil
	end
end

function keybind_modal.capturing()
	return active ~= nil or S.binding == true
end

function keybind_modal.hold()
	captures = captures + 1
	capture_state = capture_state + 1
	S.binding = true
end

function keybind_modal.release()
	if captures > 0 then
		captures = captures - 1
	end
	capture_state = capture_state + 1
	if captures > 0 then
		return
	end
	local state = capture_state
	task.defer(function()
		if capture_state == state and captures == 0 then
			S.binding = false
		end
	end)
end

local function hide()
	stop_capture()
	if dim then
		dim.Visible = false
	end
	if card then
		card.Visible = false
	end
	keybind_modal.release()
	if modal then
		modal.drop(dismiss)
	end
end

local function finish(key)
	if not active then
		return
	end
	local handler = active.on_bind
	active = nil
	hide()
	if type(handler) == "function" then
		pcall(handler, key)
	end
end

local function clear()
	if not active then
		return
	end
	local handler = active.on_clear
	active = nil
	hide()
	if type(handler) == "function" then
		pcall(handler)
	end
end

function keybind_modal.cancel()
	if not active then
		return
	end
	local handler = active.on_cancel
	active = nil
	hide()
	if type(handler) == "function" then
		pcall(handler)
	end
end

function keybind_modal.close()
	if not active then
		return
	end
	active = nil
	hide()
end

dismiss = function()
	keybind_modal.cancel()
end

function keybind_modal.is_open()
	return active ~= nil
end

function keybind_modal.is_owner(owner)
	return active ~= nil and active.owner == owner
end

function keybind_modal.open(props)
	props = type(props) == "table" and props or {}
	if active then
		keybind_modal.cancel()
	end
	ensure()

	local key = type(props.key) == "string" and props.key ~= "" and props.key or nil
	active = {
		owner = props.owner,
		on_bind = props.on_bind,
		on_clear = props.on_clear,
		on_cancel = props.on_cancel,
	}

	name_label.Text = string.upper(tostring(props.name or "Toggle"))
	key_label.Text = key and string.upper(util.input_label(key)) or "UNBOUND"
	prompt_label.Text = key and "PRESS A NEW KEY" or "PRESS A KEY TO BIND"
	hint_label.Text = key and "ESC CANCEL   BACKSPACE CLEAR" or "ESC CANCEL"

	local view = env.viewport()
	card.Size = UDim2.fromOffset(math.clamp(view.X - 28, 250, 332), 178)
	dim.Visible = true
	dim.BackgroundTransparency = 1
	util.tween(dim, 0.16, { BackgroundTransparency = 0.45 })
	card.Visible = true
	pop.Scale = 0.95
	util.tween(pop, 0.18, { Scale = 1 }, Enum.EasingStyle.Back)

	local focused = util.focused_text_box()
	if focused then
		pcall(function()
			focused:ReleaseFocus()
		end)
	end

	keybind_modal.hold()
	modal.claim(dismiss)
	stop_capture()
	capture = env.uis.InputBegan:Connect(function(input)
		if not active then
			return
		end
		if util.focused_text_box() then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.Keyboard then
			return
		end
		local id = util.input_id(input)
		if not id then
			return
		end
		if input.KeyCode == Enum.KeyCode.Escape then
			keybind_modal.cancel()
			return
		end
		if input.KeyCode == Enum.KeyCode.Backspace or input.KeyCode == Enum.KeyCode.Delete then
			clear()
			return
		end
		finish(id)
	end)
end

function keybind_modal.destroy()
	keybind_modal.close()
	stop_capture()
end

style.paint(paint)

S.keybind_modal = keybind_modal
