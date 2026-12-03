-- GNOHub EventSpy | Amulet Street — เครื่องมือบันทึกอีเวนต์สุสาน (อ่านอย่างเดียว)
-- จดทุกอย่างที่เกี่ยวกับอีเวนต์ใหม่: คำสั่งที่เกมส่งไปเซิร์ฟตอนคุณกดเอง / ข้อมูลที่เซิร์ฟส่งกลับ / ปุ่ม E (ProximityPrompt)
-- ของที่โผล่ในแมพ / หน้าจอที่เด้งขึ้น / ค่า Attribute ที่เปลี่ยน / คีย์ใหม่ในข้อมูลร้าน / ตำแหน่งที่เดินไป
-- ไม่ส่งคำสั่งให้เกม ไม่บล็อกอะไร ไม่ส่งข้อมูลออกนอกเครื่อง  ผลลัพธ์: ไฟล์ GNOHub/eventspy.txt + คลิปบอร์ด
-- วิธีใช้: ปิด "เล่นอัตโนมัติ" -> เปิด EventSpy (ถ่ายสแนปช็อตแรกให้เอง) -> เล่นอีเวนต์สุสานเองตั้งแต่ต้นจนจบ 1 รอบ
--          กด "มาร์ก" ตอนเริ่มอีเวนต์/ตอนกดอะไรสำคัญ -> ระหว่างอีเวนต์กด "สแนปช็อต" 1 ครั้ง -> จบแล้วกด "คัดลอก" ส่งมา
-- ถนนพระ (หลัก/ทดสอบ) + สุสานใหญ่ (หลัก/ทดสอบ) จาก GraveConfig.PlaceByGame / MainByGame
local OKPLACE = {[116750055341696] = "ถนนพระ", [127189042164699] = "ถนนพระ(ทดสอบ)", [97907976871020] = "สุสานใหญ่", [81208368598882] = "สุสานใหญ่(ทดสอบ)"}
-- ใช้ได้ทุกแมพ: แมพที่รู้จักใช้ชื่อไทย แมพอื่นดึงชื่อเกมจาก Roblox
local PLACENAME = OKPLACE[game.PlaceId]
if not PLACENAME then
	local ok, info = pcall(function() return game:GetService("MarketplaceService"):GetProductInfo(game.PlaceId) end)
	PLACENAME = (ok and type(info) == "table" and info.Name) or "แมพอื่น"
end

local env = getgenv()
if type(env.GNOEventSpy) == "table" and type(env.GNOEventSpy.Stop) == "function" then pcall(env.GNOEventSpy.Stop) end
local token = {}
env.GNOEventSpyToken = token
local alive = true
local function on(): boolean return alive and env.GNOEventSpyToken == token end

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local PPS = game:GetService("ProximityPromptService")
local Lighting = game:GetService("Lighting")
local P = Players.LocalPlayer
local t0 = os.clock()
local conns = {}
local function keep(c) conns[#conns + 1] = c; return c end

-- คำที่น่าจะเกี่ยวกับอีเวนต์สุสาน (ใช้คัดของที่ควรจดละเอียด)
local KEYWORDS = {"grave","tomb","cemetery","ghost","spirit","coffin","zombie","skull","bone","haunt","halloween","night",
	"event","curse","crypt","soul","ritual","candle","incense","shrine","boss","undead","dead","moon",
	"สุสาน","ผี","หลุม","โลง","วิญญาณ","อีเวน","กะโหลก","ธูป","เทียน","ศาล","คืน"}
local function hot(name: any): boolean
	local n = string.lower(tostring(name))
	for _, k in ipairs(KEYWORDS) do if string.find(n, k, 1, true) then return true end end
	return false
end
local function clip(s: string, n: number): string
	if #s <= n then return s end
	return s:sub(1, n) .. "…(+" .. (#s - n) .. ")"
end
local function ser(v: any, d: number): string
	local t = typeof(v)
	if t == "string" then return string.format("%q", #v > 120 and (v:sub(1, 120) .. "…") or v) end
	if t == "number" then
		if v == math.floor(v) and math.abs(v) < 1e15 then return string.format("%d", v) end
		return string.format("%.3f", v)
	end
	if t == "boolean" or t == "nil" then return tostring(v) end
	if t == "Vector3" then return string.format("V3(%.1f,%.1f,%.1f)", v.X, v.Y, v.Z) end
	if t == "CFrame" then local p = v.Position; return string.format("CF(%.1f,%.1f,%.1f)", p.X, p.Y, p.Z) end
	if t == "Instance" then
		local ok, n = pcall(function() return v:GetFullName() end)
		return "<" .. v.ClassName .. " " .. (ok and n or v.Name) .. ">"
	end
	if t == "table" then
		if d >= 3 then return "{…}" end
		local parts, n, len = {}, 0, #v
		for i = 1, math.min(len, 20) do parts[#parts + 1] = ser(v[i], d + 1) end
		if len > 20 then parts[#parts + 1] = "…(" .. len .. " ชิ้น)" end
		for k, x in pairs(v) do
			if not (type(k) == "number" and k >= 1 and k <= len and k % 1 == 0) then
				n += 1
				if n > 25 then parts[#parts + 1] = "…"; break end
				parts[#parts + 1] = tostring(k) .. "=" .. ser(x, d + 1)
			end
		end
		return "{" .. table.concat(parts, ", ") .. "}"
	end
	return "<" .. t .. " " .. tostring(v) .. ">"
end
local function root(): BasePart?
	local c = P.Character
	local r = c and c:FindFirstChild("HumanoidRootPart")
	return (r and r:IsA("BasePart")) and r or nil
end
local function posTag(): string
	local r = root()
	if not r then return "" end
	local p = r.Position
	return string.format("  @(%.0f,%.0f,%.0f)", p.X, p.Y, p.Z)
end
local function path(i: Instance): string
	local ok, n = pcall(function() return i:GetFullName() end)
	return ok and n or tostring(i)
end

-- ===== บันทึก =====
local lines, snaps = {}, {}
local MAXL = 2500
local dirty = false
local lastSig, lastLine, repN = nil, nil, 0
local count = {out = 0, inn = 0, new = 0, prompt = 0}
local knownOut, quietIn = {}, {}
local trail = {}
local lastNotify = 0
local function stamp(): string return string.format("%s +%.1fs", os.date("%H:%M:%S"), os.clock() - t0) end
local function log(tag: string, text: string, important: boolean?)
	if not on() then return end
	text = clip(text, 1800)
	local sig = tag .. "|" .. text
	if sig == lastSig and lastLine and lines[#lines] then
		repN += 1
		lines[#lines] = lastLine .. "  (x" .. (repN + 1) .. ")"
	else
		lastSig, repN = sig, 0
		lastLine = "[" .. stamp() .. "] " .. tag .. "  " .. text
		lines[#lines + 1] = lastLine
		if #lines > MAXL then table.remove(lines, 1) end
	end
	dirty = true
	if important and os.clock() - lastNotify > 6 then
		lastNotify = os.clock()
		pcall(function()
			game:GetService("StarterGui"):SetCore("SendNotification", {Title = "EventSpy", Text = "เจอข้อมูลใหม่: " .. tag, Duration = 3})
		end)
	end
end

local KNOWN_STATE = {}
for _, k in ipairs({"Customer","Cash","Tutorial","Carry","Staff","Safe","Scans","Pending","Stage","Cases","Level","Dig","CarryMax",
	"Showroom","Open","Market","Clerk","Slots","SafeCap","Next","Up","Owed","Know","Hired"}) do KNOWN_STATE[k] = true end
local WATCH_STATE = {Stage = true, Dig = true, Tutorial = true, Open = true, Up = true}

local function buildText(): string
	local out = {}
	out[#out + 1] = "===== GNOHub EventSpy (เก็บข้อมูล) • แมพ: " .. tostring(PLACENAME) .. " " .. tostring(game.PlaceId) .. " ====="
	out[#out + 1] = string.format("เริ่ม %s  ยาว %.0f วิ  | ส่งไปเซิร์ฟ %d  รับจากเซิร์ฟ %d  ของใหม่ %d  กดปุ่ม %d  | JobId %s",
		os.date("%Y-%m-%d %H:%M:%S", os.time() - math.floor(os.clock() - t0)), os.clock() - t0, count.out, count.inn, count.new, count.prompt,
		tostring(game.JobId):sub(1, 8))
	for _, s in ipairs(snaps) do out[#out + 1] = s end
	out[#out + 1] = "===== บันทึกตามเวลา ====="
	for _, l in ipairs(lines) do out[#out + 1] = l end
	out[#out + 1] = "===== สรุป ====="
	local kv = {}
	for k, n in pairs(knownOut) do kv[#kv + 1] = k .. "=" .. n end
	table.sort(kv)
	out[#out + 1] = "คำสั่งร้านปกติที่เห็น (ไม่จดละเอียด): " .. (#kv > 0 and table.concat(kv, ", ") or "-")
	local qv = {}
	for k, n in pairs(quietIn) do qv[#qv + 1] = k .. "=" .. n end
	table.sort(qv)
	out[#out + 1] = "ข้อมูลซ้ำจากเซิร์ฟ (ไม่จดซ้ำ): " .. (#qv > 0 and table.concat(qv, ", ") or "-")
	local tv = {}
	for _, p in ipairs(trail) do tv[#tv + 1] = string.format("%s(%.0f,%.0f,%.0f)", p[1], p[2], p[3], p[4]) end
	out[#out + 1] = "เส้นทางที่เดิน: " .. (#tv > 0 and table.concat(tv, " ") or "-")
	return table.concat(out, "\n")
end
local function flush()
	if not writefile then return end
	dirty = false
	pcall(function()
		if makefolder and isfolder and not isfolder("GNOHub") then makefolder("GNOHub") end
		writefile("GNOHub/eventspy.txt", buildText())
	end)
end

-- ===== 1) คำสั่งที่เกมส่งไปเซิร์ฟ (เฉพาะที่ "คุณกดเอง" สคริปต์ฮับไม่ถูกจด) =====
local NOISE = {}
for _, v in ipairs({"self","machine","dismiss","haggle","buy","buyPost","pass","handBack","toShelf","listLive","toSafe",
	"collectScanner","loadScanner","showPut","showTake","setOpen","hire","hello","fromSafe","upgrade","buyUp"}) do NOISE[v] = true end
local function onOutgoing(remote: Instance, method: string, args: any)
	if not on() then return end
	local verb = args[1]
	if remote.Name == "Act" and type(verb) == "string" and NOISE[verb] then
		knownOut[verb] = (knownOut[verb] or 0) + 1
		-- คำสั่งร้านที่ต้องใช้ยืนยันกติกา (ต่อราคา ซื้อ ไลฟ์ เซฟ): จดแบบย่อ ไม่แจ้งเตือน
		if verb == "haggle" or verb == "buy" or verb == "buyPost" or verb == "pass" or verb == "listLive" or verb == "fromSafe" or verb == "toSafe" then
			local parts = {}
			for i = 1, args.n do parts[#parts + 1] = ser(args[i], 0) end
			log("คำสั่งร้าน (กดเอง)", table.concat(parts, ", ") .. posTag(), false)
		end
		return
	end
	local parts = {}
	for i = 1, args.n do parts[#parts + 1] = ser(args[i], 0) end
	count.out += 1
	log("ส่ง→เซิร์ฟ", path(remote) .. ":" .. method .. "(" .. table.concat(parts, ", ") .. ")" .. posTag(), true)
end
local hooked = false
if hookmetamethod and getnamecallmethod then
	local ok = pcall(function()
		local old
		old = hookmetamethod(game, "__namecall", function(self, ...)
			if alive and env.GNOEventSpyToken == token and not (checkcaller and checkcaller()) then
				local m = getnamecallmethod()
				if (m == "FireServer" or m == "InvokeServer") and typeof(self) == "Instance" and self.Name ~= "Look" then
					local args = table.pack(...)
					task.defer(function() pcall(onOutgoing, self, m, args) end)
				end
			end
			return old(self, ...)
		end)
	end)
	hooked = ok
end

-- ===== 2) ข้อมูลที่เซิร์ฟส่งมา =====
local lastKeyList = nil
local stateSig, stateAt = {}, {}
local seenIn, dupIn = {}, {}
local lastFull, lastCust, lastCustSig = nil, nil, nil
local function onState(payload: any)
	lastFull = payload
	-- ลูกค้า: ข้อมูลเต็มตอนเข้าร้าน และทุกครั้งที่สถานะ/ราคา/สภาพของพระลูกค้าเปลี่ยน (ดูว่าเกมบอกสภาพและประเภทคนขายตอนไหน)
	local c = payload.Customer
	if type(c) == "table" then
		local cid = tostring(c.Id or c.Name or "?")
		local parts = {}
		for _, it in pairs(type(c.Items) == "table" and c.Items or {}) do
			if type(it) == "table" then
				parts[#parts + 1] = tostring(it.Stage) .. ":" .. tostring(it.Condition) .. ":" .. tostring(it.Ask) .. ":" .. tostring(it.PostAsk)
			end
		end
		local sig = cid .. "|" .. tostring(c.Patience) .. "|" .. table.concat(parts, ",")
		if cid ~= lastCust then
			lastCust, lastCustSig = cid, sig
			log("ลูกค้าเข้าร้าน (ข้อมูลเต็ม)", ser(c, 0), false)
		elseif sig ~= lastCustSig then
			lastCustSig = sig
			log("ลูกค้า: พระ/ราคาเปลี่ยน", "Patience=" .. ser(c.Patience, 0) .. " Items=" .. ser(c.Items, 0), false)
		end
	elseif lastCust ~= nil then
		lastCust, lastCustSig = nil, nil
		log("ลูกค้าออกจากร้าน", "-", false)
	end
	local keys = {}
	for k in pairs(payload) do keys[#keys + 1] = tostring(k) end
	table.sort(keys)
	local list = table.concat(keys, ",")
	if list ~= lastKeyList then
		log("คีย์ข้อมูลร้าน", list, lastKeyList ~= nil)
		lastKeyList = list
	end
	for k, v in pairs(payload) do
		local ks = tostring(k)
		local unknown = not KNOWN_STATE[ks]
		if unknown or hot(ks) or WATCH_STATE[ks] then
			local sg = ser(v, 0)
			local first = stateAt[ks] == nil
			if stateSig[ks] ~= sg and (first or os.clock() - (stateAt[ks] :: number) > (unknown and 2 or 1)) then
				stateSig[ks] = sg
				stateAt[ks] = os.clock()
				if unknown and first then count.new += 1 end
				log((unknown and "★ข้อมูลใหม่ state." or "state.") .. ks, sg, unknown and first)
			end
		end
	end
end
local function onIncoming(remote: Instance, args: any)
	if not on() then return end
	local kind = args[1]
	if remote.Name == "Push" and kind == "state" and type(args[2]) == "table" then onState(args[2]); return end
	local key = remote.Name .. "#" .. tostring(kind)
	if remote.Name == "Push" and kind == "verdict" then quietIn[key] = (quietIn[key] or 0) + 1; return end
	local parts = {}
	for i = 1, args.n do parts[#parts + 1] = ser(args[i], 0) end
	local text = table.concat(parts, ", ")
	if seenIn[key] == text then
		dupIn[key] = (dupIn[key] or 0) + 1
		quietIn[key] = (quietIn[key] or 0) + 1
		return
	end
	seenIn[key] = text
	local extra = (dupIn[key] or 0) > 0 and ("  [ค่าเดิมซ้ำมาก่อน " .. dupIn[key] .. " ครั้ง]") or ""
	dupIn[key] = 0
	count.inn += 1
	log("เซิร์ฟ→เรา", path(remote) .. "(" .. text .. ")" .. extra, hot(remote.Name) or hot(kind))
end
local watched = setmetatable({}, {__mode = "k"})
local waiting = {}
local function listeners(sig: any): number?
	if not getconnections then return nil end
	local ok, list = pcall(getconnections, sig)
	if ok and type(list) == "table" then return #list end
	return nil
end
-- ฟังเฉพาะรีโมตที่เกมฟังอยู่แล้ว (กันไปแย่งคิวข้อมูลของสคริปต์เกมที่ยังไม่ได้เชื่อม)
local function watchRemote(r: Instance)
	if watched[r] or not (r:IsA("RemoteEvent") or r.ClassName == "UnreliableRemoteEvent") then return end
	local n = listeners((r :: any).OnClientEvent)
	if n ~= nil and n == 0 then waiting[r] = true; return end
	watched[r] = true
	waiting[r] = nil
	keep((r :: any).OnClientEvent:Connect(function(...)
		if not on() then return end
		local a = table.pack(...)
		task.defer(function() pcall(onIncoming, r, a) end)
	end))
end

-- ===== 3) ของในแมพ / ปุ่ม E / หน้าจอ / ค่าที่เปลี่ยน =====
local seenThing = {}
local function promptInfo(pp: ProximityPrompt): string
	local par = pp.Parent
	local pos = ""
	local ok, pp2 = pcall(function()
		local b = par and (par:IsA("BasePart") and par or (par:IsA("Attachment") and par.Parent) or (par:IsA("Model") and par.PrimaryPart))
		return b and (b :: any).Position
	end)
	if ok and typeof(pp2) == "Vector3" then pos = string.format(" pos=(%.0f,%.0f,%.0f)", pp2.X, pp2.Y, pp2.Z) end
	return string.format("%q/%q hold=%.1f dist=%.0f on=%s %s%s", pp.ActionText, pp.ObjectText, pp.HoldDuration,
		pp.MaxActivationDistance, tostring(pp.Enabled), path(pp), pos)
end
local function thingAdded(i: Instance)
	if not on() then return end
	local cls = i.ClassName
	if cls == "RemoteEvent" or cls == "UnreliableRemoteEvent" then
		watchRemote(i)
		log("รีโมตใหม่", cls .. " " .. path(i), true)
		return
	end
	if cls == "RemoteFunction" then log("รีโมตใหม่", cls .. " " .. path(i), true); return end
	if cls == "ProximityPrompt" then
		local pp = i :: ProximityPrompt
		local sig = pp.ActionText .. "|" .. pp.ObjectText .. "|" .. (pp.Parent and pp.Parent.Name or "")
		seenThing[sig] = (seenThing[sig] or 0) + 1
		if seenThing[sig] == 1 then log("ปุ่ม E ใหม่", promptInfo(pp), hot(sig)) end
		return
	end
	local par = i.Parent
	local top = par == workspace
	if top or hot(i.Name) then
		local sig = cls .. "|" .. i.Name:gsub("%d+", "#") .. "|" .. (par and par.Name:gsub("%d+", "#") or "")
		seenThing[sig] = (seenThing[sig] or 0) + 1
		if seenThing[sig] == 1 then
			local extra = ""
			if i:IsA("BasePart") then local p = i.Position; extra = string.format(" pos=(%.0f,%.0f,%.0f)", p.X, p.Y, p.Z)
			elseif i:IsA("Model") then
				local ok, cf = pcall(function() return (i :: Model):GetPivot() end)
				if ok then local p = cf.Position; extra = string.format(" pos=(%.0f,%.0f,%.0f) ลูก=%d", p.X, p.Y, p.Z, #i:GetChildren()) end
			end
			count.new += 1
			log(top and "ของใหม่ในแมพ" or "★ของชื่อเข้าข่าย", cls .. " " .. path(i) .. extra, hot(i.Name))
		end
	end
end

local function attrWatch(inst: Instance, label: string)
	keep(inst.AttributeChanged:Connect(function(name)
		if not on() then return end
		log("ค่าเปลี่ยน", label .. "@" .. name .. " = " .. ser(inst:GetAttribute(name), 0), hot(name))
	end))
end
local function valueWatch(v: Instance)
	if not v:IsA("ValueBase") then return end
	keep((v :: any).Changed:Connect(function(x)
		if not on() then return end
		log("ค่าเปลี่ยน", path(v) .. " = " .. ser(x, 0), hot(v.Name))
	end))
end

-- หน้าจอเกม: จอใหม่ / เฟรมชั้นบนที่ถูกเปิด-ปิด พร้อมข้อความในนั้น (ไว้ดูหน้าต่างอีเวนต์ ตัวจับเวลา ปุ่ม)
local guiSeen = setmetatable({}, {__mode = "k"})
local function textsIn(g: Instance, max: number): string
	local out = {}
	for _, d in ipairs(g:GetDescendants()) do
		if (d:IsA("TextLabel") or d:IsA("TextButton")) and (d :: any).Text ~= "" then
			out[#out + 1] = string.format("%q", clip((d :: any).Text, 60))
			if #out >= max then break end
		end
	end
	return table.concat(out, " ")
end
local function watchGuiObject(g: Instance, depth: number)
	if guiSeen[g] or depth > 2 or not g:IsA("GuiObject") then return end
	guiSeen[g] = true
	keep(g:GetPropertyChangedSignal("Visible"):Connect(function()
		if not on() then return end
		local vis = (g :: any).Visible
		log(vis and "จอเปิด" or "จอปิด", path(g) .. (vis and ("  ข้อความ: " .. textsIn(g, 14)) or ""), vis and hot(path(g)))
	end))
	for _, c in ipairs(g:GetChildren()) do watchGuiObject(c, depth + 1) end
end
local function watchScreen(sg: Instance)
	if not sg:IsA("ScreenGui") or sg.Name:sub(1, 3) == "GNO" then return end
	keep(sg:GetPropertyChangedSignal("Enabled"):Connect(function()
		if not on() then return end
		local en = (sg :: any).Enabled
		log(en and "จอเปิด" or "จอปิด", sg.Name .. (en and ("  ข้อความ: " .. textsIn(sg, 14)) or ""), en and hot(sg.Name))
	end))
	for _, c in ipairs(sg:GetChildren()) do watchGuiObject(c, 1) end
end

-- ===== สแนปช็อต: ภาพรวมทั้งเกม ณ ตอนนี้ =====
local function snapshot(label: string)
	local out = {}
	local function add(s: string) out[#out + 1] = s end
	add("===== สแนปช็อต: " .. label .. " [" .. stamp() .. "]" .. posTag())
	local function attrs(inst: Instance, name: string)
		local a = inst:GetAttributes()
		if next(a) ~= nil then add("Attribute " .. name .. ": " .. clip(ser(a, 0), 1500)) end
	end
	pcall(attrs, P, "Player")
	pcall(attrs, workspace, "Workspace")
	pcall(attrs, RS, "ReplicatedStorage")
	pcall(attrs, Lighting, "Lighting")
	pcall(function() if P.Character then attrs(P.Character, "Character") end end)
	pcall(function()
		add(string.format("Lighting: เวลา %.2f  ความสว่าง %.2f  ลูก: %s", Lighting.ClockTime, Lighting.Brightness,
			(function() local n = {} for _, c in ipairs(Lighting:GetChildren()) do n[#n + 1] = c.ClassName .. ":" .. c.Name end return table.concat(n, ", ") end)()))
	end)
	pcall(function()
		local vals = {}
		for _, d in ipairs(P:GetDescendants()) do
			if d:IsA("ValueBase") and not d:FindFirstAncestorOfClass("PlayerGui") then
				vals[#vals + 1] = path(d):gsub("^Players%.", "") .. "=" .. ser((d :: any).Value, 1)
				if #vals >= 60 then break end
			end
		end
		if #vals > 0 then add("ค่าในตัวผู้เล่น: " .. table.concat(vals, " | ")) end
	end)
	-- โฟลเดอร์ค่าสถานะอีเวนต์ใน ReplicatedStorage (เช่น DigEvent): Attribute + ค่าข้างใน
	pcall(function()
		for _, f in ipairs(RS:GetChildren()) do
			if (f:IsA("Folder") or f:IsA("Configuration")) and (hot(f.Name) or next(f:GetAttributes()) ~= nil) then
				local vals = {}
				for k, v in pairs(f:GetAttributes()) do vals[#vals + 1] = k .. "=" .. ser(v, 1) end
				for _, c in ipairs(f:GetChildren()) do if c:IsA("ValueBase") then vals[#vals + 1] = c.Name .. "=" .. ser((c :: any).Value, 1) end end
				if #vals > 0 then add("ค่าใน " .. f.Name .. ": " .. clip(table.concat(vals, ", "), 1500)) end
			end
		end
	end)
	pcall(function()
		local wr = RS:FindFirstChild("WorkerRemotes") or RS:FindFirstChild("GraveRemotes")
		if wr then add("มีรีโมตอีเวนต์: " .. (RS:FindFirstChild("GraveRemotes") and "GraveRemotes " or "") .. (RS:FindFirstChild("WorkerRemotes") and "WorkerRemotes" or "")) end
	end)
	-- รีโมตทั้งหมด
	pcall(function()
		local rem = {}
		for _, d in ipairs(RS:GetDescendants()) do
			if d:IsA("RemoteEvent") or d:IsA("RemoteFunction") or d.ClassName == "UnreliableRemoteEvent" then
				local n = d:IsA("RemoteFunction") and nil or listeners((d :: any).OnClientEvent)
				rem[#rem + 1] = d.ClassName:gsub("Remote", "R") .. " " .. path(d) .. (n and (" ฟัง=" .. n) or "")
			end
		end
		add("รีโมตใน ReplicatedStorage (" .. #rem .. "): " .. table.concat(rem, " | "))
	end)
	-- โครงสร้าง ReplicatedStorage (ลึก 3 ชั้น) และชื่อโมดูลทั้งหมด
	pcall(function()
		local tree, mods = {}, {}
		local function walk(inst: Instance, depth: number, prefix: string)
			for _, c in ipairs(inst:GetChildren()) do
				if #tree < 400 and depth <= 3 then
					tree[#tree + 1] = prefix .. c.Name .. " (" .. c.ClassName .. (#c:GetChildren() > 0 and (", " .. #c:GetChildren()) or "") .. ")"
				end
				if c:IsA("ModuleScript") then mods[#mods + 1] = c end
				if depth < 6 then walk(c, depth + 1, prefix .. "  ") end
			end
		end
		walk(RS, 1, "")
		add("โครงสร้าง ReplicatedStorage:\n" .. table.concat(tree, "\n"))
		local names = {}
		for _, m in ipairs(mods) do names[#names + 1] = path(m) end
		add("โมดูลทั้งหมด (" .. #mods .. "): " .. table.concat(names, " | "))
		-- อ่านค่าตั้งของโมดูลที่ชื่อเข้าข่ายอีเวนต์ หรือเป็นไฟล์คอนฟิก (อ่านอย่างเดียว ข้ามที่เป็นสคริปต์ควบคุม)
		local read = 0
		for _, inst in ipairs(mods) do
			if read >= 12 then break end
			local nm = inst.Name
			local isCfg = nm:find("Config$") or nm:find("Data$") or nm:find("Settings$") or nm:find("Info$") or nm:find("Lab$")
			if hot(nm) or isCfg then
				local ok, mod = pcall(require, inst)
				if ok then
					local txt = ser(mod, 0)
					if hot(nm) or hot(txt) then
						read += 1
						add("โมดูล " .. path(inst) .. " = " .. clip(txt, 4000))
					end
				end
			end
		end
	end)
	-- ของในแมพ: ชั้นบนสุด + ของที่ชื่อเข้าข่าย + ปุ่ม E ทั้งหมด
	pcall(function()
		local top = {}
		for _, c in ipairs(workspace:GetChildren()) do top[#top + 1] = c.Name .. "(" .. c.ClassName .. "," .. #c:GetChildren() .. ")" end
		add("Workspace ชั้นบน: " .. table.concat(top, ", "))
		local hits, prompts, r = {}, {}, root()
		local all = workspace:GetDescendants()
		for idx, d in ipairs(all) do
			if idx % 3000 == 0 then task.wait() end
			if d:IsA("ProximityPrompt") then
				if #prompts < 80 then prompts[#prompts + 1] = promptInfo(d :: ProximityPrompt) end
			elseif hot(d.Name) and #hits < 150 and not d:IsA("Script") then
				local extra = ""
				if d:IsA("BasePart") then
					local p = d.Position
					extra = string.format(" (%.0f,%.0f,%.0f)", p.X, p.Y, p.Z)
					if r then extra ..= string.format(" ห่าง %.0f", (p - r.Position).Magnitude) end
				end
				hits[#hits + 1] = d.ClassName .. " " .. path(d) .. extra
			end
		end
		add("ของชื่อเข้าข่ายอีเวนต์ (" .. #hits .. "):\n  " .. table.concat(hits, "\n  "))
		add("ปุ่ม E ทั้งหมดในแมพ (" .. #prompts .. "):\n  " .. table.concat(prompts, "\n  "))
	end)
	-- หน้าจอที่เปิดอยู่
	pcall(function()
		local pg = P:FindFirstChildOfClass("PlayerGui")
		local scr = {}
		for _, g in ipairs(pg and pg:GetChildren() or {}) do
			if g:IsA("ScreenGui") and g.Enabled then
				local vis = {}
				for _, c in ipairs(g:GetChildren()) do if c:IsA("GuiObject") and c.Visible then vis[#vis + 1] = c.Name end end
				scr[#scr + 1] = g.Name .. "[" .. table.concat(vis, ",") .. "]"
			end
		end
		add("จอที่เปิดอยู่: " .. table.concat(scr, "  "))
	end)
	add("คีย์ข้อมูลร้านล่าสุด: " .. tostring(lastKeyList or "(ยังไม่ได้รับ)"))
	-- ตัวอย่างข้อมูลจริงจากเกม (ใช้ยืนยันชื่อฟิลด์ เช่น ราคาที่ซื้อมา สภาพ รายการบนโต๊ะไลฟ์ เกณฑ์เก็บของพนักงาน)
	if type(lastFull) == "table" then
		local function size(t: any): number
			local n = 0
			if type(t) == "table" then for _ in pairs(t) do n += 1 end end
			return n
		end
		local function sample(key: string, n: number): string
			local t = lastFull[key]
			if type(t) ~= "table" then return key .. " = " .. ser(t, 1) end
			local out, k = {}, 0
			for _, v in pairs(t) do
				k += 1
				if k > n then break end
				out[#out + 1] = ser(v, 1)
			end
			return key .. " (" .. size(t) .. " ชิ้น) ตัวอย่าง: " .. table.concat(out, " | ")
		end
		add("== ตัวอย่างข้อมูลร้าน ==")
		add(clip(sample("Safe", 3), 3000))
		add(clip(sample("Sales", 4), 2000))
		add("Carry = " .. clip(ser(lastFull.Carry, 0), 1500))
		add(clip(sample("Pending", 3), 1500))
		add(clip(sample("Scans", 3), 1500))
		add(clip(sample("Shelf", 3), 800))
		add("Customer = " .. clip(ser(lastFull.Customer, 0), 2500))
		add("Staff = " .. clip(ser(lastFull.Staff, 0), 2000))
		add("Cases = " .. clip(ser(lastFull.Cases, 0), 2000))
		add("Showroom = " .. clip(ser(lastFull.Showroom, 0), 1500))
		add("Up = " .. clip(ser(lastFull.Up, 0), 500) .. " • Slots = " .. ser(lastFull.Slots, 0) .. " • CarryMax = " .. ser(lastFull.CarryMax, 0) .. " • Stage = " .. ser(lastFull.Stage, 0))
	end
	for k, sg in pairs(stateSig) do if not KNOWN_STATE[k] then add("state." .. k .. " = " .. clip(sg, 1500)) end end
	snaps[#snaps + 1] = table.concat(out, "\n")
	if #snaps > 5 then table.remove(snaps, 2) end
	dirty = true
end

-- ===== มาร์ก: ปักหมุดเวลา + ตำแหน่ง + ของรอบตัว (ช่วยหาจุดอีเวนต์) =====
local markN = 0
local function mark()
	markN += 1
	local near = {}
	pcall(function()
		local r = root()
		if not r then return end
		local params = OverlapParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = {P.Character}
		local seen = {}
		for _, part in ipairs(workspace:GetPartBoundsInRadius(r.Position, 30, params)) do
			local m = part:FindFirstAncestorOfClass("Model") or part
			if not seen[m] and m ~= workspace then
				seen[m] = true
				near[#near + 1] = m.Name
				if #near >= 20 then break end
			end
		end
	end)
	log("★ มาร์ก #" .. markN, "ของรอบตัว 30 สตั๊ด: " .. table.concat(near, ", ") .. posTag(), false)
	flush()
end

-- ===== เริ่มเฝ้า =====
for _, d in ipairs(RS:GetDescendants()) do pcall(watchRemote, d) end
pcall(function() for _, d in ipairs(workspace:GetDescendants()) do if d:IsA("RemoteEvent") then watchRemote(d) end end end)
keep(RS.DescendantAdded:Connect(function(d) task.defer(function() pcall(thingAdded, d) end) end))
keep(workspace.DescendantAdded:Connect(function(d)
	local c = d.ClassName
	if c == "ProximityPrompt" or c == "RemoteEvent" or c == "RemoteFunction" or d.Parent == workspace or hot(d.Name) then
		task.defer(function() pcall(thingAdded, d) end)
	end
end))
keep(Lighting.ChildAdded:Connect(function(c) log("Lighting เพิ่ม", c.ClassName .. " " .. c.Name, hot(c.Name)) end))
keep(PPS.PromptTriggered:Connect(function(pp, who)
	if who ~= P or not on() then return end
	count.prompt += 1
	log("กดปุ่ม E", promptInfo(pp) .. posTag(), true)
end))
keep(PPS.PromptShown:Connect(function(pp)
	if not on() then return end
	local sig = "shown|" .. pp.ActionText .. "|" .. pp.ObjectText .. "|" .. (pp.Parent and pp.Parent.Name or "")
	seenThing[sig] = (seenThing[sig] or 0) + 1
	if seenThing[sig] == 1 then log("ปุ่ม E โผล่ใกล้ตัว", promptInfo(pp), hot(sig)) end
end))
pcall(attrWatch, P, "Player")
pcall(attrWatch, workspace, "Workspace")
pcall(attrWatch, RS, "ReplicatedStorage")
pcall(attrWatch, Lighting, "Lighting")
for _, f in ipairs(RS:GetChildren()) do
	if f:IsA("Folder") and hot(f.Name) then pcall(attrWatch, f, f.Name) end
end
local function charAdded(c: Instance)
	pcall(attrWatch, c, "Character")
	log("ตัวละครเกิด", c.Name .. posTag(), false)
end
if P.Character then charAdded(P.Character) end
keep(P.CharacterAdded:Connect(charAdded))
for _, d in ipairs(P:GetDescendants()) do
	if d:IsA("ValueBase") and not d:FindFirstAncestorOfClass("PlayerGui") then pcall(valueWatch, d) end
end
keep(P.DescendantAdded:Connect(function(d)
	if d:IsA("ValueBase") and not d:FindFirstAncestorOfClass("PlayerGui") then
		pcall(valueWatch, d)
		log("ค่าใหม่ในผู้เล่น", path(d) .. " = " .. ser((d :: any).Value, 0), hot(d.Name))
	end
end))
for _, d in ipairs(RS:GetDescendants()) do if d:IsA("ValueBase") and hot(d.Name) then pcall(valueWatch, d) end end
task.spawn(function()
	local pg = P:WaitForChild("PlayerGui", 20)
	if not pg or not on() then return end
	for _, g in ipairs(pg:GetChildren()) do pcall(watchScreen, g) end
	keep(pg.ChildAdded:Connect(function(g)
		if not on() or not g:IsA("ScreenGui") or g.Name:sub(1, 3) == "GNO" then return end
		task.wait(.2)
		log("จอใหม่", g.Name .. "  ข้อความ: " .. textsIn(g, 14), hot(g.Name) or hot(textsIn(g, 30)))
		pcall(watchScreen, g)
	end))
end)
-- รีโมตที่เกมยังไม่ฟัง: เช็กใหม่ทุก 5 วิ / เส้นทางเดินทุก 3 วิ / เขียนไฟล์ทุก 3 วิ
task.spawn(function()
	local last: Vector3? = nil
	local tick = 0
	while on() do
		task.wait(1)
		tick += 1
		if tick % 3 == 0 then
			local r = root()
			if r and (not last or (r.Position - (last :: Vector3)).Magnitude > 15) then
				last = r.Position
				trail[#trail + 1] = {os.date("%H:%M:%S"), last.X, last.Y, last.Z}
				if #trail > 200 then table.remove(trail, 1) end
				dirty = true
			end
			if dirty then flush() end
		end
		if tick % 5 == 0 then
			for r in pairs(waiting) do pcall(watchRemote, r) end
		end
	end
end)

-- ===== แผงควบคุม (ลากย้ายได้ ใช้ได้ทั้งมือถือและคอม) =====
local function getParent(): Instance
	local ok, h = pcall(function() return gethui and gethui() end)
	if ok and h then return h end
	return P:WaitForChild("PlayerGui")
end
local host = getParent()
for _, v in ipairs(host:GetChildren()) do if v.Name == "GNOEventSpyUI" then v:Destroy() end end
local gui = Instance.new("ScreenGui")
gui.Name = "GNOEventSpyUI"; gui.ResetOnSpawn = false; gui.DisplayOrder = 1001; gui.IgnoreGuiInset = true; gui.Parent = host
local frame = Instance.new("Frame")
frame.Size = UDim2.fromOffset(236, 132)
frame.Position = UDim2.new(0, 10, 0.5, -66)
frame.BackgroundColor3 = Color3.fromRGB(22, 20, 30)
frame.BorderSizePixel = 0
frame.Active = true
frame.Parent = gui
Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 10)
local stroke = Instance.new("UIStroke", frame); stroke.Color = Color3.fromRGB(124, 58, 237); stroke.Thickness = 1.5
local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -40, 0, 26); title.Position = UDim2.fromOffset(10, 4)
title.BackgroundTransparency = 1; title.Font = Enum.Font.GothamBold; title.TextSize = 14
title.TextColor3 = Color3.new(1, 1, 1); title.TextXAlignment = Enum.TextXAlignment.Left
title.Text = "EventSpy เก็บข้อมูล" .. (hooked and "" or " (ไม่ดักคำสั่ง)")
title.Parent = frame
local mini = Instance.new("TextButton")
mini.Size = UDim2.fromOffset(26, 22); mini.Position = UDim2.new(1, -32, 0, 6)
mini.BackgroundColor3 = Color3.fromRGB(45, 42, 60); mini.TextColor3 = Color3.new(1, 1, 1)
mini.Font = Enum.Font.GothamBold; mini.TextSize = 14; mini.Text = "–"; mini.Parent = frame
Instance.new("UICorner", mini).CornerRadius = UDim.new(0, 6)
local status = Instance.new("TextLabel")
status.Size = UDim2.new(1, -20, 0, 18); status.Position = UDim2.fromOffset(10, 30)
status.BackgroundTransparency = 1; status.Font = Enum.Font.Gotham; status.TextSize = 12
status.TextColor3 = Color3.fromRGB(190, 185, 210); status.TextXAlignment = Enum.TextXAlignment.Left
status.Text = "กำลังเริ่ม..."; status.Parent = frame
local body = Instance.new("Frame")
body.Size = UDim2.new(1, -16, 0, 76); body.Position = UDim2.fromOffset(8, 50)
body.BackgroundTransparency = 1; body.Parent = frame
local grid = Instance.new("UIGridLayout", body)
grid.CellSize = UDim2.new(0.5, -4, 0, 34); grid.CellPadding = UDim2.fromOffset(6, 6)
local function button(text: string, color: Color3, fn: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.BackgroundColor3 = color; b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamBold; b.TextSize = 13; b.Text = text; b.AutoButtonColor = true
	b.Parent = body
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
	b.MouseButton1Click:Connect(function() pcall(fn) end)
	return b
end
local copyBtn: TextButton
local function copyAll()
	flush()
	local text = buildText()
	local ok = false
	if setclipboard then ok = pcall(setclipboard, text) end
	copyBtn.Text = ok and "คัดลอกแล้ว ✓" or "ดูไฟล์/คอนโซล"
	if not ok then print(text) end
	task.delay(1.5, function() if copyBtn.Parent then copyBtn.Text = "คัดลอก" end end)
end
local snapN = 1
local snapBtn: TextButton
snapBtn = button("สแนปช็อต", Color3.fromRGB(59, 130, 246), function()
	snapN += 1
	snapBtn.Text = "กำลังถ่าย..."
	snapshot("ครั้งที่ " .. snapN)
	flush()
	snapBtn.Text = "ถ่ายแล้ว ✓"
	task.delay(1.2, function() if snapBtn.Parent then snapBtn.Text = "สแนปช็อต" end end)
end)
button("มาร์ก", Color3.fromRGB(234, 179, 8), mark)
copyBtn = button("คัดลอก", Color3.fromRGB(124, 58, 237), copyAll)
local function stop()
	if not alive then return end
	flush()
	alive = false
	if env.GNOEventSpyToken == token then env.GNOEventSpyToken = nil end
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	table.clear(conns)
	if gui.Parent then gui:Destroy() end
end
button("หยุด", Color3.fromRGB(220, 38, 38), function() flush(); stop() end)
local small = false
mini.MouseButton1Click:Connect(function()
	small = not small
	body.Visible = not small
	status.Visible = not small
	frame.Size = small and UDim2.fromOffset(236, 34) or UDim2.fromOffset(236, 132)
	mini.Text = small and "+" or "–"
end)
do
	local dragging, dragStart, startPos = false, nil, nil
	keep(title.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging, dragStart, startPos = true, i.Position, frame.Position
		end
	end))
	keep(UIS.InputChanged:Connect(function(i)
		if dragging and dragStart and startPos and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			local d = i.Position - dragStart
			frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end))
	keep(UIS.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = false end
	end))
end
task.spawn(function()
	while on() do
		if status.Parent then
			status.Text = string.format("%.0f วิ | ส่ง %d  รับ %d  ใหม่ %d  ปุ่ม %d", os.clock() - t0, count.out, count.inn, count.new, count.prompt)
		end
		task.wait(1)
	end
end)

env.GNOEventSpy = {Stop = stop, Copy = copyAll, Snapshot = function() snapshot("สั่งจากภายนอก"); flush() end, Mark = mark}
task.spawn(function()
	snapshot("ครั้งที่ 1 (ตอนเปิด)")
	log("พร้อม", "ดักคำสั่ง=" .. tostring(hooked) .. " getconnections=" .. tostring(getconnections ~= nil) .. posTag(), false)
	flush()
end)
pcall(function()
	game:GetService("StarterGui"):SetCore("SendNotification", {Title = "EventSpy พร้อมแล้ว",
		Text = "เล่นอีเวนต์สุสานเอง 1 รอบ กดมาร์กตอนเริ่ม แล้วกดคัดลอกส่งมา", Duration = 8})
end)
print("[EventSpy] พร้อมแล้ว — ไฟล์: GNOHub/eventspy.txt")
