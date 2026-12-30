-- Xoura Wave Remote Spy v2 (captures dot-calls, namecalls, return values & button constants)
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local LP = Players.LocalPlayer
local PG = LP:WaitForChild("PlayerGui")

local logs = {}
local function addLog(line)
	logs[#logs + 1] = line
	print("[WAVE_SPY] " .. line)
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

local function logRemote(kind, remote, argsStr, retStr)
	addLog(string.format("[%.1fs][%s] %s(%s)%s", os.clock(), kind, tostring(remote), argsStr, retStr and (" => " .. retStr) or ""))
end

-- 1. List all remotes under ReplicatedStorage.Assets.Remotes
pcall(function()
	local rems = RS:FindFirstChild("Assets") and RS.Assets:FindFirstChild("Remotes")
	if rems then
		local names = {}
		for _, c in ipairs(rems:GetChildren()) do
			names[#names + 1] = c.Name .. "[" .. c.ClassName .. "]"
		end
		addLog("[REMOTES] " .. table.concat(names, ", "))
	end
end)

-- 2. Hook GET.InvokeServer and POST.FireServer directly via hookfunction
local hookedFn = false
if type(hookfunction) == "function" then
	pcall(function()
		local rems = RS.Assets.Remotes
		local getR = rems:FindFirstChild("GET")
		local postR = rems:FindFirstChild("POST")
		if getR then
			local oldInv
			oldInv = hookfunction(getR.InvokeServer, newcclosure(function(self, ...)
				local a1 = tostring(select(1, ...) or "")
				if not NOISE[a1] then
					local argsStr = fmtArgs(...)
					local res = table.pack(oldInv(self, ...))
					logRemote("GET:Invoke", self.Name, argsStr, fmtArgs(table.unpack(res, 1, res.n)))
					return table.unpack(res, 1, res.n)
				end
				return oldInv(self, ...)
			end))
			hookedFn = true
		end
		if postR then
			local oldFire
			oldFire = hookfunction(postR.FireServer, newcclosure(function(self, ...)
				local a1 = tostring(select(1, ...) or "")
				if not NOISE[a1] then
					logRemote("POST:Fire", self.Name, fmtArgs(...))
				end
				return oldFire(self, ...)
			end))
			hookedFn = true
		end
	end)
end

-- 3. Fallback __namecall hook if hookfunction missed
if not hookedFn and type(hookmetamethod) == "function" and type(getnamecallmethod) == "function" then
	pcall(function()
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

-- 4. Inspect button connections & constants for Upgrade / Equipment / Blessing
local function inspectBtn(label, btn)
	if not btn then addLog("[BTN] " .. label .. " = nil") return end
	if type(getconnections) ~= "function" then addLog("[BTN] " .. label .. " (no getconnections)") return end
	local info = {}
	for _, sig in ipairs({ "Activated", "MouseButton1Click", "MouseButton1Down" }) do
		pcall(function()
			local conns = getconnections(btn[sig])
			if #conns > 0 then
				info[#info + 1] = sig .. "=" .. #conns
				if type(getconstants) == "function" then
					for idx, c in ipairs(conns) do
						if c.Function then
							local ok, consts = pcall(getconstants, c.Function)
							if ok and type(consts) == "table" then
								local strs = {}
								for _, v in pairs(consts) do
									if type(v) == "string" and #v > 0 and #v < 40 then
										strs[#strs + 1] = v
									end
								end
								if #strs > 0 then
									addLog("[CONSTS] " .. label .. "." .. sig .. "#" .. idx .. ": " .. table.concat(strs, ", "))
								end
							end
						end
					end
				end
			end
		end)
	end
	addLog("[BTN] " .. label .. " conns: " .. (#info > 0 and table.concat(info, ", ") or "none"))
end

pcall(function()
	local iface = PG:FindFirstChild("Interface")
	if iface then
		local upg = iface:FindFirstChild("Upgrade")
		inspectBtn("Max_Use", upg and upg:FindFirstChild("Max_Use", true))
		local eq = iface:FindFirstChild("Equipment")
		inspectBtn("Eq_All", eq and eq:FindFirstChild("All", true))
		inspectBtn("Eq_Upgrade", eq and eq:FindFirstChild("Stat") and eq.Stat:FindFirstChild("Upgrade"))
		local bl = iface:FindFirstChild("Blessing")
		inspectBtn("Blessing_Roll", bl and bl:FindFirstChild("Roll", true))
	end
end)

addLog("[INIT] Wave Remote Spy active (hookfunction=" .. tostring(hookedFn) .. "). Click 1 HQ Upgrade, 1 Equipment Upgrade, 1 Market Buy, 1 Blessing Roll!")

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
