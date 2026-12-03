-- GNOHub DigSpy | ใช้ได้ทุกแมพ
-- ดักข้อมูลตอนเดิน / กดปุ่ม E / เปิดหน้าจอ / โดนผลัก / คำสั่งที่ส่ง (อ่านอย่างเดียว ไม่ส่งคำสั่งใด ๆ ไม่ส่งข้อมูลออกนอกเครื่อง)
-- ถนนพระเครื่อง: ได้ข้อมูลขุดละเอียดเพิ่ม (กองดิน / สถานะพลั่ว)
-- วิธีใช้: ปิดสคริปต์หลัก -> รันไฟล์นี้ -> เล่นเองตามปกติตรงที่มีปัญหา
-- พอหยุดหรือเจอปัญหา กดปุ่ม "คัดลอกบันทึก" มุมจอ แล้ววางส่งให้ผม (ไฟล์สำรอง: GNOHub/digspy.txt)

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local P = Players.LocalPlayer
local env = getgenv()

if env.GNODigSpy and env.GNODigSpy.Stop then pcall(env.GNODigSpy.Stop) end
local conns: {RBXScriptConnection} = {}
local alive = true
local function keep(c: RBXScriptConnection?) if c then conns[#conns+1] = c end; return c end

-- ===== บันทึก =====
local MAX_LINES = 1200
local lines: {string} = {}
local t0 = os.clock()
local function stamp(): string return string.format("[%7.2f]", os.clock() - t0) end

local function ser(v: any, d: number?): string
	d = d or 0
	local t = typeof(v)
	if t == "string" then return string.format("%q", #v > 60 and v:sub(1, 60) or v) end
	if t == "number" then return string.format("%.3g", v) end
	if t == "boolean" or t == "nil" then return tostring(v) end
	if t == "Vector3" then return string.format("(%.1f,%.1f,%.1f)", v.X, v.Y, v.Z) end
	if t == "Instance" then return v.ClassName .. ":" .. v.Name end
	if t == "EnumItem" then return tostring(v) end
	if t == "table" then
		if (d :: number) >= 3 then return "{...}" end
		local out, n = {}, 0
		for k, x in pairs(v) do
			n += 1
			if n > 14 then out[#out+1] = "..."; break end
			out[#out+1] = tostring(k) .. "=" .. ser(x, (d :: number) + 1)
		end
		return "{" .. table.concat(out, ",") .. "}"
	end
	return "<" .. t .. ">"
end

local dirty = false
local function log(kind: string, ...)
	local parts = table.pack(...)
	local s = {}
	for i = 1, parts.n do s[#s+1] = ser(parts[i]) end
	lines[#lines+1] = stamp() .. " " .. kind .. (#s > 0 and (" " .. table.concat(s, " ")) or "")
	if #lines > MAX_LINES then table.remove(lines, 1) end
	dirty = true
end

local function flushFile()
	if not dirty or not writefile then return end
	dirty = false
	pcall(function()
		if makefolder and isfolder and not isfolder("GNOHub") then makefolder("GNOHub") end
		writefile("GNOHub/digspy.txt", table.concat(lines, "\n"))
	end)
end

-- ===== ตัวช่วย =====
local function myChar(): Model? return P.Character end
local function myRoot(): BasePart?
	local ch = P.Character
	local r = ch and ch:FindFirstChild("HumanoidRootPart")
	return (r and r:IsA("BasePart")) and r or nil
end
local function myHum(): Humanoid?
	local ch = P.Character
	return ch and ch:FindFirstChildOfClass("Humanoid") or nil
end
local function nearestOther(): (Player?, number)
	local r = myRoot()
	local best, bd = nil, math.huge
	if not r then return nil, bd end
	for _, pl in ipairs(Players:GetPlayers()) do
		if pl ~= P and pl.Character then
			local o = pl.Character:FindFirstChild("HumanoidRootPart")
			if o and o:IsA("BasePart") then
				local d = (o.Position - r.Position).Magnitude
				if d < bd then best, bd = pl, d end
			end
		end
	end
	return best, bd
end

-- ===== ข้อมูลเริ่มต้น =====
log("START", "placeId", game.PlaceId, "players", #Players:GetPlayers())
local folder = workspace:FindFirstChild("DigMounds")
log("MOUNDS_FOLDER", folder ~= nil, folder and #folder:GetChildren() or 0)
if folder then
	local first = folder:GetChildren()[1]
	if first then
		local attrs = {}
		for k, v in pairs(first:GetAttributes()) do attrs[tostring(k)] = v end
		log("MOUND_SAMPLE", first.Name, first.ClassName, attrs)
		for _, d in ipairs(first:GetDescendants()) do
			if d:IsA("ProximityPrompt") then
				log("PROMPT_SAMPLE", d.Name, "hold", d.HoldDuration, "range", d.MaxActivationDistance, "enabled", d.Enabled, "style", d.Style, "action", d.ActionText, "needLOS", d.RequiresLineOfSight)
			end
		end
	end
end

-- ===== ตัวละครเรา =====
local charConns: {RBXScriptConnection} = {}
local lastPos: Vector3? = nil
local lastT = 0
local touchSeen: {[string]: number} = {}

local function watchCharacter(ch: Model)
	for _, c in ipairs(charConns) do c:Disconnect() end
	table.clear(charConns)
	log("CHARACTER", ch.Name)
	local attrs = {}
	for k, v in pairs(ch:GetAttributes()) do attrs[tostring(k)] = v end
	log("CHAR_ATTRS", attrs)
	charConns[#charConns+1] = ch.AttributeChanged:Connect(function(name)
		local _, d = nearestOther()
		log("CHAR_ATTR", name, "=", ch:GetAttribute(name), "nearest", string.format("%.1f", d))
	end)
	local hum = ch:FindFirstChildOfClass("Humanoid")
	if hum then
		charConns[#charConns+1] = hum.StateChanged:Connect(function(old, new) log("HUM_STATE", old, "->", new) end)
		charConns[#charConns+1] = hum:GetPropertyChangedSignal("WalkSpeed"):Connect(function() log("WALKSPEED", hum.WalkSpeed) end)
		charConns[#charConns+1] = hum:GetPropertyChangedSignal("PlatformStand"):Connect(function() log("PLATFORMSTAND", hum.PlatformStand) end)
		charConns[#charConns+1] = hum:GetPropertyChangedSignal("Sit"):Connect(function() log("SIT", hum.Sit) end)
		charConns[#charConns+1] = hum.Died:Connect(function() log("DIED") end)
		charConns[#charConns+1] = hum.Seated:Connect(function(active, seat) log("SEATED", active, seat) end)
	end
	-- ใครมาชนเรา (Touched กับตัวละครผู้เล่นอื่น)
	for _, part in ipairs(ch:GetChildren()) do
		if part:IsA("BasePart") and (part.Name == "HumanoidRootPart" or part.Name == "Torso" or part.Name == "UpperTorso" or part.Name:find("Leg")) then
			charConns[#charConns+1] = part.Touched:Connect(function(hit)
				local model = hit:FindFirstAncestorOfClass("Model")
				local owner = model and Players:GetPlayerFromCharacter(model)
				if owner and owner ~= P then
					local now = os.clock()
					local key = owner.Name
					if now - (touchSeen[key] or 0) > 1 then
						touchSeen[key] = now
						log("BUMP", owner.Name, "my", part.Name, "their", hit.Name, "myCanCollide", part.CanCollide, "theirCanCollide", hit.CanCollide)
					end
				end
			end)
		end
	end
end
if P.Character then watchCharacter(P.Character) end
keep(P.CharacterAdded:Connect(function(ch) task.wait(.5); if alive then watchCharacter(ch) end end))

-- ===== กองดิน / prompt =====
local watchedPrompts: {[Instance]: boolean} = {}
local promptCount = 0
local function watchPrompt(pr: ProximityPrompt)
	if watchedPrompts[pr] or promptCount >= 4000 then return end
	watchedPrompts[pr] = true
	promptCount += 1
	local mound = pr:FindFirstAncestorWhichIsA("Model") or pr.Parent
	-- ไอดีที่อ่านง่าย: แอตทริบิวต์ Id ถ้ามี ไม่งั้นใช้ ชื่อของ/ข้อความปุ่ม (ใช้ได้ทุกแมพ)
	local id = (mound and mound:GetAttribute("Id")) or ((mound and mound.Name or "?") .. "/" .. tostring(pr.ActionText ~= "" and pr.ActionText or pr.Name))
	keep(pr.Triggered:Connect(function() log("PROMPT_TRIGGERED", id) end))
	keep(pr.PromptButtonHoldBegan:Connect(function() log("HOLD_BEGAN", id, "hold", pr.HoldDuration) end))
	keep(pr.PromptButtonHoldEnded:Connect(function()
		local _, d = nearestOther()
		log("HOLD_ENDED", id, "nearest", string.format("%.1f", d))
	end))
	keep(pr:GetPropertyChangedSignal("Enabled"):Connect(function() log("PROMPT_ENABLED", id, pr.Enabled) end))
end
-- ปุ่ม E ทั้งแมพ (ไม่ผูกกับแมพใดแมพหนึ่ง)
task.spawn(function()
	local n = 0
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("ProximityPrompt") then watchPrompt(d) end
		n += 1
		if n % 3000 == 0 then task.wait() end
	end
	log("PROMPTS_WATCHED", promptCount)
end)
keep(workspace.DescendantAdded:Connect(function(d) if d:IsA("ProximityPrompt") then watchPrompt(d) end end))
if folder then
	local lastCount = #folder:GetChildren()
	keep(folder.ChildAdded:Connect(function() log("MOUND_ADDED", #folder:GetChildren()) end))
	keep(folder.ChildRemoved:Connect(function() log("MOUND_REMOVED", #folder:GetChildren()) end))
	task.spawn(function()
		while alive do task.wait(15)
			local n = #folder:GetChildren()
			if n ~= lastCount then lastCount = n; log("MOUND_COUNT", n) end
		end
	end)
end

-- ===== หน้าจอขุด / กล่อง =====
local function watchGui(gui: Instance)
	if not gui:IsA("ScreenGui") or gui.Name:find("^GNO") then return end
	log("GUI_OPEN", gui.Name)
	keep(gui.DescendantAdded:Connect(function(d)
		if d.Name == "DigPanel" or d.Name == "DigChest" or d.Name == "DigReveal" or d.Name == "DigWarn" then
			log("GUI_ELEMENT", d.Name, d.ClassName)
		end
	end))
	keep(gui.AncestryChanged:Connect(function(_, parent) if not parent then log("GUI_CLOSED", gui.Name) end end))
end
local pg = P:WaitForChild("PlayerGui")
for _, g in ipairs(pg:GetChildren()) do watchGui(g) end
keep(pg.ChildAdded:Connect(watchGui))

-- ===== Push จากเซิร์ฟเวอร์ (ส่วนขุดเท่านั้น) =====
local Remotes = RS:FindFirstChild("ShopRemotes")
local lastDig: any = nil
if Remotes then
	local Push = Remotes:FindFirstChild("Push")
	if Push and Push:IsA("RemoteEvent") then
		keep(Push.OnClientEvent:Connect(function(kind, payload)
			if kind == "state" and type(payload) == "table" then
				local d = payload.Dig
				if type(d) == "table" then
					local snap = ser({Equip = d.Equip, Luck = d.Luck, Dur = d.Dur, Stats = d.Stats}, 1)
					if snap ~= lastDig then lastDig = snap; log("DIG_STATE", snap) end
				end
			elseif kind ~= "state" then
				log("PUSH", kind, payload)
			end
		end))
	end
end

-- ===== คำสั่งที่เกมส่งไปเซิร์ฟเวอร์ (เฉพาะที่เกี่ยวกับขุด/ที่ไม่รู้จัก) =====
local outSeen: {[string]: number} = {}
if hookmetamethod and getnamecallmethod then
	local old
	old = hookmetamethod(game, "__namecall", function(self, ...)
		if alive and not (checkcaller and checkcaller()) then
			local m = getnamecallmethod()
			if (m == "InvokeServer" or m == "FireServer") and typeof(self) == "Instance" and not Remotes then
				-- แมพอื่น: จดทุกรีโมต (รีโมตเดียวกันไม่เกิน 1 ครั้ง/วิ กันล้น)
				local key, now = self:GetFullName(), os.clock()
				if now - (outSeen[key] or 0) >= 1 then
					outSeen[key] = now
					local args = table.pack(...)
					task.defer(function()
						local parts = {}
						for i = 1, args.n do parts[#parts+1] = ser(args[i]) end
						log("SEND", key .. ":" .. m, table.concat(parts, ", "))
					end)
				end
			elseif (m == "InvokeServer" or m == "FireServer") and typeof(self) == "Instance" and Remotes and self.Parent == Remotes
				and self.Name ~= "Look" and self.Name ~= "Push" then
				local args = table.pack(...)
				local verb = args[1]
				if type(verb) == "string" and (verb:lower():find("dig") or verb:lower():find("shovel") or verb:lower():find("box") or verb:lower():find("chest")) or self.Name ~= "Act" then
					task.defer(function()
						local parts = {}
						for i = 1, args.n do parts[#parts+1] = ser(args[i]) end
						log("ACT", self.Name .. "." .. m, table.concat(parts, ", "))
					end)
				end
			end
		end
		return old(self, ...)
	end)
else
	log("NOTE", "executor ไม่รองรับ hookmetamethod: ไม่ดักคำสั่งที่ส่งไปเซิร์ฟเวอร์")
end

-- ===== ผู้เล่นอื่น =====
keep(Players.PlayerAdded:Connect(function(pl) log("PLAYER_JOIN", pl.Name) end))
keep(Players.PlayerRemoving:Connect(function(pl) log("PLAYER_LEAVE", pl.Name) end))

-- ===== สุ่มตัวอย่างตำแหน่งทุก 0.25 วิ =====
local inRange = false
local lastReport = 0
task.spawn(function()
	while alive do
		task.wait(.25)
		local r, h = myRoot(), myHum()
		if r and h then
			local now = os.clock()
			local pl, d = nearestOther()
			local near = d < 7
			if near ~= inRange then
				inRange = near
				log(near and "PLAYER_NEAR" or "PLAYER_FAR", pl and pl.Name or "?", string.format("%.1f", d))
			end
			if lastPos then
				local moved = (r.Position - lastPos).Magnitude
				local intended = h.MoveDirection.Magnitude > 0.1
				-- ถูกดัน/ลากทั้งที่เราไม่ได้เดิน
				if moved > 2.5 and not intended and now - lastT < 0.6 then
					log("PUSHED", string.format("moved %.1f", moved), "speed", string.format("%.1f", r.AssemblyLinearVelocity.Magnitude), "nearest", string.format("%.1f", d), pl and pl.Name or "?")
				end
			end
			lastPos, lastT = r.Position, now
			if now - lastReport > 5 then
				lastReport = now
				log("SAMPLE", "pos", r.Position, "walk", h.WalkSpeed, "state", h:GetState(), "nearest", string.format("%.1f", d),
					"digAttr", myChar() and myChar():GetAttribute("Digging"))
			end
		end
	end
end)

-- บันทึกลงไฟล์เป็นระยะ
task.spawn(function() while alive do task.wait(8); flushFile() end end)

-- ===== ปุ่มคัดลอก =====
local function getParent(): Instance
	local ok, h = pcall(function() return gethui and gethui() end)
	if ok and h then return h end
	return P:WaitForChild("PlayerGui")
end
local host = getParent()
for _, v in ipairs(host:GetChildren()) do if v.Name == "GNODigSpyUI" then v:Destroy() end end
local gui = Instance.new("ScreenGui")
gui.Name = "GNODigSpyUI"; gui.ResetOnSpawn = false; gui.DisplayOrder = 1000; gui.Parent = host
local btn = Instance.new("TextButton")
btn.Size = UDim2.fromOffset(150, 40)
btn.Position = UDim2.new(0, 10, 0.5, 40)
btn.BackgroundColor3 = Color3.fromRGB(124, 58, 237)
btn.TextColor3 = Color3.new(1, 1, 1)
btn.Font = Enum.Font.GothamBold
btn.TextSize = 14
btn.Text = "คัดลอกบันทึก (0)"
btn.AutoButtonColor = true
btn.Parent = gui
Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 10)

local function copyAll()
	flushFile()
	local text = table.concat(lines, "\n")
	local ok = false
	if setclipboard then ok = pcall(setclipboard, text) end
	btn.Text = ok and "คัดลอกแล้ว ✓" or "ดูคอนโซล F9"
	if not ok then print(text) end
	task.delay(1.5, function() if btn.Parent then btn.Text = "คัดลอกบันทึก (" .. #lines .. ")" end end)
end
btn.MouseButton1Click:Connect(copyAll)
task.spawn(function()
	while alive do
		task.wait(1)
		if btn.Parent and btn.Text:find("^คัดลอกบันทึก") then btn.Text = "คัดลอกบันทึก (" .. #lines .. ")" end
	end
end)

env.GNODigSpy = {
	Stop = function()
		alive = false
		for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
		for _, c in ipairs(charConns) do pcall(function() c:Disconnect() end) end
		if gui.Parent then gui:Destroy() end
	end,
	Copy = copyAll,
}
log("READY")
pcall(function()
	game:GetService("StarterGui"):SetCore("SendNotification", {Title = "DigSpy พร้อมแล้ว", Text = "ขุดเองตามปกติ แล้วกดปุ่มคัดลอกบันทึก", Duration = 8})
end)
print("[DigSpy] พร้อมแล้ว")
