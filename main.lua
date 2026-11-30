-- Viozxykaitun : AA AOT Infinite v5
if not game:IsLoaded() then game.Loaded:Wait() end
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Http = game:GetService("HttpService")
local TP = game:GetService("TeleportService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local LP = Players.LocalPlayer
if getgenv().VIOZXY_MAIN then return end
getgenv().VIOZXY_MAIN = true

local LEVEL, DIFF, LEAVE_WAVE, LOBBY_ID = "aot_infinite", "Hard", 6, 8304191830
local PATH_PERCENT, FPS = 0.15, 30
local FARM_PERCENT = 0.5      -- ตัวเงิน: ถอยจากฐานเราตามทาง 50%
local REJOIN_AFTER = 300      -- อยู่ในด่านครบกี่วินาทีให้รีจอย
local BRAND = "Viozxykaitun"
local IMG = "https://raw.githubusercontent.com/Viozxy/Test1/main/"

---------------- จำกัด 30 FPS ----------------
task.spawn(function()
    if not setfpscap then return warn("[Viozxy] ตัวรันไม่มี setfpscap") end
    while true do setfpscap(FPS); task.wait(5) end
end)

---------------- ตั้งค่า (จำไว้ในเครื่อง) ----------------
local MAX_PER_SLOT = 3
local CFG_FILE = "viozxy_cfg_" .. LP.UserId .. ".json"
local SES_FILE = "viozxy_session_" .. LP.UserId .. ".json"

local function readJson(path)
    local ok, data = pcall(function() return Http:JSONDecode(readfile(path)) end)
    return ok and type(data) == "table" and data or {}
end
local function writeJson(path, data)
    pcall(function() writefile(path, Http:JSONEncode(data)) end)
end

local cfg = { join = true, start = true, place = true, upgrade = true, leave = true,
    replay = false, dark = true, antiafk = true, farm = {}, max = {}, webhook = "" }  -- แก้บรรทัดนี้
for k, v in pairs(readJson(CFG_FILE)) do cfg[k] = v end
local function saveCfg() writeJson(CFG_FILE, cfg) end
local function maxFor(slot)
    return cfg.max[tostring(slot)] or MAX_PER_SLOT
end

local session = readJson(SES_FILE)
if not session.since or os.time() - (session.last or 0) > 900 then
    session = { since = os.time(), rounds = 0 }
end
local status = "กำลังเริ่ม..."
local slotUnits = {} -- โมเดลยูนิต -> เลขช่อง

---------------- ส่ง Webhook ----------------
local function hookUrl()
    local u = cfg.webhook
    if not u or u == "" then u = getgenv().WEBHOOK end
    if u and u ~= "" then return u end
end

local function post(payload)
    local url = hookUrl()
    local req = request or http_request
    if not url or not req then return false end
    local ok, res = pcall(req, { Url = url, Method = "POST",
        Headers = { ["Content-Type"] = "application/json" },
        Body = Http:JSONEncode(payload) })
    local code = ok and res and res.StatusCode
    return code ~= nil and code >= 200 and code < 300
end
---------------- ข้อมูลเกม ----------------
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
                table.insert(out, { id = id, slot = tonumber(slot) })
            end
        end
    end
    table.sort(out, function(a, b) return (a.slot or 99) < (b.slot or 99) end)
    for i, u in ipairs(out) do u.slot = u.slot or i end
    return out
end

local function units(mine)
    local out = {}
    local folder = workspace:FindFirstChild("_UNITS")
    for _, u in ipairs(folder and folder:GetChildren() or {}) do
        local s = u:FindFirstChild("_stats")
        local p = s and s:FindFirstChild("player")
        if p and ((mine and p.Value == LP) or (not mine and p.Value == nil)) then
            table.insert(out, u)
        end
    end
    return out
end

local function statValue(model, name)
    local s = model:FindFirstChild("_stats")
    local v = s and s:FindFirstChild(name)
    return v and v.Value
end

---------------- ระบบวางตัวตามเส้นทาง ----------------
local function order(part)
    local n = part.Name:lower()
    if n == "spawn" then return 0 end
    if n == "final" then return math.huge end
    return tonumber(n) or 1e6
end

local function getLanes()
    local out = {}
    local bases = workspace:FindFirstChild("_BASES")
    local pve = bases and bases:FindFirstChild("pve")
    local root = pve and pve:FindFirstChild("LANES")
    if not root then return out end
    local groups = root:GetChildren()
    table.insert(groups, root)
    for _, g in ipairs(groups) do
        local parts = {}
        for _, p in ipairs(g:GetChildren()) do
            if p:IsA("BasePart") then table.insert(parts, p) end
        end
        if #parts >= 2 then
            table.sort(parts, function(a, b) return order(a) < order(b) end)
            local pts = {}
            for _, p in ipairs(parts) do table.insert(pts, p.Position) end
            table.insert(out, pts)
        end
    end
    return out
end

local function orient(lanes, enemyPos)
    for _, pts in ipairs(lanes) do
        if (pts[#pts] - enemyPos).Magnitude < (pts[1] - enemyPos).Magnitude then
            for i = 1, #pts // 2 do
                pts[i], pts[#pts - i + 1] = pts[#pts - i + 1], pts[i]
            end
        end
    end
end

local function pointAt(pts, frac)
    local total = 0
    for i = 2, #pts do total += (pts[i] - pts[i - 1]).Magnitude end
    local left = total * frac
    for i = 2, #pts do
        local seg = pts[i] - pts[i - 1]
        if seg.Magnitude > 0 then
            if left <= seg.Magnitude then
                return pts[i - 1] + seg.Unit * left, seg.Unit
            end
            left -= seg.Magnitude
        end
    end
end

local function sideSpots(lanes, base, offsets, sides)
    local out = {}
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    local ignore = {}
    for _, x in ipairs({ LP.Character, workspace:FindFirstChild("_UNITS"),
        workspace:FindFirstChild("_BASES") }) do
        table.insert(ignore, x)
    end
    params.FilterDescendantsInstances = ignore
    for _, d in ipairs(offsets) do
        for _, side in ipairs(sides) do
            for _, pts in ipairs(lanes) do
                local pos, dir = pointAt(pts, base + d)
                local right = dir and dir:Cross(Vector3.yAxis)
                if right and right.Magnitude > 0 then
                    local from = pos + right.Unit * side + Vector3.new(0, 10, 0)
                    local hit = workspace:Raycast(from, Vector3.new(0, -60, 0), params)
                    if hit then table.insert(out, hit.Position) end
                end
            end
        end
    end
    return out
end

local function buildSpots(lanes)
    return sideSpots(lanes, PATH_PERCENT,
        { 0, 0.02, -0.02, 0.04, -0.04, 0.07 }, { 4, -4, 7, -7 })
end

local function buildFarmSpots(lanes)
    return sideSpots(lanes, 1 - FARM_PERCENT,
        { 0, 0.03, -0.03, 0.06, -0.06, 0.1, -0.1 }, { 5, -5, 9, -9 })
end
---------------- UI ----------------
task.spawn(function()
    local rgb = Color3.fromRGB
    local purple, cyan, gray = rgb(170, 120, 255), rgb(80, 220, 255), rgb(150, 150, 180)
    local gold, green, pink = rgb(255, 200, 80), rgb(110, 240, 160), rgb(255, 120, 190)
    local white, dark = Color3.new(1, 1, 1), rgb(25, 15, 45)
    local cardColor, offColor, onColor = rgb(26, 23, 46), rgb(45, 43, 66), rgb(105, 70, 210)
    local accents = { purple, cyan, green, gold, pink, rgb(120, 160, 255) }

    local function make(class, parent, props)
        local o = Instance.new(class)
        for k, v in pairs(props) do o[k] = v end
        o.Parent = parent
        return o
    end
    local function round(o, px)
        make("UICorner", o, { CornerRadius = UDim.new(0, px) })
        return o
    end
    local function outline(o, color, alpha)
        return make("UIStroke", o, { Color = color, Transparency = alpha or 0.6,
            Thickness = 1.2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
    end
    local function shade(o, top, bottom)
        o.BackgroundColor3 = white
        make("UIGradient", o, { Rotation = 90, Color = ColorSequence.new(top, bottom) })
    end
    local function frame(parent, x, y, w, h, color, px)
        return round(make("Frame", parent, { Position = UDim2.fromOffset(x, y),
            Size = UDim2.fromOffset(w, h), BackgroundColor3 = color,
            BorderSizePixel = 0 }), px or 10)
    end
    local function text(parent, x, y, w, h, size, color, value)
        return make("TextLabel", parent, { Position = UDim2.fromOffset(x, y),
            Size = UDim2.fromOffset(w, h), BackgroundTransparency = 1,
            Font = Enum.Font.GothamBold, TextSize = size, TextColor3 = color,
            TextTruncate = Enum.TextTruncate.AtEnd, Text = value })
    end
    local function button(parent, x, y, w, h, caption)
        return round(make("TextButton", parent, { Position = UDim2.fromOffset(x, y),
            Size = UDim2.fromOffset(w, h), Font = Enum.Font.GothamBold, TextSize = 12,
            TextColor3 = white, BorderSizePixel = 0, Text = caption,
            BackgroundColor3 = offColor }), 9)
    end
    local function paint(o, color)
        TweenService:Create(o, TweenInfo.new(0.2), { BackgroundColor3 = color }):Play()
    end

    local gui = make("ScreenGui", (gethui and gethui()) or game:GetService("CoreGui"), {
        ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 999,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling })

    local logo
    pcall(function()
        local file = "viozxy_logo.png"
        if not (isfile and isfile(file)) then
            writefile(file, game:HttpGet(IMG .. "logo.png"))
        end
        logo = getcustomasset(file)
    end)
    local function logoOn(parent)
        if logo then
            round(make("ImageLabel", parent, { Size = UDim2.fromScale(1, 1),
                BackgroundTransparency = 1, Image = logo }), 12)
        else
            make("TextLabel", parent, { Size = UDim2.fromScale(1, 1),
                BackgroundTransparency = 1, Font = Enum.Font.GothamBlack,
                TextScaled = true, TextColor3 = white, Text = "V" })
        end
    end

    ---------------- หน้าโหลด ----------------
    do
        local splash = make("Frame", gui, { Size = UDim2.fromScale(1, 1), ZIndex = 10,
            BorderSizePixel = 0 })
        shade(splash, rgb(18, 10, 38), rgb(5, 5, 10))
        local box = make("Frame", splash, { AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(300, 170),
            BackgroundTransparency = 1 })
        local name = text(box, 0, 20, 300, 40, 32, purple, BRAND)
        name.TextTransparency = 1
        TweenService:Create(name, TweenInfo.new(1), { TextTransparency = 0 }):Play()
        local track = frame(box, 20, 120, 260, 8, offColor, 4)
        local fill = frame(track, 0, 0, 0, 8, purple, 4)
        local ball = frame(box, 8, 80, 36, 36, cyan, 18)
        frame(ball, 15, 3, 6, 30, dark, 3)
        local info = TweenInfo.new(2.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
        TweenService:Create(ball, info,
            { Position = UDim2.fromOffset(256, 80), Rotation = 900 }):Play()
        TweenService:Create(fill, info, { Size = UDim2.fromOffset(260, 8) }):Play()
        task.wait(2.5)
        splash:Destroy()
        end
        ---------------- หน้าต่างหลัก ----------------
    local bg = make("Frame", gui, { Size = UDim2.fromScale(1, 1), BorderSizePixel = 0 })
    shade(bg, rgb(14, 8, 30), rgb(4, 4, 9))
    local window = round(make("Frame", gui, { AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(600, 400),
        BorderSizePixel = 0 }), 18)
    shade(window, rgb(30, 22, 58), rgb(11, 10, 20))
    local scale = make("UIScale", window, {})
    local stroke = outline(window, white, 0)
    stroke.Thickness = 2.5
    local grad = make("UIGradient", stroke, { Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, purple), ColorSequenceKeypoint.new(0.35, cyan),
        ColorSequenceKeypoint.new(0.7, pink), ColorSequenceKeypoint.new(1, purple) }) })
    TweenService:Create(grad, TweenInfo.new(4, Enum.EasingStyle.Linear,
        Enum.EasingDirection.InOut, -1), { Rotation = 360 }):Play()

    local mark = frame(window, 12, 8, 40, 40, onColor, 12)
    logoOn(mark)
    outline(mark, cyan, 0.3)
    text(window, 62, 8, 220, 22, 20, white, BRAND).TextXAlignment = Enum.TextXAlignment.Left
    local state = text(window, 62, 31, 290, 18, 12, cyan, status)
    state.TextXAlignment = Enum.TextXAlignment.Left

    local pet = make("Frame", window, { Position = UDim2.fromOffset(356, 12),
        Size = UDim2.fromOffset(40, 36), BackgroundTransparency = 1 })
    frame(pet, 2, 2, 36, 32, purple, 14)
    local eyes = { frame(pet, 11, 11, 5, 9, dark, 3), frame(pet, 24, 11, 5, 9, dark, 3) }
    TweenService:Create(pet, TweenInfo.new(1.2, Enum.EasingStyle.Sine,
        Enum.EasingDirection.InOut, -1, true), { Position = UDim2.fromOffset(356, 6) }):Play()

    local function page()
        return make("Frame", window, { Position = UDim2.fromOffset(0, 56),
            Size = UDim2.fromOffset(600, 344), BackgroundTransparency = 1 })
    end
    local home, settings = page(), page()
    local tabHome = button(window, 406, 12, 90, 32, "หน้าหลัก")
    local tabSet = button(window, 500, 12, 88, 32, "ตั้งค่า")
    local function show(target)
        home.Visible = target == home
        settings.Visible = target == settings
        paint(tabHome, home.Visible and onColor or offColor)
        paint(tabSet, settings.Visible and onColor or offColor)
        target.Position = UDim2.fromOffset(0, 68)
        TweenService:Create(target, TweenInfo.new(0.25, Enum.EasingStyle.Quad),
            { Position = UDim2.fromOffset(0, 56) }):Play()
    end
    tabHome.MouseButton1Click:Connect(function() show(home) end)
    tabSet.MouseButton1Click:Connect(function() show(settings) end)
    show(home)

    local function stat(i, title, color)
        local c = frame(home, 12 + (i - 1) * 117, 0, 109, 58, cardColor)
        outline(c, color, 0.7)
        frame(c, 37, 53, 35, 3, color, 2)
        text(c, 2, 6, 105, 14, 11, gray, title)
        local v = text(c, 4, 23, 101, 26, 16, color, "...")
        v.TextScaled = true
        make("UITextSizeConstraint", v, { MaxTextSize = 20 })
        return v
    end
    local gemText = stat(1, "เพชรทั้งหมด", cyan)
    local gainText = stat(2, "ได้เพิ่ม", green)
    local waveText = stat(3, "เวฟ", pink)
    local roundText = stat(4, "รอบ", purple)
    local timeText = stat(5, "เวลาฟาร์ม", gold)

    ---------------- ตัวละคร 6 ช่อง ----------------
    local slots = {}
    for i = 1, 6 do
        local key, color = tostring(i), accents[i]
        local c = frame(home, 12 + (i - 1) * 97, 66, 91, 268, cardColor, 12)
        local edge = outline(c, color, 0.65)
        frame(c, 20, 0, 51, 3, color, 2)
        text(c, 0, 5, 91, 16, 11, color, "ช่อง " .. i)
        local view = make("ViewportFrame", c, { Position = UDim2.fromOffset(4, 24),
            Size = UDim2.fromOffset(83, 106), BackgroundColor3 = rgb(16, 13, 32),
            BorderSizePixel = 0, Ambient = rgb(200, 200, 200) })
        round(view, 10)
        local s = { view = view }
        s.empty = text(c, 4, 60, 83, 34, 26, color, "+")
        s.name = text(c, 4, 134, 83, 16, 10, white, "ยังไม่วาง")
        s.level = text(c, 4, 152, 83, 16, 12, cyan, "-")
        s.placed = text(c, 4, 170, 83, 16, 11, gray, "")

        local farm = button(c, 6, 192, 79, 28, "ตัวเงิน")
        local function drawFarm()
            paint(farm, cfg.farm[key] and rgb(200, 145, 30) or offColor)
            edge.Color = cfg.farm[key] and gold or color
            edge.Transparency = cfg.farm[key] and 0 or 0.65
        end
        farm.MouseButton1Click:Connect(function()
            cfg.farm[key] = not cfg.farm[key]
            saveCfg()
            drawFarm()
        end)
        drawFarm()

        text(c, 0, 224, 91, 12, 10, gray, "จำนวนวาง")
        local minus = button(c, 6, 238, 24, 24, "-")
        local count = text(c, 30, 238, 31, 24, 16, white, tostring(maxFor(i)))
        local plus = button(c, 61, 238, 24, 24, "+")
        local function change(step)
            cfg.max[key] = math.clamp(maxFor(i) + step, 0, 10)
            count.Text = tostring(cfg.max[key])
            saveCfg()
        end
        minus.MouseButton1Click:Connect(function() change(-1) end)
        plus.MouseButton1Click:Connect(function() change(1) end)
        slots[i] = s
    end

    local function playAnim(model, copy)
        local root = copy:FindFirstChild("HumanoidRootPart")
        for _, p in ipairs(copy:GetDescendants()) do
            if p:IsA("BasePart") then p.Anchored = (p == root) end
        end
        local source = model:FindFirstChildWhichIsA("Animator", true)
        local host = copy:FindFirstChildWhichIsA("Humanoid", true)
            or copy:FindFirstChildWhichIsA("AnimationController", true)
        if not source or not host then return end
        for _, playing in ipairs(source:GetPlayingAnimationTracks()) do
            if playing.Looped and playing.Animation then
                local animator = host:FindFirstChildOfClass("Animator")
                    or make("Animator", host, {})
                local track = animator:LoadAnimation(playing.Animation)
                track.Looped = true
                track:Play()
                return
            end
        end
    end

    local function setPicture(s, model)
        s.view:ClearAllChildren()
        round(s.view, 10)
        s.model = model
        s.empty.Visible = model == nil
        if not model then return end
        local ok, err = pcall(function()
            local old = model.Archivable
            model.Archivable = true
            local copy = model:Clone()
            model.Archivable = old
            for _, d in ipairs(copy:GetDescendants()) do
                if d:IsA("LuaSourceContainer") then d:Destroy() end
            end
            copy.Parent = make("WorldModel", s.view, {})
            local cf, size = copy:GetBoundingBox()
            local root = copy:FindFirstChild("HumanoidRootPart")
            local front = root and root.CFrame.LookVector or cf.LookVector
            local camera = make("Camera", s.view, { FieldOfView = 35 })
            local dist = math.max(size.X, size.Y, size.Z) * 1.8
            local center = cf.Position
            camera.CFrame = CFrame.lookAt(center + front * dist, center)
            s.view.CurrentCamera = camera
            pcall(playAnim, model, copy)
            task.spawn(function()
                while s.model == model and camera.Parent do
                    if window.Visible and home.Visible then
                        local t = os.clock()
                        local turn = CFrame.Angles(0, math.sin(t * 1.2) * 0.45, 0)
                        local bob = Vector3.new(0, math.sin(t * 2.4) * size.Y * 0.025, 0)
                        local eye = center + turn:VectorToWorldSpace(front) * dist
                        camera.CFrame = CFrame.lookAt(eye + bob, center + bob)
                    end
                    task.wait(1 / 15)
                end
            end)
        end)
        if not ok then warn("[Viozxy] สร้างรูปยูนิตไม่ได้: " .. tostring(err)) end
    end

    local function refreshSlots()
        local first, count, level = {}, {}, {}
        for _, m in ipairs(units(true)) do
            local i = slotUnits[m]
            if i then
                first[i] = first[i] or m
                count[i] = (count[i] or 0) + 1
                level[i] = math.max(level[i] or 0, tonumber(statValue(m, "upgrade")) or 0)
            end
        end
        for i, s in ipairs(slots) do
            local m = first[i]
            if s.model ~= m then setPicture(s, m) end
            s.name.Text = m and tostring(statValue(m, "id") or m.Name) or "ยังไม่วาง"
            s.level.Text = m and ("อัป " .. level[i] .. " ขั้น") or "-"
            s.placed.Text = "วาง " .. (count[i] or 0) .. "/" .. maxFor(i)
        end
        end
        ---------------- หน้าตั้งค่า ----------------
    local toggles = { { "join", "เข้าด่าน" }, { "start", "Auto Start" },
        { "place", "วางตัว" }, { "upgrade", "อัปเกรด" }, { "leave", "ออกเวฟ 6" },
                { "replay", "Auto Replay" }, { "dark", "จอมืด" }, { "antiafk", "Anti-AFK" } }
    local apply
    for i, t in ipairs(toggles) do
        local key, caption = t[1], t[2]
        local col, row = (i - 1) % 3, (i - 1) // 3
        local b = button(settings, 12 + col * 196, 4 + row * 48, 184, 40, "")
        local dot = frame(b, 12, 15, 10, 10, gray, 5)
        local function draw()
            b.Text = caption .. ": " .. (cfg[key] and "เปิด" or "ปิด")
            paint(b, cfg[key] and onColor or offColor)
            dot.BackgroundColor3 = cfg[key] and green or gray
        end
        b.MouseButton1Click:Connect(function()
            cfg[key] = not cfg[key]
            saveCfg()
            draw()
            apply()
        end)
        draw()
    end

    text(settings, 12, 156, 200, 20, 13, purple, "Discord Webhook")
        .TextXAlignment = Enum.TextXAlignment.Left
    local input = round(make("TextBox", settings, { Position = UDim2.fromOffset(12, 180),
        Size = UDim2.fromOffset(380, 36), BackgroundColor3 = cardColor,
        BorderSizePixel = 0, Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = white,
        ClearTextOnFocus = false, ClipsDescendants = true, Text = "" }), 9)
    outline(input, purple, 0.4)
    local test = button(settings, 400, 180, 100, 36, "ทดสอบ")
    local remove = button(settings, 508, 180, 80, 36, "ลบ")
    local note = text(settings, 12, 222, 576, 20, 12, gray, "")
    local function drawHook()
        input.PlaceholderText = hookUrl() and "ตั้งค่าแล้ว (วางลิงก์ใหม่เพื่อเปลี่ยน)"
            or "วางลิงก์ webhook ที่นี่"
    end
    input.FocusLost:Connect(function()
        local value = input.Text:gsub("%s", "")
        if value == "" then return end
        if value:sub(1, 8) == "https://" and value:find("/api/webhooks/", 1, true) then
            cfg.webhook = value
            saveCfg()
            note.Text = "บันทึกแล้ว"
        else
            note.Text = "ลิงก์ไม่ถูกต้อง"
        end
        input.Text = ""
        drawHook()
    end)
    test.MouseButton1Click:Connect(function()
        note.Text = "กำลังส่ง..."
        local ok = post({ content = "✅ " .. BRAND .. " เชื่อมต่อ webhook สำเร็จ" })
        note.Text = ok and "ส่งสำเร็จ" or "ส่งไม่สำเร็จ ตรวจลิงก์อีกครั้ง"
    end)
    remove.MouseButton1Click:Connect(function()
        cfg.webhook = ""
        saveCfg()
        note.Text = "ลบลิงก์ที่บันทึกแล้ว"
        drawHook()
    end)
    drawHook()

    ---------------- ปุ่มโลโก้ ----------------
    local toggle = round(make("TextButton", gui, { Position = UDim2.fromOffset(8, 8),
        Size = UDim2.fromOffset(48, 48), BackgroundColor3 = onColor,
        BorderSizePixel = 0, Text = "", Active = true, Draggable = true }), 14)
    logoOn(toggle)
    outline(toggle, cyan, 0.2)

    local function fit()
        local view = workspace.CurrentCamera.ViewportSize
        return math.min(view.X / 620, view.Y / 440, 1.4)
    end
    apply = function()
        bg.Visible = window.Visible and cfg.dark
        pcall(function() RunService:Set3dRenderingEnabled(not bg.Visible) end)
    end
    toggle.MouseButton1Click:Connect(function()
        window.Visible = not window.Visible
        if window.Visible then
            scale.Scale = fit() * 0.85
            TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back),
                { Scale = fit() }):Play()
        end
        apply()
    end)
    scale.Scale = fit()
    apply()

    ---------------- อัปเดตข้อมูล ----------------
    local tick, lastView = 0, workspace.CurrentCamera.ViewportSize
    local function update()
        local view = workspace.CurrentCamera.ViewportSize
        if view ~= lastView then lastView, scale.Scale = view, fit() end
        tick += 1
        local g = gems()
        if g then
            session.startGems = session.startGems or g
            local gain = g - session.startGems
            local sec = math.max(os.time() - session.since, 1)
            gemText.Text = comma(g)
            gainText.Text = (gain >= 0 and "+" or "") .. comma(gain)
            timeText.Text = string.format("%d:%02d:%02d",
                math.floor(sec / 3600), math.floor(sec / 60) % 60, sec % 60)
            session.last = os.time()
            if tick % 10 == 1 then writeJson(SES_FILE, session) end
        end
        waveText.Text = inLobby() and "ล็อบบี้" or tostring(wave())
        roundText.Text = tostring(session.rounds)
        state.Text = status
        if window.Visible and home.Visible then refreshSlots() end
        if window.Visible and tick % 4 == 0 then
            for _, e in ipairs(eyes) do e.Size = UDim2.fromOffset(5, 2) end
            task.wait(0.15)
            for _, e in ipairs(eyes) do e.Size = UDim2.fromOffset(5, 9) end
        end
    end
    while gui.Parent do
        local ok, err = pcall(update)
        if not ok then warn("[Viozxy] UI: " .. tostring(err)) end
        task.wait(1)
    end
end)

---------------- ฟาร์ม ----------------
local function leave()
    status = "กำลังกลับล็อบบี้"
    call("teleport_back_to_lobby"); task.wait(10)
    pcall(function() TP:Teleport(LOBBY_ID, LP) end); task.wait(15)
end

local function isFree(pos, taken)
    for _, other in ipairs(taken) do
        local d = other - pos
        if Vector3.new(d.X, 0, d.Z).Magnitude < 2.5 then return false end
    end
    return true
end

local function hasFarm()
    for _, on in pairs(cfg.farm) do
        if on then return true end
    end
    return false
end

task.spawn(function()
    task.wait(8)
    if inLobby() then
        local i = 0
        while inLobby() do
            if cfg.join then
                status = "กำลังเข้าด่าน"
                i = i % 4 + 1
                local lobby = "_lobbytemplategreen" .. i
                call("request_join_lobby", lobby); task.wait(2)
                call("request_lock_level", lobby, LEVEL, true, DIFF); task.wait(2)
                call("request_start_game", lobby); task.wait(22)
            else
                status = "ปิดเข้าด่านอัตโนมัติอยู่"
                task.wait(2)
            end
        end
        return
    end

    session.rounds += 1
    writeJson(SES_FILE, session)

    local team, lanes, spots, farmSpots = {}, getLanes(), {}, {}
    local placed, fails, farmUnits = {}, {}, {}
    local waitUntil, misses = {}, {}
    local oriented, turn, lastFarmPos = false, 0, nil
    local lastWave, lastChange, lastScan, lastSkip = -1, os.clock(), -30, 0
    local lastPlaced = os.clock()

    local function nextUnit()
        local best, bestScore
        for _, u in ipairs(team) do
            local n = placed[u.slot] or 0
            if n < maxFor(u.slot) then
                local score = n * 100 + (cfg.farm[tostring(u.slot)] and 0 or 10)
                    + (fails[u.slot] or 0)
                if not bestScore or score < bestScore then best, bestScore = u, score end
            end
        end
        return best
    end

    local function tryPlace(u)
        local isFarm = cfg.farm[tostring(u.slot)]
        local before, taken = {}, {}
        for _, m in ipairs(units(true)) do
            before[m] = true
            local root = m:FindFirstChild("HumanoidRootPart")
            if root then table.insert(taken, root.Position) end
        end
        local free = {}
        for _, pos in ipairs(isFarm and farmSpots or spots) do
            if isFree(pos, taken) then table.insert(free, pos) end
            if not isFarm and #free >= 12 then break end
        end
        if #free == 0 then
            warn("[Viozxy] ไม่มีจุดว่างสำหรับช่อง " .. u.slot)
            return
        end
        local tries = fails[u.slot] or 0
        local pos
        if isFarm then
            if lastFarmPos then
                table.sort(free, function(a, b)
                    return (a - lastFarmPos).Magnitude < (b - lastFarmPos).Magnitude
                end)
            end
            pos = free[math.floor(tries / 2) % #free + 1]
        else
            turn += 1
            pos = free[math.floor(turn / 2) % #free + 1]
        end
        call("spawn_unit", u.id, CFrame.new(pos))
        task.wait(0.6)
        for _, m in ipairs(units(true)) do
            if not before[m] then
                placed[u.slot] = (placed[u.slot] or 0) + 1
                slotUnits[m] = u.slot
                fails[u.slot] = 0
                lastPlaced = os.clock()
                if isFarm then
                    farmUnits[m] = true
                    lastFarmPos = pos
                end
                return
            end
        end
        fails[u.slot] = tries + 1
        if (tries + 1) % 6 == 0 then
            warn("[Viozxy] ช่อง " .. u.slot .. " วางไม่ติด " .. (tries + 1) .. " ครั้ง")
        end
    end

    -- อัปทีละ 1 ตัวต่อรอบ ตัวเงินก่อน
    local function upgradeOne()
        local now, pick = os.clock(), nil
        for _, m in ipairs(units(true)) do
            local readyAt = waitUntil[m] or 0
            if readyAt <= now then
                local better = not pick
                    or (farmUnits[m] and not farmUnits[pick])
                    or (farmUnits[m] == farmUnits[pick] and readyAt < (waitUntil[pick] or 0))
                if better then pick = m end
            end
        end
        if not pick then return end
        local before = statValue(pick, "upgrade")
        call("upgrade_unit_ingame", pick)
        task.wait(0.35)
        if before == nil or statValue(pick, "upgrade") ~= before then
            misses[pick] = 0
            waitUntil[pick] = os.clock()
        else
            misses[pick] = (misses[pick] or 0) + 1
            waitUntil[pick] = os.clock() + (misses[pick] >= 5 and 20 or 3)
        end
    end

    local function everySlotPlaced()
        for _, u in ipairs(team) do
            if maxFor(u.slot) > 0 and (placed[u.slot] or 0) == 0 then return false end
        end
        return #team > 0
    end

    while true do
        local w = wave()
        if w < lastWave then
            table.clear(placed)
            table.clear(fails)
            table.clear(farmUnits)
            table.clear(slotUnits)
            table.clear(waitUntil)
            table.clear(misses)
            lastFarmPos, turn, lastPlaced = nil, 0, os.clock()
            session.rounds += 1
            writeJson(SES_FILE, session)
        end
        if w ~= lastWave then lastWave, lastChange = w, os.clock() end
        if cfg.leave and (w >= LEAVE_WAVE or os.clock() - lastChange > 300) then
            leave()
        elseif w == 0 then
            status = "รอเริ่มด่าน"
            if cfg.start then call("vote_start") end
            lastPlaced = os.clock()
        else
            if cfg.start and os.clock() - lastSkip > 5 then
                lastSkip = os.clock()
                call("vote_wave_skip")
            end
            if #lanes == 0 then lanes = getLanes() end
            if not oriented then
                local enemy = units(false)[1]
                local root = enemy and enemy:FindFirstChild("HumanoidRootPart")
                if root and #lanes > 0 then
                    if w == 1 then orient(lanes, root.Position) end
                    oriented = true
                elseif w >= 2 and #lanes > 0 then
                    warn("[Viozxy] หามอนไม่เจอ ใช้ทิศทางเริ่มต้นของเลน")
                    oriented = true
                end
            end
            if oriented then
                if #spots == 0 then spots = buildSpots(lanes) end
                if #farmSpots == 0 then farmSpots = buildFarmSpots(lanes) end
                if #team == 0 and os.clock() - lastScan > 20 then
                    team, lastScan = equipped(), os.clock()
                end
            end

            local pending = oriented and nextUnit()
            if cfg.place and pending then
                local hint = ""
                if cfg.farm[tostring(pending.slot)] then
                    hint = " (ตัวเงิน)"
                elseif not hasFarm() then
                    hint = " | ยังไม่ได้เลือกตัวเงิน!"
                end
                status = "กำลังวางตัวช่อง " .. pending.slot .. hint
                tryPlace(pending)
            end

            local stalled = os.clock() - lastPlaced
            local ready = not cfg.place or (oriented and #team > 0 and not pending)
                or (everySlotPlaced() and stalled > 40) or stalled > 90
            if cfg.upgrade and ready then
                status = "กำลังอัปเกรด"
                upgradeOne()
            end
        end
        task.wait(0.4)
    end
end)
---------------- Auto Replay ----------------
task.spawn(function()
    while true do
        local data = workspace:FindFirstChild("_DATA")
        local done = data and data:FindFirstChild("GameFinished")
        if cfg.replay and not inLobby() and done and done.Value then
            status = "เกมจบ กำลังโหวต Replay"
            call("set_game_finished_vote", "replay")
            task.wait(8)
        end
        task.wait(2)
    end
end)

---------------- กันค้าง: อยู่ในด่านครบเวลา ให้รีจอย ----------------
task.spawn(function()
    task.wait(10)
    if inLobby() then return end
    local started = os.clock()
    while true do
        if wave() == 0 then started = os.clock() end
        if cfg.leave and os.clock() - started >= REJOIN_AFTER then
            status = "ครบเวลาแล้ว กำลังรีจอย"
            warn("[Viozxy] อยู่ในด่านเกินเวลา กำลังรีจอย")
            leave()
        else
            task.wait(5)
        end
    end
end)

---------------- แจ้งเตือน: ค้างในล็อบบี้ ----------------
task.spawn(function()
    task.wait(10)
    if not inLobby() then return end
    task.wait(120)
    if inLobby() and cfg.join then
        post({ content = "⚠️ ค้างในล็อบบี้เกิน 2 นาที เข้ามาเช็กหน่อย" })
    end
end)

---------------- รายงานผลทาง Webhook ----------------
task.spawn(function()
    local FILE = "viozxy_hook_" .. LP.UserId .. ".json"
    local TOTAL = "viozxy_total_" .. LP.UserId .. ".json"

    local function field(name, value)
        return { name = name, value = "**" .. value .. "**", inline = true }
    end

    task.wait(5)
    local t0 = os.clock()
    while not gems() and os.clock() - t0 < 30 do task.wait(1) end

    if not inLobby() then
        local run = { start = os.time(), gems = gems(), wave = 0 }
        while true do
            run.wave, run.finish = wave(), os.time()
            writeJson(FILE, run)
            task.wait(3)
        end
    end

    local run = readJson(FILE)
    if not run.start or not hookUrl() then return end
    task.wait(2)
    local now = gems()
    local gain = now and run.gems and now - run.gems
    local sec = (run.finish or os.time()) - run.start

    local total = readJson(TOTAL)
    if not total.since or os.time() - (total.last or 0) > 900 then
        total = { since = run.start, rounds = 0, gems = 0 }
    end
    total.rounds += 1
    total.gems += gain or 0
    total.last = os.time()
    writeJson(TOTAL, total)

    local payload = { username = BRAND, embeds = { {
        title = "⚔️ " .. BRAND .. " | จบรอบแล้ว!",
        description = "👤 ||" .. LP.Name .. "||  •  🗺️ ไททัน Infinite",
        color = 11106559,
        fields = {
            field("💎 เพชรรอบนี้", "+" .. comma(gain)),
            field("🏦 เพชรทั้งหมด", comma(now)),
            field("🌊 เวฟ", tostring(run.wave or "?")),
            field("⏱️ เวลา", string.format("%d:%02d", math.floor(sec / 60), sec % 60)),
            field("🔁 รอบที่", comma(total.rounds)),
        },
        thumbnail = { url = IMG .. "logo.png" },
        image = { url = IMG .. "banner.gif" },
        footer = { text = BRAND .. " • สะสม " .. comma(total.gems) .. " เพชร" },
        timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ"),
    } } }

    for _ = 1, 3 do
        if post(payload) then writeJson(FILE, {}); break end
        task.wait(5)
    end
end)
---------------- Anti-AFK ----------------
do
    local VirtualUser = game:GetService("VirtualUser")
    LP.Idled:Connect(function()
        if not cfg.antiafk then return end
        local ok, err = pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new())
        end)
        if not ok then warn("[Viozxy] Anti-AFK: " .. tostring(err)) end
    end)
end
