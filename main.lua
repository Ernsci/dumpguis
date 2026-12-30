-- Xoura Wave Remote Spy v3 (hooks GET, GET_2, POST via BOTH hookfunction AND __namecall)
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local LP = Players.LocalPlayer
local PG = LP:WaitForChild("PlayerGui")

local logs = {}
local function addLog(line)
	logs[#logs + 1] = line
	print("[WAVE_SPY] " .. line)
	pcall(function()
		if type(makefolder) == "function" and type(isfolder) == "function" and not isfolder("XouraHub_AOTR") then
			makefolder("XouraHub_AOTR")
		end
		if type(writefile) == "function" then
			writefile("XouraHub_AOTR/wave_spy.txt", table.concat(logs, "\n"))
		end
	end)
end

local function fmt(v, depth)
	depth = depth or 0
	local t = typeof(v)
	if t == "Instance" then
		return "Inst(" .. v:GetFullName() .. ")"
	elseif t == "string" then
		return string.format("%q", v:sub(1, 80))
	elseif t == "table" and depth < 3 then
		local out, n = {}, 0
		for k, val in pairs(v) do
			n += 1
			if n > 12 then out[#out + 1] = "..." break end
			out[#out + 1] = tostring(k) .. "=" .. fmt(val, depth + 1)
		end
		return "{" .. table.concat(out, ", ") .. "}"
	end
	return tostring(v)
end

local function fmtArgs(...)
	local args = table.pack(...)
	local out = {}
	for i = 1, math.min(args.n, 10) do
		out[i] = fmt(args[i], 0)
	end
	return table.concat(out, ", ")
end

local NOISE = {
	Attacks = true, Hitboxes = true, ODM = true, Movement = true,
	Effects = true, Animations = true, Sound = true, Sounds = true,
	Camera = true, Ping = true, Sync = true,
}

local lastLogKey, lastLogT = "", 0
local function logRemote(kind, remote, argsStr, retStr)
	local key = kind .. "|" .. tostring(remote) .. "|" .. argsStr
	local now = os.clock()
	if key == lastLogKey and (now - lastLogT) < 0.05 then return end
	lastLogKey, lastLogT = key, now
	addLog(string.format("[%.1fs][%s] %s(%s)%s", now, kind, tostring(remote), argsStr, retStr and (" => " .. retStr) or ""))
end

-- 1. ALWAYS hook __namecall (catches colon calls on GET, GET_2, POST, and any other remote)
local ncOk = false
if type(hookmetamethod) == "function" and type(getnamecallmethod) == "function" then
	ncOk = pcall(function()
		local oldNc
		oldNc = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
			local m = getnamecallmethod()
			if (m == "InvokeServer" or m == "FireServer") and typeof(self) == "Instance" then
				local a1 = tostring(select(1, ...) or "")
				if not NOISE[a1] then
					local argsStr = fmtArgs(...)
					if m == "InvokeServer" then
						local res = table.pack(oldNc(self, ...))
						logRemote("NC:Invoke", self.Name, argsStr, fmtArgs(table.unpack(res, 1, res.n)))
						return table.unpack(res, 1, res.n)
					else
						logRemote("NC:Fire", self.Name, argsStr)
					end
				end
			end
			return oldNc(self, ...)
		end))
	end)
end

-- 2. ALSO hook InvokeServer / FireServer on GET, GET_2, POST via hookfunction (catches dot calls)
local hfCount = 0
if type(hookfunction) == "function" then
	pcall(function()
		local rems = RS.Assets.Remotes
		local getR = rems:FindFirstChild("GET") or rems:FindFirstChild("GET_2")
		local postR = rems:FindFirstChild("POST")
		if getR then
			local oldInv
			oldInv = hookfunction(getR.InvokeServer, newcclosure(function(self, ...)
				local a1 = tostring(select(1, ...) or "")
				if not NOISE[a1] then
					local argsStr = fmtArgs(...)
					local res = table.pack(oldInv(self, ...))
					logRemote("HF:Invoke", typeof(self) == "Instance" and self.Name or tostring(self), argsStr, fmtArgs(table.unpack(res, 1, res.n)))
					return table.unpack(res, 1, res.n)
				end
				return oldInv(self, ...)
			end))
			hfCount += 1
		end
		if postR then
			local oldFire
			oldFire = hookfunction(postR.FireServer, newcclosure(function(self, ...)
				local a1 = tostring(select(1, ...) or "")
				if not NOISE[a1] then
					logRemote("HF:Fire", typeof(self) == "Instance" and self.Name or tostring(self), fmtArgs(...))
				end
				return oldFire(self, ...)
			end))
			hfCount += 1
		end
	end)
end

-- 3. Check ALL GuiObject signals on Max_Use (including InputBegan / TouchTap / MouseButton1Up)
local function inspectAllSignals(label, obj)
	if not obj or type(getconnections) ~= "function" then return end
	local found = {}
	for _, sig in ipairs({ "Activated", "MouseButton1Click", "MouseButton1Down", "MouseButton1Up", "InputBegan", "InputEnded", "TouchTap" }) do
		pcall(function()
			local conns = getconnections(obj[sig])
			if #conns > 0 then
				found[#found + 1] = sig .. "=" .. #conns
			end
		end)
	end
	addLog("[SIGS] " .. label .. ": " .. (#found > 0 and table.concat(found, ", ") or "none"))
end

pcall(function()
	local iface = PG:FindFirstChild("Interface")
	if iface then
		local upg = iface:FindFirstChild("Upgrade")
		inspectAllSignals("Max_Use", upg and upg:FindFirstChild("Max_Use", true))
		local eq = iface:FindFirstChild("Equipment")
		inspectAllSignals("Eq_All", eq and eq:FindFirstChild("All", true))
		inspectAllSignals("Eq_Upgrade", eq and eq:FindFirstChild("Stat") and eq.Stat:FindFirstChild("Upgrade"))
	end
end)

addLog("[INIT] Wave Spy v3 ready (namecall=" .. tostring(ncOk) .. ", hookfn=" .. tostring(hfCount) .. "). Now click 1 HQ Upgrade, 1 Equipment Upgrade, 1 Market Buy, 1 Blessing Roll!")

-- Floating Copy UI
pcall(function()
	if PG:FindFirstChild("WaveRemoteSpy") then PG.WaveRemoteSpy:Destroy() end
	local sg = Instance.new("ScreenGui")
	sg.Name = "WaveRemoteSpy"
	sg.ResetOnSpawn = false
	sg.DisplayOrder = 999999
	sg.Parent = PG

	local btn = Instance.new("TextButton")
	btn.Size = UDim2.fromOffset(170, 38)
	btn.Position = UDim2.new(0.5, -85, 0, 12)
	btn.BackgroundColor3 = Color3.fromRGB(230, 184, 76)
	btn.TextColor3 = Color3.fromRGB(14, 14, 18)
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 13
	btn.Text = "Copy Wave Spy Log"
	btn.Parent = sg
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 8)

	btn.MouseButton1Click:Connect(function()
		local txt = table.concat(logs, "\n")
		if type(setclipboard) == "function" then
			setclipboard(txt)
			btn.Text = "Copied (" .. #logs .. " lines)!"
		else
			btn.Text = "Printed (" .. #logs .. ")"
		end
		task.delay(1.5, function()
			if btn and btn.Parent then btn.Text = "Copy Wave Spy Log" end
		end)
	end)
end)
