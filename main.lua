-- Xoura Hub — Wave 4-GUI Mirror Dumper (Step 1)
-- Run in Wave Defense:
-- 1. Walk up to Market, Equipment, Blessing, Upgrade (+ Injury) and open each one.
-- 2. Click 1 item/upgrade/roll inside each panel so we capture the exact remote!
-- 3. Tap "Copy Wave Dump" and paste it back.

local Players = game:GetService("Players")
local LP = Players.LocalPlayer
local PG = LP:WaitForChild("PlayerGui")

local TARGETS = { "Market", "Equipment", "Blessing", "Upgrade", "Injury" }
local SKIP_CLASS = {
	UICorner = true,
	UIStroke = true,
	UIPadding = true,
	UIListLayout = true,
	UIGridLayout = true,
	UIAspectRatioConstraint = true,
	UIGradient = true,
	UITextSizeConstraint = true,
}

local logs = {}
local dumpedPanels = {}

local function addLine(s)
	logs[#logs + 1] = s
	pcall(function()
		if type(makefolder) == "function" and type(isfolder) == "function" and not isfolder("XouraHub_AOTR") then
			makefolder("XouraHub_AOTR")
		end
		if type(writefile) == "function" then
			writefile("XouraHub_AOTR/wave_mirror_dump.txt", table.concat(logs, "\n"))
		end
	end)
end

local function fmtVal(v, d)
	d = d or 0
	local t = typeof(v)
	if t == "Instance" then
		return "Inst(" .. v:GetFullName() .. " [" .. v.ClassName .. "])"
	elseif t == "string" then
		return string.format("%q", v:sub(1, 80))
	elseif t == "table" and d < 2 then
		local p, c = {}, 0
		for k, val in pairs(v) do
			c += 1
			if c > 8 then p[#p + 1] = "..." break end
			p[#p + 1] = tostring(k) .. "=" .. fmtVal(val, d + 1)
		end
		return "{" .. table.concat(p, ", ") .. "}"
	end
	return tostring(v)
end

local function dumpTree(root, tag)
	addLine("=== PANEL DUMP: " .. tag .. " (" .. root:GetFullName() .. ") ===")
	local count = 0
	local function walk(obj, depth)
		if depth > 6 or count > 180 then return end
		if SKIP_CLASS[obj.ClassName] then return end
		count += 1
		local extra = ""
		if obj:IsA("GuiObject") then
			extra = extra .. " vis=" .. tostring(obj.Visible)
			if obj:IsA("TextLabel") or obj:IsA("TextButton") then
				local tx = tostring(obj.Text or ""):gsub("%s+", " "):sub(1, 50)
				if tx ~= "" then extra = extra .. " txt=" .. string.format("%q", tx) end
			end
			if depth <= 2 then
				local p = obj.Position
				extra = extra .. string.format(" pos=(%.2f,%d,%.2f,%d)", p.X.Scale, p.X.Offset, p.Y.Scale, p.Y.Offset)
			end
		elseif obj:IsA("UIScale") then
			extra = " scale=" .. tostring(obj.Scale)
		end
		addLine(string.rep("  ", depth) .. obj.Name .. " [" .. obj.ClassName .. "]" .. extra)
		for _, ch in ipairs(obj:GetChildren()) do
			walk(ch, depth + 1)
		end
	end
	walk(root, 0)
	addLine("=== END " .. tag .. " (" .. count .. " nodes) ===")
end

-- Watch each of the 5 Wave panels becoming Visible
task.spawn(function()
	local iface = PG:WaitForChild("Interface", 15)
	if not iface then
		addLine("[ERR] PlayerGui.Interface not found")
		return
	end
	for _, name in ipairs(TARGETS) do
		local panel = iface:FindFirstChild(name)
		if panel and panel:IsA("GuiObject") then
			panel:GetPropertyChangedSignal("Visible"):Connect(function()
				if panel.Visible and not dumpedPanels[name] then
					dumpedPanels[name] = true
					task.wait(0.35)
					dumpTree(panel, name .. "_OPEN")
				end
			end)
		end
	end
	addLine("[INIT] Watching Market, Equipment, Blessing, Upgrade, Injury. Open each & click 1 item!")
end)

-- Hook remotes so clicking buy / upgrade / roll logs the exact Remote + Args
if type(hookmetamethod) == "function" and type(getnamecallmethod) == "function" then
	local oldNc
	oldNc = hookmetamethod(game, "__namecall", function(self, ...)
		local m = getnamecallmethod()
		if (m == "FireServer" or m == "InvokeServer") and typeof(self) == "Instance" then
			local args = { ... }
			local a1 = tostring(args[1] or "")
			local noise = (a1 == "Attacks" or a1 == "Hitboxes" or a1 == "ODM" or a1 == "Movement" or a1 == "Effects" or a1 == "Spears")
			if not noise then
				local f = {}
				for i = 1, math.min(#args, 6) do f[i] = fmtVal(args[i], 0) end
				addLine(string.format("[%.1fs][REMOTE:%s] %s(%s)", os.clock(), m, self:GetFullName(), table.concat(f, ", ")))
			end
		end
		return oldNc(self, ...)
	end)
end

-- Floating Copy + Dump Now buttons
pcall(function() local o = PG:FindFirstChild("NpcGuiSpy") if o then o:Destroy() end end)
local gui = Instance.new("ScreenGui")
gui.Name = "NpcGuiSpy"
gui.ResetOnSpawn = false
gui.DisplayOrder = 999
gui.Parent = PG

local btnCopy = Instance.new("TextButton")
btnCopy.Size = UDim2.fromOffset(164, 34)
btnCopy.Position = UDim2.new(0, 14, 0, 90)
btnCopy.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
btnCopy.TextColor3 = Color3.fromRGB(245, 212, 122)
btnCopy.Font = Enum.Font.GothamBold
btnCopy.TextSize = 12
btnCopy.Text = "Copy Wave Dump (0)"
btnCopy.Parent = gui
Instance.new("UICorner", btnCopy).CornerRadius = UDim.new(0, 8)
local st = Instance.new("UIStroke", btnCopy)
st.Color = Color3.fromRGB(230, 184, 76)

local btnNow = Instance.new("TextButton")
btnNow.Size = UDim2.fromOffset(164, 30)
btnNow.Position = UDim2.new(0, 14, 0, 130)
btnNow.BackgroundColor3 = Color3.fromRGB(26, 28, 36)
btnNow.TextColor3 = Color3.fromRGB(220, 220, 230)
btnNow.Font = Enum.Font.GothamMedium
btnNow.TextSize = 11
btnNow.Text = "Force Dump All 5 Now"
btnNow.Parent = gui
Instance.new("UICorner", btnNow).CornerRadius = UDim.new(0, 8)

task.spawn(function()
	while gui.Parent do
		btnCopy.Text = "Copy Wave Dump (" .. #logs .. ")"
		task.wait(0.5)
	end
end)

btnNow.MouseButton1Click:Connect(function()
	local iface = PG:FindFirstChild("Interface")
	if not iface then return end
	for _, name in ipairs(TARGETS) do
		local panel = iface:FindFirstChild(name)
		if panel then dumpTree(panel, name .. "_FORCE") end
	end
	btnNow.Text = "Dumped! Now tap Copy"
end)

btnCopy.MouseButton1Click:Connect(function()
	local txt = table.concat(logs, "\n")
	if type(setclipboard) == "function" then
		setclipboard(txt)
		btnCopy.Text = "Copied " .. #logs .. " lines!"
	else
		print("=== WAVE DUMP ===\n" .. txt)
		btnCopy.Text = "Printed to F9!"
	end
end)
