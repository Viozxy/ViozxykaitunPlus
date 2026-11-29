-- Viozxykaitun : AA AOT Infinite (FULL)
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Http = game:GetService("HttpService")
local TP = game:GetService("TeleportService")
local RunService = game:GetService("RunService")
if not game:IsLoaded() then game.Loaded:Wait() end
local LP = Players.LocalPlayer
if getgenv().VIOZXY_MAIN then return end
getgenv().VIOZXY_MAIN = true

local LEVEL, DIFF, LEAVE_WAVE, LOBBY_ID = "aot_infinite", "Hard", 6, 8304191830
local IMG = "https://raw.githubusercontent.com/Viozxy/ViozxykaitunPlus/main/"

local function call(name, ...)
    local e = RS:FindFirstChild("endpoints")
    local f = e and e:FindFirstChild("client_to_server")
    local r = f and f:FindFirstChild(name)
    if not r then warn("[Viozxy] ไม่พบ remote " .. name); return end
    local args = table.pack(...)
    local ok, err = pcall(function()
        if r:IsA("RemoteFunction") then
            return r:InvokeServer(table.unpack(args, 1, args.n))
        end
        r:FireServer(table.unpack(args, 1, args.n))
    end)
    if not ok then warn("[Viozxy] " .. name .. ": " .. tostring(err)) end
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
local function comma(n)
    if not n then return "?" end
    local s = tostring(math.floor(n))
    return (s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^(-?),", "%1"))
end

local function equipped()
    local out, seen = {}, {}
    if not getgc then warn("[Viozxy] ตัวรันไม่มี getgc"); return out end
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

---------------- จอมืดแสดงเพชร ----------------
do
    local screen = Instance.new("ScreenGui")
    screen.ResetOnSpawn = false
    screen.IgnoreGuiInset = true
    screen.DisplayOrder = 999
    screen.Parent = (gethui and gethui()) or game:GetService("CoreGui")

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
    pcall(function() RunService:Set3dRenderingEnabled(false) end)

    task.spawn(function()
        while screen.Parent do
            local g = gems()
            if g then amount.Text = comma(g) end
            task.wait(1)
        end
    end)
end

---------------- ฟาร์ม ----------------
task.spawn(function()
    task.wait(8)
    if inLobby() then
        local i = 0
        while inLobby() do
            i = i % 4 + 1
            local lobby = "_lobbytemplategreen" .. i
            call("request_join_lobby", lobby); task.wait(2)
            call("request_lock_level", lobby, LEVEL, true, DIFF); task.wait(2)
            call("request_start_game", lobby); task.wait(22)
        end
    else
        local units, places, n = equipped(), spots(), 0
        while true do
            if wave() == 0 then call("vote_start") end
            if wave() > 0 then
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
            local folder = workspace:FindFirstChild("_UNITS")
            for _, u in ipairs(folder and folder:GetChildren() or {}) do
                local s = u:FindFirstChild("_stats")
                local p = s and s:FindFirstChild("player")
                if p and p.Value == LP then call("upgrade_unit_ingame", u); task.wait(0.2) end
            end
            if wave() >= LEAVE_WAVE then
                call("teleport_back_to_lobby"); task.wait(10)
                pcall(function() TP:Teleport(LOBBY_ID, LP) end); task.wait(15)
            end
            task.wait(1)
        end
    end
end)

---------------- Webhook (ทำงานเมื่อใส่ลิงก์เท่านั้น) ----------------
task.spawn(function()
    local URL = getgenv().WEBHOOK
    local req = request or http_request
    if not URL or URL == "" or not req then return end
    local FILE = "viozxy_hook_" .. LP.UserId .. ".json"
    local TOTAL = "viozxy_total_" .. LP.UserId .. ".json"

    local function load(path)
        local ok, data = pcall(function() return Http:JSONDecode(readfile(path)) end)
        return ok and type(data) == "table" and data or {}
    end
    local function store(path, data)
        pcall(function() writefile(path, Http:JSONEncode(data)) end)
    end
    local function stats()
        local out = {}
        local s = LP:FindFirstChild("_stats")
        for _, v in ipairs(s and s:GetChildren() or {}) do
            if v:IsA("ValueBase") and type(v.Value) == "number" then out[v.Name] = v.Value end
        end
        return out
    end
    local function field(name, value)
        return { name = name, value = "**" .. value .. "**", inline = true }
    end

    task.wait(5)
    local t0 = os.clock()
    while not gems() and os.clock() - t0 < 30 do task.wait(1) end

    if inLobby() then
        local run = load(FILE)
        if not run.start then return end
        task.wait(2)
        local now = gems()
        local gain = now and run.gems and now - run.gems
        local sec = (run.finish or os.time()) - run.start

        local total = load(TOTAL)
        if not total.since or os.time() - (total.last or 0) > 900 then
            total = { since = run.start, rounds = 0, gems = 0 }
        end
        total.rounds = total.rounds + 1
        total.gems = total.gems + (gain or 0)
        total.last = os.time()
        store(TOTAL, total)
        local perHour = total.gems * 3600 / math.max(os.time() - total.since, 1)

        local items = {}
        local old = run.stats or {}
        for name, value in pairs(stats()) do
            local diff = value - (old[name] or value)
            if diff > 0 and name ~= "gem_amount" then
                local label = name == "gold_amount" and "🪙 ทอง" or name
                table.insert(items, label .. "  +" .. comma(diff))
            end
        end

        pcall(req, { Url = URL, Method = "POST",
            Headers = { ["Content-Type"] = "application/json" },
            Body = Http:JSONEncode({ username = "Viozxykaitun", embeds = { {
                title = "⚔️ Viozxykaitun | จบรอบแล้ว!",
                description = "👤 ||" .. LP.Name .. "||  •  🗺️ ไททัน Infinite",
                color = 11106559,
                fields = {
                    field("💎 เพชรรอบนี้", "+" .. comma(gain)),
                    field("🏦 เพชรทั้งหมด", comma(now)),
                    field("🌊 เวฟ", tostring(run.wave or "?")),
                    field("⏱️ เวลา", string.format("%d:%02d", math.floor(sec / 60), sec % 60)),
                    field("🔁 รอบที่", comma(total.rounds)),
                    field("📈 เพชรต่อชั่วโมง", "~" .. comma(perHour)),
                    { name = "🎁 ของอื่นที่ได้เพิ่ม",
                      value = #items > 0 and table.concat(items, "\n"):sub(1, 1000) or "-" },
                },
                thumbnail = { url = IMG .. "logo.png" },
                image = { url = IMG .. "banner.gif" },
                footer = { text = "Viozxykaitun • สะสม " .. comma(total.gems) .. " เพชร" },
                timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ"),
            } } }) })
        store(FILE, {})
    else
        local run = { start = os.time(), gems = gems(), stats = stats(), wave = 0 }
        store(FILE, run)
        while true do
            if wave() ~= run.wave then
                run.wave, run.finish = wave(), os.time()
                store(FILE, run)
            end
            task.wait(0.5)
        end
    end
end)
