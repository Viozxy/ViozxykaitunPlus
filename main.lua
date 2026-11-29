-- Viozxykaitun : AA AOT Infinite (Delta)
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Http = game:GetService("HttpService")
local TP = game:GetService("TeleportService")
local RunService = game:GetService("RunService")
if not game:IsLoaded() then game.Loaded:Wait() end
local LP = Players.LocalPlayer
if getgenv().AA_V2 then return end
getgenv().AA_V2 = true
local LEVEL, DIFF, LEAVE_WAVE, LOBBY_ID = "aot_infinite", "Hard", 6, 8304191830

local FILE = "aa_afk_" .. LP.UserId .. ".json"
local cfg = {}
pcall(function() if isfile(FILE) then cfg = Http:JSONDecode(readfile(FILE)) end end)
for k, v in pairs({ AutoJoin = true, AutoPlace = true, AutoUpgrade = true,
    AutoLeave = true, Webhook = true, DarkScreen = true, WebhookURL = "" }) do
    if cfg[k] == nil then cfg[k] = v end
end
local function save() pcall(function() writefile(FILE, Http:JSONEncode(cfg)) end) end

local status, lastError = "พร้อม", "-"

local function endpoints()
    local e = RS:FindFirstChild("endpoints")
    return e and e:FindFirstChild("client_to_server")
end

local function call(name, ...)
    local f = endpoints()
    local r = f and f:FindFirstChild(name)
    if not r then lastError = "ไม่พบ remote " .. name; return false end
    local args = table.pack(...)
    local ok, res = pcall(function()
        if r:IsA("RemoteFunction") then
            return r:InvokeServer(table.unpack(args, 1, args.n))
        end
        r:FireServer(table.unpack(args, 1, args.n))
    end)
    if not ok then lastError = name .. ": " .. tostring(res)
    elseif res == false then lastError = name .. " ถูกปฏิเสธ" end
    return ok, res
end

local function inLobby()
    local m = workspace:FindFirstChild("_MAP_CONFIG")
    local v = m and m:FindFirstChild("IsLobby")
    if v then return v.Value end
    return game.PlaceId == LOBBY_ID
end
local function wave()
    local w = workspace:FindFirstChild("_wave_num")
    return w and w.Value or 0
end
local function gems()
    local s = LP:FindFirstChild("_stats")
    local g = s and s:FindFirstChild("gem_amount")
    return g and g.Value
end

local function equipped()
    local out, seen = {}, {}
    if not getgc then lastError = "ตัวรันไม่มี getgc"; return out end
    for _, v in ipairs(getgc(true)) do
        if type(v) == "table" then
            local id, slot = rawget(v, "uuid"), rawget(v, "equipped_slot")
            if id and slot and rawget(v, "xp") and not seen[id] then
                seen[id] = true
                table.insert(out, id)
            end
        end
    end
    return out
end

local function spots()
    local out = {}
    local bases = workspace:FindFirstChild("_BASES")
    local pve = bases and bases:FindFirstChild("pve")
    local lanes = pve and pve:FindFirstChild("LANES")
    local points = {}
    if lanes then
        for _, p in ipairs(lanes:GetDescendants()) do
            if p:IsA("BasePart") then table.insert(points, p.Position) end
        end
    end
    if #points == 0 then
        local hrp = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
        if hrp then points = { hrp.Position } end
    end
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = { LP.Character, workspace:FindFirstChild("_UNITS"), lanes }
    for _, off in ipairs({ Vector3.new(4, 0, 0), Vector3.new(-4, 0, 0),
        Vector3.new(0, 0, 4), Vector3.new(0, 0, -4) }) do
        for _, p in ipairs(points) do
            local hit = workspace:Raycast(p + off + Vector3.new(0, 10, 0), Vector3.new(0, -60, 0), params)
            if hit then table.insert(out, hit.Position) end
        end
    end
    return out
end

local function send(title, text)
    local req = request or http_request
    if not req or cfg.WebhookURL == "" then status = "ยังไม่มี webhook"; return end
    pcall(req, { Url = cfg.WebhookURL, Method = "POST",
        Headers = { ["Content-Type"] = "application/json" },
        Body = Http:JSONEncode({ embeds = { {
            title = "Viozxykaitun | " .. title, description = text:sub(1, 4000) } } }) })
end

local function diagnose()
    local names = {}
    local f = endpoints()
    if f then for _, r in ipairs(f:GetChildren()) do table.insert(names, r.Name) end end
    local keys = {}
    for _, n in ipairs({ "request_join_lobby", "request_lock_level", "request_start_game",
        "spawn_unit", "upgrade_unit_ingame", "vote_start", "teleport_back_to_lobby" }) do
        table.insert(keys, n .. "=" .. tostring(table.find(names, n) ~= nil))
    end
    send("ข้อมูลตรวจปัญหา", string.format(
        "PlaceId=%s\nlobby=%s\nwave=%s\nunits=%d\nspots=%d\nremotes=%d\n%s\nerror=%s",
        game.PlaceId, tostring(inLobby()), wave(), #equipped(), #spots(), #names,
        table.concat(keys, "\n"), lastError))
end

---------------- เมนู ----------------
local guiParent = (gethui and gethui()) or game:GetService("CoreGui")
local gui = Instance.new("ScreenGui")
gui.ResetOnSpawn = false
gui.DisplayOrder = 1000
gui.Parent = guiParent
local y = 60
local function make(class, text)
    local o = Instance.new(class)
    o.Size, o.Position = UDim2.fromOffset(200, 28), UDim2.fromOffset(10, y)
    o.BackgroundColor3, o.TextColor3 = Color3.fromRGB(40, 40, 50), Color3.new(1, 1, 1)
    o.Text, o.TextSize, o.TextWrapped = text, 12, true
    o.Parent = gui
    y = y + 30
    return o
end
for _, t in ipairs({ { "AutoJoin", "เข้าด่าน" }, { "AutoPlace", "วางตัว" },
    { "AutoUpgrade", "อัปเกรด" }, { "AutoLeave", "ออกเวฟ 6" }, { "Webhook", "แจ้งเตือน" } }) do
    local b = make("TextButton", "")
    local function draw() b.Text = t[2] .. (cfg[t[1]] and " : เปิด" or " : ปิด") end
    b.Activated:Connect(function() cfg[t[1]] = not cfg[t[1]]; save(); draw() end)
    draw()
end
local box = make("TextBox", cfg.WebhookURL)
box.PlaceholderText, box.ClearTextOnFocus = "วาง Webhook URL", false
box.FocusLost:Connect(function() cfg.WebhookURL = (box.Text:gsub("%s", "")); save() end)
make("TextButton", "ส่งข้อมูลตรวจปัญหา").Activated:Connect(diagnose)
local info = make("TextLabel", "")
info.Size = UDim2.fromOffset(200, 60)
task.spawn(function()
    while true do info.Text = status .. "\n" .. lastError; task.wait(1) end
end)

---------------- จอมืดแสดงเพชร ----------------
do
    local screen = Instance.new("ScreenGui")
    screen.ResetOnSpawn = false
    screen.IgnoreGuiInset = true
    screen.DisplayOrder = 999
    screen.Parent = guiParent

    local bg = Instance.new("Frame")
    bg.Size = UDim2.fromScale(1, 1)
    bg.BackgroundColor3 = Color3.fromRGB(8, 8, 12)
    bg.BorderSizePixel = 0
    bg.Parent = screen

    local function label(text, offset, height, size, color)
        local l = Instance.new("TextLabel")
        l.AnchorPoint = Vector2.new(0.5, 0.5)
        l.Position = UDim2.new(0.5, 0, 0.5, offset)
        l.Size = UDim2.new(1, 0, 0, height)
        l.BackgroundTransparency = 1
        l.Font = Enum.Font.GothamBold
        l.TextSize = size
        l.TextColor3 = color
        l.Text = text
        l.Parent = bg
        return l
    end

    label("Viozxykaitun", -70, 50, 40, Color3.fromRGB(170, 120, 255))
    local amount = label("...", 0, 70, 56, Color3.new(1, 1, 1))
    label("เพชรปัจจุบัน", 55, 30, 20, Color3.fromRGB(160, 160, 170))

    local btn = Instance.new("TextButton")
    btn.AnchorPoint = Vector2.new(1, 0)
    btn.Position = UDim2.new(1, -10, 0, 60)
    btn.Size = UDim2.fromOffset(110, 32)
    btn.BackgroundColor3 = Color3.fromRGB(50, 50, 60)
    btn.TextColor3 = Color3.new(1, 1, 1)
    btn.TextSize = 13
    btn.Parent = screen

    local function apply()
        bg.Visible = cfg.DarkScreen
        btn.Text = cfg.DarkScreen and "ปิดจอมืด" or "เปิดจอมืด"
        pcall(function() RunService:Set3dRenderingEnabled(not cfg.DarkScreen) end)
    end
    btn.Activated:Connect(function()
        cfg.DarkScreen = not cfg.DarkScreen
        save()
        apply()
    end)
    apply()

    local function comma(n)
        local s = tostring(math.floor(n))
        return (s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
    end

    task.spawn(function()
        while screen.Parent do
            local g = gems()
            amount.Text = g and comma(g) or "..."
            task.wait(1)
        end
    end)
end

---------------- ลูปหลัก ----------------
task.spawn(function()
    task.wait(8)
    if inLobby() then
        local run = cfg.run
        if run then
            local now = gems()
            local sec = (run.finish or os.time()) - run.start
            if cfg.Webhook then
                send("จบรอบ", string.format("เวลา %d:%02d นาที\nเพชรที่ได้ %s\nเพชรรวม %s\nเวฟ %s",
                    math.floor(sec / 60), sec % 60,
                    tostring(now and run.gems and now - run.gems), tostring(now), tostring(run.wave)))
            end
            cfg.run = nil; save()
        end
        local i = 0
        while inLobby() do
            if cfg.AutoJoin then
                i = i % 4 + 1
                local lobby = "_lobbytemplategreen" .. i
                status = "เข้าด่าน " .. lobby
                call("request_join_lobby", lobby); task.wait(2)
                call("request_lock_level", lobby, LEVEL, true, DIFF); task.wait(2)
                call("request_start_game", lobby); task.wait(20)
            end
            task.wait(2)
        end
    else
        cfg.run = { start = os.time(), gems = gems() }; save()
        local units, places, n = equipped(), spots(), 0
        while true do
            if wave() == 0 then call("vote_start") end
            if cfg.AutoPlace and wave() > 0 then
                if #units == 0 then units = equipped() end
                if #places == 0 then places = spots() end
                if #units > 0 and #places > 0 then
                    for _ = 1, 6 do
                        n = n + 1
                        call("spawn_unit", units[(n - 1) % #units + 1],
                            CFrame.new(places[(n - 1) % #places + 1]))
                        task.wait(0.3)
                    end
                end
            end
            if cfg.AutoUpgrade then
                local folder = workspace:FindFirstChild("_UNITS")
                for _, u in ipairs(folder and folder:GetChildren() or {}) do
                    local s = u:FindFirstChild("_stats")
                    local p = s and s:FindFirstChild("player")
                    if p and p.Value == LP then call("upgrade_unit_ingame", u); task.wait(0.2) end
                end
            end
            status = "เวฟ " .. wave() .. " | ตัว " .. #units .. " | จุด " .. #places
            if cfg.AutoLeave and wave() >= LEAVE_WAVE then
                if cfg.run then cfg.run.wave, cfg.run.finish = wave(), os.time(); save() end
                call("teleport_back_to_lobby"); task.wait(10)
                pcall(function() TP:Teleport(LOBBY_ID, LP) end); task.wait(15)
            end
            task.wait(1)
        end
    end
end)
---------------- Webhook (ทำงานเมื่อใส่ลิงก์เท่านั้น) ----------------
local Http = game:GetService("HttpService")
local URL = getgenv().WEBHOOK
local req = request or http_request
if not URL or URL == "" or not req then return end

local FILE = "viozxy_hook_" .. LP.UserId .. ".json"

task.wait(5)
local t0 = os.clock()
while not gems() and os.clock() - t0 < 30 do task.wait(1) end

if inLobby() then
    local ok, run = pcall(function() return Http:JSONDecode(readfile(FILE)) end)
    if not ok or type(run) ~= "table" or not run.start then return end
    task.wait(2)
    local now = gems()
    local sec = (run.finish or os.time()) - run.start
    pcall(req, { Url = URL, Method = "POST",
        Headers = { ["Content-Type"] = "application/json" },
        Body = Http:JSONEncode({ embeds = { {
            title = "Viozxykaitun | จบรอบ",
            description = string.format("เวลา %d:%02d นาที\nเพชรที่ได้ %s\nเพชรรวม %s\nเวฟ %s",
                math.floor(sec / 60), sec % 60,
                tostring(now and run.gems and now - run.gems), tostring(now), tostring(run.wave)),
        } } }) })
    pcall(writefile, FILE, "{}")
else
    local run = { start = os.time(), gems = gems(), wave = 0 }
    pcall(function() writefile(FILE, Http:JSONEncode(run)) end)
    while true do
        if wave() ~= run.wave then
            run.wave, run.finish = wave(), os.time()
            pcall(function() writefile(FILE, Http:JSONEncode(run)) end)
        end
        task.wait(0.5)
    end
end
