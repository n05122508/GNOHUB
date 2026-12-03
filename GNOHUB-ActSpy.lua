-- GNOHub ActSpy | ใช้ได้ทุกแมพ
-- สคริปต์อ่านอย่างเดียว: จดคำสั่งที่เกมส่งไปเซิร์ฟเวอร์ตอนคุณกดเอง (ทุกรีโมตในเกม)
-- ไม่แก้ไขหรือบล็อกคำสั่งใด ๆ ไม่ส่งข้อมูลออกนอกเครื่อง • กดปุ่ม "คัดลอก ActSpy" มุมจอ (ไฟล์สำรอง: GNOHub/actspy.txt)
-- วิธีใช้: ปิดสคริปต์ออโต้ก่อน -> รันสคริปต์นี้ -> กดทำสิ่งที่อยากรู้ในเกมด้วยมือ 1-2 ครั้ง -> กดคัดลอกแล้วส่งมา
local env = getgenv()
if env.GNOActSpy and env.GNOActSpy.Stop then pcall(env.GNOActSpy.Stop) end
env.GNOActSpyOn = false
task.wait(.1)
if not (hookmetamethod and getnamecallmethod) then
	warn("[ActSpy] executor นี้ไม่รองรับ hookmetamethod")
	pcall(function()
		game:GetService("StarterGui"):SetCore("SendNotification", {Title = "ActSpy", Text = "executor ไม่รองรับ hookmetamethod", Duration = 6})
	end)
	return
end
env.GNOActSpyOn = true
local token = {}
env.GNOActSpyToken = token
local function on() return env.GNOActSpyOn and env.GNOActSpyToken == token end

local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local P = Players.LocalPlayer
-- เฉพาะถนนพระเครื่อง: ข้ามคำสั่งร้านที่สคริปต์หลักรู้จักแล้ว (แมพอื่นจดทุกคำสั่ง)
local SHOP = RS:FindFirstChild("ShopRemotes")
local KNOWN = {}
for _, v in ipairs({"self","machine","dismiss","haggle","buy","buyPost","pass","handBack","toShelf","listLive","toSafe",
	"collectScanner","loadScanner","showPut","showTake","setOpen","hire","hello","fromSafe","upgrade","buyUp",
	"digBuy","digEquip","digRepair"}) do KNOWN[v] = true end

local MAX = 1500
local log = {}
local function ser(v: any, d: number): string
	local t = typeof(v)
	if t == "string" then return string.format("%q", #v > 80 and v:sub(1, 80) or v) end
	if t == "number" or t == "boolean" or t == "nil" then return tostring(v) end
	if t == "Vector3" then return string.format("(%.1f,%.1f,%.1f)", v.X, v.Y, v.Z) end
	if t == "CFrame" then return string.format("CF(%.1f,%.1f,%.1f)", v.X, v.Y, v.Z) end
	if t == "Instance" then return "<" .. v.ClassName .. " " .. v:GetFullName() .. ">" end
	if t == "EnumItem" then return tostring(v) end
	if t == "table" then
		if d >= 4 then return "{...}" end
		local parts, n = {}, 0
		for k, x in pairs(v) do
			n += 1
			if n > 20 then parts[#parts+1] = "..."; break end
			parts[#parts+1] = tostring(k) .. "=" .. ser(x, d + 1)
		end
		return "{" .. table.concat(parts, ", ") .. "}"
	end
	return "<" .. t .. ">"
end

local header = string.format("===== GNOHub ActSpy • placeId %s =====", tostring(game.PlaceId))
pcall(function()
	local info = game:GetService("MarketplaceService"):GetProductInfo(game.PlaceId)
	if type(info) == "table" and info.Name then header = string.format("===== GNOHub ActSpy • %s (placeId %s) =====", info.Name, tostring(game.PlaceId)) end
end)
local dirty = false
local function text() return header .. "\n" .. table.concat(log, "\n") end
local function flush()
	if not dirty then return end
	dirty = false
	if writefile then pcall(function()
		if makefolder and isfolder and not isfolder("GNOHub") then makefolder("GNOHub") end
		writefile("GNOHub/actspy.txt", text())
	end) end
end

-- กันข้อความล้น: คำสั่งเดิมค่าเดิมซ้ำภายใน 3 วิ = นับรวม, รีโมตเดียวกันจดไม่เกิน 4 ครั้ง/วิ
local lastSig, lastAt, repeats, perSec = {}, {}, {}, {}
local lastNotify = 0
local function record(remote: Instance, method: string, args: any)
	if not on() then return end
	local verb = args[1]
	if SHOP and remote.Parent == SHOP then
		if remote.Name == "Look" or remote.Name == "Push" then return end
		if remote.Name == "Act" and type(verb) == "string" and KNOWN[verb] then return end
	end
	local parts = {}
	for i = 1, args.n do parts[#parts+1] = ser(args[i], 0) end
	local path = remote:GetFullName()
	local sig = path .. "|" .. method .. "|" .. table.concat(parts, ", ")
	local now = os.clock()
	if lastSig[path] == sig and now - (lastAt[path] or 0) < 3 then
		repeats[path] = (repeats[path] or 0) + 1
		lastAt[path] = now
		return
	end
	local sec = math.floor(now)
	local ps = perSec[path]
	if ps and ps.s == sec then
		ps.n += 1
		if ps.n > 4 then repeats[path] = (repeats[path] or 0) + 1; return end
	else perSec[path] = {s = sec, n = 1} end
	local extra = (repeats[path] or 0) > 0 and ("   [ซ้ำก่อนหน้า " .. repeats[path] .. " ครั้ง]") or ""
	repeats[path] = 0
	lastSig[path], lastAt[path] = sig, now
	log[#log+1] = string.format("%s %s:%s(%s)%s", os.date("%H:%M:%S"), path, method, table.concat(parts, ", "), extra)
	if #log > MAX then table.remove(log, 1) end
	dirty = true
	if now - lastNotify > 5 then
		lastNotify = now
		pcall(function()
			game:GetService("StarterGui"):SetCore("SendNotification", {Title = "ActSpy", Text = "จดคำสั่งแล้ว " .. #log .. " รายการ", Duration = 2})
		end)
	end
end

local old
old = hookmetamethod(game, "__namecall", function(self, ...)
	if env.GNOActSpyOn and env.GNOActSpyToken == token and not (checkcaller and checkcaller()) then
		local m = getnamecallmethod()
		if (m == "InvokeServer" or m == "FireServer") and typeof(self) == "Instance" then
			local args = table.pack(...)
			task.defer(function() pcall(record, self, m, args) end)
		end
	end
	return old(self, ...)
end)
task.spawn(function() while on() do task.wait(3); flush() end end)

-- ===== ปุ่มคัดลอก =====
local host = (function() local ok, h = pcall(function() return gethui and gethui() end); if ok and h then return h end; return P:WaitForChild("PlayerGui") end)()
for _, v in ipairs(host:GetChildren()) do if v.Name == "GNOActSpyUI" then v:Destroy() end end
local gui = Instance.new("ScreenGui")
gui.Name = "GNOActSpyUI"; gui.ResetOnSpawn = false; gui.DisplayOrder = 1000; gui.Parent = host
local btn = Instance.new("TextButton")
btn.Size = UDim2.fromOffset(170, 40)
btn.Position = UDim2.new(0, 10, 0.5, -10)
btn.BackgroundColor3 = Color3.fromRGB(124, 58, 237)
btn.TextColor3 = Color3.new(1, 1, 1)
btn.Font = Enum.Font.GothamBold
btn.TextSize = 14
btn.Text = "คัดลอก ActSpy (0)"
btn.Parent = gui
Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 10)
local function copyAll()
	dirty = true; flush()
	local ok = false
	if setclipboard then ok = pcall(setclipboard, text()) end
	btn.Text = ok and "คัดลอกแล้ว ✓" or "ดูคอนโซล F9"
	if not ok then print(text()) end
	task.delay(1.5, function() if btn.Parent then btn.Text = "คัดลอก ActSpy (" .. #log .. ")" end end)
end
btn.MouseButton1Click:Connect(copyAll)
task.spawn(function()
	while on() and btn.Parent do
		task.wait(1)
		if btn.Text:find("^คัดลอก ActSpy") then btn.Text = "คัดลอก ActSpy (" .. #log .. ")" end
	end
end)
env.GNOActSpy = {
	Stop = function() env.GNOActSpyOn = false; flush(); if gui.Parent then gui:Destroy() end end,
	Copy = copyAll,
}
print("[ActSpy] พร้อมแล้ว: กดทำสิ่งที่อยากรู้ในเกมด้วยมือ แล้วกดปุ่มคัดลอก")
pcall(function()
	game:GetService("StarterGui"):SetCore("SendNotification", {Title = "ActSpy พร้อมแล้ว", Text = "กดทำในเกมด้วยมือ แล้วกดปุ่ม คัดลอก ActSpy", Duration = 8})
end)
