-- Xoura Hub — NPC & GUI Spy Tool
-- Run this in AOTR (Wave or Lobby), walk up to each of the 4 NPCs and open their GUIs,
-- then click "Copy Spy Log" and paste the result.

local Players = game:GetService("Players")
local PPS = game:GetService("ProximityPromptService")
local HttpService = game:GetService("HttpService")
local LP = Players.LocalPlayer
local PG = LP:WaitForChild("PlayerGui")

local logs = {}
local lastNpcTime = 0

local function pushLog(tag, msg)
	local line = string.format("[%.1fs][%s] %s", os.clock(), tag, tostring(msg))
	logs[#logs + 1] = line
	print("[NPC_SPY] " .. line)
	pcall(function()
		if type(makefolder) == "function" and type(isfolder) == "function" and not isfolder("XouraHub_AOTR") then
			makefolder("XouraHub_AOTR")
		end
		if type(writefile) == "function" then
			writefile("XouraHub_AOTR/npc_gui_spy.txt", table.concat(logs, "\n"))
		end
	end)
end

local function fmtVal(v, depth)
	depth = depth or 0
	local t = typeof(v)
	if t == "Instance" then
		return "Inst(" .. v:GetFullName() .. " [" .. v.ClassName .. "])"
	elseif t == "string" then
		return string.format("%q", v:sub(1, 80))
	elseif t == "table" and depth < 2 then
		local parts = {}
		local c = 0
		for k, val in pairs(v) do
			c += 1
			if c > 8 then parts[#parts + 1] = "..." break end
			parts[#parts + 1] = tostring(k) .. "=" .. fmtVal(val, depth + 1)
		end
		return "{" .. table.concat(parts, ", ") .. "}"
	end
	return tostring(v)
end

-- 1. Watch ProximityPrompts (NPC interactions)
PPS.PromptTriggered:Connect(function(prompt, player)
	if player ~= LP then return end
	lastNpcTime = os.clock()
	local parentPos = ""
	pcall(function()
		local p = prompt.Parent
		if p and p:IsA("BasePart") then
			parentPos = string.format(" pos=(%.1f,%.1f,%.1f)", p.Position.X, p.Position.Y, p.Position.Z)
		elseif p and p:IsA("Attachment") then
			parentPos = string.format(" pos=(%.1f,%.1f,%.1f)", p.WorldPosition.X, p.WorldPosition.Y, p.WorldPosition.Z)
		end
	end)
	pushLog("PROMPT", prompt:GetFullName() .. " | action=" .. tostring(prompt.ActionText) .. " | obj=" .. tostring(prompt.ObjectText) .. parentPos)
end)

-- 2. Watch PlayerGui frames / ScreenGuis becoming Visible
local watched = {}
local function watchGuiObj(obj)
	if watched[obj] then return end
	if obj:IsA("ScreenGui") then
		if obj.Name:find("Xoura", 1, true) or obj.Name:find("Hirimi", 1, true) or obj.Name == "NpcGuiSpy" then
			return
		end
		watched[obj] = true
		obj:GetPropertyChangedSignal("Enabled"):Connect(function()
			if obj.Enabled then
				pushLog("GUI_ON", obj:GetFullName())
			end
		end)
	elseif obj:IsA("Frame") or obj:IsA("CanvasGroup") or obj:IsA("ImageLabel") then
		local sg = obj:FindFirstAncestorOfClass("ScreenGui")
		if sg and (sg.Name:find("Xoura", 1, true) or sg.Name:find("Hirimi", 1, true) or sg.Name == "NpcGuiSpy") then
			return
		end
		-- Only watch top-level / main frames (depth <= 4 under ScreenGui) to avoid spam
		local depth, p = 0, obj.Parent
		while p and p ~= PG do
			depth += 1
			p = p.Parent
		end
		if depth > 4 then return end
		watched[obj] = true
		obj:GetPropertyChangedSignal("Visible"):Connect(function()
			if obj.Visible then
				pushLog("FRAME_SHOW", obj:GetFullName())
			end
		end)
	end
end

for _, d in ipairs(PG:GetDescendants()) do
	watchGuiObj(d)
end
PG.DescendantAdded:Connect(watchGuiObj)

-- 3. Hook RemoteEvent / RemoteFunction calls (FireServer / InvokeServer)
if type(hookmetamethod) == "function" and type(getnamecallmethod) == "function" then
	local oldNc
	oldNc = hookmetamethod(game, "__namecall", function(self, ...)
		local method = getnamecallmethod()
		if (method == "FireServer" or method == "InvokeServer") and typeof(self) == "Instance" then
			local args = { ... }
			local a1 = tostring(args[1] or "")
			-- Ignore high-frequency combat/movement spam; capture UI/NPC/Shop/Upgrade/Dialogue remotes
			local isNoise = (a1 == "Attacks" or a1 == "Hitboxes" or a1 == "ODM" or a1 == "Movement" or a1 == "Effects")
			if not isNoise or (os.clock() - lastNpcTime <= 4) then
				local formatted = {}
				for i = 1, math.min(#args, 6) do
					formatted[i] = fmtVal(args[i], 0)
				end
				pushLog("REMOTE:" .. method, self:GetFullName() .. "(" .. table.concat(formatted, ", ") .. ")")
			end
		end
		return oldNc(self, ...)
	end)
	pushLog("INIT", "hookmetamethod active! Walk up to each NPC and open its GUI.")
else
	pushLog("INIT", "hookmetamethod unavailable on this executor (still logging Prompts + GUIs).")
end

-- 4. Small floating Copy / Clear button
pcall(function()
	local old = PG:FindFirstChild("NpcGuiSpy")
	if old then old:Destroy() end
end)

local gui = Instance.new("ScreenGui")
gui.Name = "NpcGuiSpy"
gui.ResetOnSpawn = false
gui.Parent = PG

local btn = Instance.new("TextButton")
btn.Size = UDim2.fromOffset(148, 34)
btn.Position = UDim2.new(0, 14, 0, 90)
btn.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
btn.TextColor3 = Color3.fromRGB(245, 212, 122)
btn.Font = Enum.Font.GothamBold
btn.TextSize = 12
btn.Text = "Copy NPC Spy Log (0)"
btn.Parent = gui
Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 8)
local st = Instance.new("UIStroke", btn)
st.Color = Color3.fromRGB(230, 184, 76)
st.Thickness = 1

task.spawn(function()
	while gui.Parent do
		btn.Text = "Copy NPC Spy Log (" .. tostring(#logs) .. ")"
		task.wait(0.5)
	end
end)

btn.MouseButton1Click:Connect(function()
	local txt = table.concat(logs, "\n")
	if type(setclipboard) == "function" then
		setclipboard(txt)
		btn.Text = "Copied " .. tostring(#logs) .. " lines!"
	else
		print("=== NPC SPY LOG ===\n" .. txt)
		btn.Text = "Printed to F9!"
	end
end)
