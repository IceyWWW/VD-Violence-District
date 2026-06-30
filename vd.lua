--[[

                                                                                                        
                                                                                                    
                                                                                                    
                                                                                                    
                                             ###############    ############                        
                                        #########+++---+##########--------+###                      
                           ###      #####+----------------------#####+------+###                    
                      ###############-------------------------------####------###                   
                    ###----------###-----------------------------------###-----##                   
                  ###--------------+#------------------------------------###---###                  
                 ###------------------------------------------------------+##---##                  
                 ##---------++----------------------------------------------##-+##                  
                ###------+++-.++---------------------------------------------#####                  
                ###------+-..+++----------------------------------------------###                   
                ###------++.++------------------------------------------------+##                   
                 ##--------+---------------------------------------------------###                  
                 ###------------------------------------------------------------##                  
                  ###+----------------------------------------------------------###                 
                   ####---------------------------------------+-----------------###                 
                   ###--+------------------------------------####---------------+##                 
                   ##+--------------------####-----.......---####----------------##                 
                   ###--------------------####----..-##+...--------------------+++++                
                   ###---------------------##+---..-+++++-..---------------++++++++++++             
                    ##-------------------------++++++++++++++++----------+++---------++++           
                    ##+----------------------++++------------+++++-----+++------....---+++          
                    ###---------------------+++-----------------++++-+++-------.......---++         
                     ###-------------------++---------------------+++++----------......--+++        
                      ##+-----------------++------------------------+-------------....----++        
                       ##----------------+++----------------------------------------------+++       
                        ##+--------------++---------------------------------------------.-+++       
                ++++++++ ###-------------++------------------------------------------.--+#+++       
              ++++----+++  ###-----------++------------------------------------------##########     
              ++--.....+++   ###---------+++----+#+---------------------------------###------###    
      ++++++++++----..-+++      ####-##---++##########-----------------------------##--------+##    
     +++---------------+++          ###---###+----#+-###--------------------------##---------###    
    +++----------------+++          ##---##-----------###------------------------+##---------###    
    +++---------------+++          ###----------------###------------------------+##--------###     
     +++------------.+++          ###---------------+--##-------------------------###------###      
      ++++----------+++           ##+-----------------###---------------------------#########       
        +++++++----+++         #####-----------------###---------------------------+++####          
            ++++++++          ##+###---------------+##+--------------------------+++                
                              ##-##+-------------+##+++++++-------------------++++                  
                              ##--##-----------+#+-------++++++++----------+++++                    
                              ###++#+-------------------------+++++++++++++++                       
                                ######-----------------------------------+##                        
                                     ##+----------------------------------##                        
                                      ##-----------------------------#---###                        
                                      ##--------------+#####+----------####                         
                                      ###--------------+###-----------####                          
                                       ##---------------#######----#####                            
                                       ##+-------+----#-##    #######                               
                                        ##-------#----####                                          
                                         ################                                           
                                               #####                                                
                                                                                                    
kyri reworked this script <3

]]

if _G.VDLoaded then return end
_G.VDLoaded = true

local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")
local RepStore   = game:GetService("ReplicatedStorage")
local UIS        = game:GetService("UserInputService")
local Lighting   = game:GetService("Lighting")
local lp         = Players.LocalPlayer

local isMobile = UIS.TouchEnabled and not UIS.KeyboardEnabled

local KyriLib = loadstring(game:HttpGet("https://raw.githubusercontent.com/Justanewplayer19/KyriLib/refs/heads/main/source.lua"))()
local w = KyriLib.new("Violence District", {
    GameName = "ViolenceDistrict",
    AutoLoad = "default"
})

local espTab  = w:tab("ESP",       "eye")
local gameTab = w:tab("Gameplay",  "sword")
local tpTab   = w:tab("Teleport",  "map-pin")
local setTab  = w:tab("Adjustments", "settings")

local running    = true
local tpDebounce = false
local lastAttack = 0
local espConn, leaveConn, attackConn
local highlights, billboards = {}, {}
local lastESPUpdate = 0
local mobileUI

local espCache = {
    generators = {},
    gates      = {},
    hooks      = {},
    pallets    = {},
    windows    = {},
    pumpkins   = {},
}
local cacheConns = {}

local function buildESPCache()
    for _, c in ipairs(cacheConns) do pcall(function() c:Disconnect() end) end
    cacheConns = {}
    for k in pairs(espCache) do espCache[k] = {} end

    local map = workspace:FindFirstChild("Map")
    if not map then return end

    local nameMap = {
        Generator  = "generators",
        Gate       = "gates",
        Hook       = "hooks",
        Palletwrong = "pallets",
        Window     = "windows",
    }

    for _, obj in ipairs(map:GetDescendants()) do
        if obj:IsA("Model") then
            local bucket = nameMap[obj.Name]
            if bucket then table.insert(espCache[bucket], obj) end
            if obj.Name:find("Pumpkin") then table.insert(espCache.pumpkins, obj) end
        end
    end

    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj:IsA("Model") and obj.Name == "Window" then
            table.insert(espCache.windows, obj)
        end
    end

    local function onAdded(obj)
        task.wait()
        if not obj:IsA("Model") then return end
        local bucket = nameMap[obj.Name]
        if bucket then table.insert(espCache[bucket], obj) end
        if obj.Name:find("Pumpkin") then table.insert(espCache.pumpkins, obj) end
    end

    local function onRemoved(obj)
        for k, list in pairs(espCache) do
            for i = #list, 1, -1 do
                if list[i] == obj then table.remove(list, i) end
            end
        end
    end

    table.insert(cacheConns, map.DescendantAdded:Connect(onAdded))
    table.insert(cacheConns, map.DescendantRemoving:Connect(onRemoved))
end

local cfg = {
    killerEsp    = false,
    survivorEsp  = false,
    genEsp       = false,
    gateEsp      = false,
    hookEsp      = false,
    closestHook  = false,
    palletEsp    = false,
    windowEsp    = false,
    pumpkinEsp   = false,
    showDist     = true,
    maxDist      = 500,
    updateRate   = 0.5,
    maxEsp       = isMobile and 50 or 100,
    autoGen      = false,
    genMode      = "great",
    autoLeave    = false,
    leaveKey     = Enum.KeyCode.Q,
    leaveDist    = 15,
    autoAttack   = false,
    attackRange  = 10,
    safeTp       = true,
    tpOffset     = 3,
    tpDelay      = 0.1,
    noParticles  = false,
    lowGfx       = false,
    noShadows    = false,
    lowRender    = false,
    distCull     = true,
}

local function char()   return lp.Character end
local function hrp()    local c = char() return c and c:FindFirstChild("HumanoidRootPart") end
local function getMap() return workspace:FindFirstChild("Map") end
local function isKiller()   return lp.Team and lp.Team.Name == "Killer" end
local function isSurvivor() return lp.Team and lp.Team.Name == "Survivors" end
local function valid(i) return i and i.Parent ~= nil end

local function notify(title, text, dur)
    w:notify(title, text, dur or 2)
end

local function addHighlight(obj, color)
    if not valid(obj) or highlights[obj] then return end
    local h = Instance.new("Highlight")
    h.Name            = "VDH"
    h.Adornee         = obj
    h.FillColor        = color
    h.OutlineColor     = color
    h.FillTransparency = 0.5
    h.OutlineTransparency = 0
    h.Parent          = obj
    highlights[obj]   = h
end

local function removeHighlight(obj)
    if highlights[obj] then
        pcall(function() highlights[obj]:Destroy() end)
        highlights[obj] = nil
    end
    local h = obj:FindFirstChild("VDH")
    if h then pcall(function() h:Destroy() end) end
end

local function addLabel(obj, text, color)
    if not valid(obj) then return end
    local r = hrp()
    if not r then return end
    local part = obj:IsA("Model") and obj:FindFirstChildWhichIsA("BasePart")
        or (obj:IsA("BasePart") and obj)
    if not part then return end
    local dist = (r.Position - part.Position).Magnitude
    if cfg.distCull and dist > cfg.maxDist then
        if billboards[obj] then pcall(function() billboards[obj]:Destroy() end) billboards[obj] = nil end
        return
    end
    local displayText = cfg.showDist and string.format("%s\n%.0fm", text, dist) or text
    if billboards[obj] and valid(billboards[obj]) then
        local lbl = billboards[obj]:FindFirstChild("L")
        if lbl then lbl.Text = displayText end
        return
    end
    local bb = Instance.new("BillboardGui")
    bb.Size         = UDim2.new(0, 200, 0, 50)
    bb.AlwaysOnTop  = true
    bb.StudsOffset  = Vector3.new(0, 3, 0)
    bb.Adornee      = part
    bb.Parent       = obj
    local lbl = Instance.new("TextLabel")
    lbl.Name                  = "L"
    lbl.Size                  = UDim2.new(1, 0, 1, 0)
    lbl.BackgroundTransparency = 1
    lbl.TextColor3            = color
    lbl.TextStrokeColor3      = Color3.new(0, 0, 0)
    lbl.TextStrokeTransparency = 0
    lbl.Font                  = Enum.Font.GothamBold
    lbl.TextScaled            = true
    lbl.Text                  = displayText
    lbl.Parent                = bb
    billboards[obj] = bb
end

local function removeLabel(obj)
    if billboards[obj] then
        pcall(function() billboards[obj]:Destroy() end)
        billboards[obj] = nil
    end
end

local function clearESP()
    for obj in pairs(highlights) do removeHighlight(obj) end
    for obj in pairs(billboards) do removeLabel(obj) end
    highlights, billboards = {}, {}
end

local function updateESP()
    if not running then return end
    local now = tick()
    if now - lastESPUpdate < cfg.updateRate then return end
    lastESPUpdate = now

    local count = 0
    for obj, h in pairs(highlights) do
        if not valid(obj) or not valid(h) then highlights[obj] = nil else count += 1 end
    end
    for obj, g in pairs(billboards) do
        if not valid(obj) or not valid(g) then billboards[obj] = nil end
    end
    if count >= cfg.maxEsp then return end

    local r = hrp()

    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= lp and p.Character and p.Team then
            local team = p.Team.Name
            if team == "Killer" and cfg.killerEsp then
                addHighlight(p.Character, Color3.fromRGB(255, 0, 0))
                addLabel(p.Character, p.Name .. " [KILLER]", Color3.fromRGB(255, 0, 0))
            elseif team == "Survivors" and cfg.survivorEsp then
                addHighlight(p.Character, Color3.fromRGB(0, 255, 0))
                addLabel(p.Character, p.Name .. " [SURV]", Color3.fromRGB(0, 255, 0))
            else
                removeHighlight(p.Character)
                removeLabel(p.Character)
            end
        end
    end

    if cfg.genEsp then
        for _, obj in ipairs(espCache.generators) do
            if valid(obj) then addHighlight(obj, Color3.fromRGB(203, 132, 66)) addLabel(obj, "Generator", Color3.fromRGB(203, 132, 66)) end
        end
    end

    if cfg.gateEsp then
        for _, obj in ipairs(espCache.gates) do
            if valid(obj) then addHighlight(obj, Color3.fromRGB(255, 255, 255)) addLabel(obj, "Gate", Color3.fromRGB(255, 255, 255)) end
        end
    end

    if cfg.palletEsp then
        for _, obj in ipairs(espCache.pallets) do
            if valid(obj) then addHighlight(obj, Color3.fromRGB(255, 255, 0)) addLabel(obj, "Pallet", Color3.fromRGB(255, 255, 0)) end
        end
    end

    if cfg.hookEsp then
        if cfg.closestHook and r then
            local best, bestDist = nil, math.huge
            for _, obj in ipairs(espCache.hooks) do
                if valid(obj) then
                    local part = obj:FindFirstChildWhichIsA("BasePart")
                    if part then
                        local d = (part.Position - r.Position).Magnitude
                        if d < bestDist then bestDist = d best = obj end
                    end
                end
            end
            for _, obj in ipairs(espCache.hooks) do
                if valid(obj) then
                    removeHighlight(obj) removeLabel(obj)
                    if obj:FindFirstChild("Model") then
                        for _, p in ipairs(obj.Model:GetDescendants()) do
                            if p:IsA("MeshPart") then removeHighlight(p) end
                        end
                    end
                end
            end
            if best then
                if best:FindFirstChild("Model") then
                    for _, p in ipairs(best.Model:GetDescendants()) do
                        if p:IsA("MeshPart") then addHighlight(p, Color3.fromRGB(255, 255, 0)) end
                    end
                end
                addLabel(best, "CLOSEST HOOK", Color3.fromRGB(255, 255, 0))
            end
        else
            for _, obj in ipairs(espCache.hooks) do
                if valid(obj) then
                    if obj:FindFirstChild("Model") then
                        for _, part in ipairs(obj.Model:GetDescendants()) do
                            if part:IsA("MeshPart") then addHighlight(part, Color3.fromRGB(255, 0, 0)) end
                        end
                    end
                    addLabel(obj, "Hook", Color3.fromRGB(255, 0, 0))
                end
            end
        end
    end

    if cfg.windowEsp then
        for _, obj in ipairs(espCache.windows) do
            if valid(obj) then addHighlight(obj, Color3.fromRGB(173, 216, 230)) addLabel(obj, "Window", Color3.fromRGB(173, 216, 230)) end
        end
    end

    if cfg.pumpkinEsp then
        for _, obj in ipairs(espCache.pumpkins) do
            if valid(obj) then addHighlight(obj, Color3.fromRGB(255, 140, 0)) addLabel(obj, "Pumpkin", Color3.fromRGB(255, 140, 0)) end
        end
    end
end

local function startESP()
    if espConn then return end
    buildESPCache()
    espConn = RunService.Heartbeat:Connect(updateESP)
end

local function stopESP()
    if espConn then espConn:Disconnect() espConn = nil end
    for _, c in ipairs(cacheConns) do pcall(function() c:Disconnect() end) end
    cacheConns = {}
    clearESP()
end

local function teleport(cf, offset)
    local r = hrp()
    if not r then notify("error", "no character") return false end
    offset = offset or Vector3.new(0, cfg.tpOffset, 0)
    if cfg.safeTp then
        for _, p in ipairs(char():GetDescendants()) do
            if p:IsA("BasePart") then p.CanCollide = false end
        end
    end
    r.CFrame = cf + offset
    if cfg.safeTp then
        task.delay(0.5, function()
            if not char() then return end
            for _, p in ipairs(char():GetDescendants()) do
                if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then p.CanCollide = true end
            end
        end)
    end
    return true
end

local function debounceTp(cf, offset)
    if tpDebounce then notify("cooldown", "wait before teleporting") return false end
    tpDebounce = true
    local ok = teleport(cf, offset)
    task.delay(0.5, function() tpDebounce = false end)
    return ok
end

local function getGenerators()
    local list = {}
    local map = getMap()
    if not map then return list end
    local r = hrp()
    for _, obj in ipairs(map:GetDescendants()) do
        if obj:IsA("Model") and obj.Name == "Generator" then
            local part = obj:FindFirstChildWhichIsA("BasePart")
            if part then
                table.insert(list, {
                    model = obj, part = part,
                    dist = r and (part.Position - r.Position).Magnitude or 0
                })
            end
        end
    end
    if r then table.sort(list, function(a, b) return a.dist < b.dist end) end
    return list
end

local function leaveGenerator()
    local r = hrp()
    local map = getMap()
    if not r or not map then return end
    local best, bestDist = nil, math.huge
    for _, obj in ipairs(map:GetDescendants()) do
        if obj:IsA("Model") and obj.Name == "Generator" then
            local part = obj:FindFirstChildWhichIsA("BasePart")
            if part then
                local d = (part.Position - r.Position).Magnitude
                if d < bestDist then bestDist = d best = part end
            end
        end
    end
    if not best or bestDist > cfg.leaveDist then notify("not near", "no generator nearby") return end
    local dir = (r.Position - best.Position).Unit
    local escape = r.Position + dir * (cfg.leaveDist + 15)
    teleport(CFrame.new(escape, escape + r.CFrame.LookVector), Vector3.new(0, 2, 0))
    notify("escaped", "moved away from generator")
end

local function applyPerf()
    if cfg.noParticles then
        for _, obj in ipairs(workspace:GetDescendants()) do
            if obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Beam") then obj.Enabled = false end
        end
    end
    if cfg.lowGfx then pcall(function() settings().Rendering.QualityLevel = Enum.QualityLevel.Level01 end) end
    if cfg.noShadows then Lighting.GlobalShadows = false end
    if cfg.lowRender then
        pcall(function()
            workspace.StreamingEnabled = true
            workspace.StreamingMinRadius = 32
            workspace.StreamingTargetRadius = 64
        end)
    end
end

local function resetPerf()
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Beam") then obj.Enabled = true end
    end
    pcall(function() settings().Rendering.QualityLevel = Enum.QualityLevel.Automatic end)
    Lighting.GlobalShadows = true
    Lighting.FogEnd = 100000
end

local function startAutoAttack()
    if attackConn then return end
    if not isKiller() then notify("error", "must be killer") return end
    attackConn = RunService.Heartbeat:Connect(function()
        if not cfg.autoAttack then return end
        local now = tick()
        if now - lastAttack < 0.3 then return end
        lastAttack = now
        local r = hrp()
        if not r then return end
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= lp and p.Team and p.Team.Name == "Survivors" and p.Character then
                local tr = p.Character:FindFirstChild("HumanoidRootPart")
                if tr and (tr.Position - r.Position).Magnitude <= cfg.attackRange then
                    pcall(function()
                        local rem = RepStore:FindFirstChild("Remotes")
                        if rem and rem:FindFirstChild("Attacks") and rem.Attacks:FindFirstChild("BasicAttack") then
                            rem.Attacks.BasicAttack:FireServer(false)
                        end
                    end)
                    break
                end
            end
        end
    end)
end

local function stopAutoAttack()
    if attackConn then attackConn:Disconnect() attackConn = nil end
end

local function createMobileButtons()
    if not isMobile or mobileUI then return end
    local sg = Instance.new("ScreenGui")
    sg.Name = "VDMobile"
    sg.ResetOnSpawn = false

    local function makeBtn(text, color, pos, cb)
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(0, 80, 0, 80)
        btn.Position = pos
        btn.BackgroundColor3 = color
        btn.BackgroundTransparency = 0.3
        btn.Text = text
        btn.TextColor3 = Color3.new(1, 1, 1)
        btn.TextScaled = true
        btn.Font = Enum.Font.GothamBold
        btn.Parent = sg
        Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 10)
        btn.MouseButton1Click:Connect(cb)
    end

    makeBtn("LEAVE", Color3.fromRGB(255, 100, 100), UDim2.new(1, -100, 0.5, -90), leaveGenerator)
    makeBtn("TP GEN", Color3.fromRGB(100, 150, 255), UDim2.new(1, -100, 0.5, 10), function()
        local gens = getGenerators()
        if #gens > 0 then debounceTp(gens[1].part.CFrame) notify("teleported", "closest generator") end
    end)

    sg.Parent = lp:WaitForChild("PlayerGui")
    mobileUI = sg
end

local function unload()
    running = false
    _G.VDLoaded = nil
    stopESP()
    stopAutoAttack()
    if leaveConn then leaveConn:Disconnect() end
    resetPerf()
    if mobileUI then mobileUI:Destroy() end
    w:destroy()
end

espTab:section("players")
espTab:toggle("killer esp", false, function(v) cfg.killerEsp = v if v then startESP() end end, "killer_esp")
espTab:toggle("survivor esp", false, function(v) cfg.survivorEsp = v if v then startESP() end end, "surv_esp")

espTab:section("objects")
espTab:toggle("generator esp", false, function(v) cfg.genEsp = v if v then startESP() end end, "gen_esp")
espTab:toggle("gate esp", false, function(v) cfg.gateEsp = v if v then startESP() end end, "gate_esp")
espTab:toggle("hook esp", false, function(v) cfg.hookEsp = v if v then startESP() end end, "hook_esp")
espTab:toggle("closest hook only", false, function(v) cfg.closestHook = v end, "close_hook")
espTab:toggle("pallet esp", false, function(v) cfg.palletEsp = v if v then startESP() end end, "pallet_esp")
espTab:toggle("window esp", false, function(v) cfg.windowEsp = v if v then startESP() end end, "window_esp")
espTab:toggle("pumpkin esp", false, function(v) cfg.pumpkinEsp = v if v then startESP() end end, "pump_esp")

espTab:section("settings")
espTab:toggle("show distance", true, function(v) cfg.showDist = v end, "show_dist")
espTab:slider("max distance", 100, 1000, 500, function(v) cfg.maxDist = v end, "max_dist", 50)
espTab:slider("update rate", 0.1, 2, 0.5, function(v) cfg.updateRate = v end, "upd_rate", 0.1)
espTab:slider("max esp objects", 25, 200, isMobile and 50 or 100, function(v) cfg.maxEsp = v end, "max_esp", 25)

gameTab:section("auto generator")
gameTab:toggle("auto complete generators", false, function(v)
    cfg.autoGen = v
    notify("auto generator", v and "enabled" or "disabled")
end, "auto_gen")
gameTab:dropdown("generator mode", {"great (fast)", "normal (slow)"}, "great (fast)", function(v)
    cfg.genMode = v == "great (fast)" and "great" or "normal"
end, "gen_mode")

gameTab:section("quick escape")
gameTab:toggle("auto leave generator", false, function(v)
    cfg.autoLeave = v
    if v then
        leaveConn = UIS.InputBegan:Connect(function(inp, gp)
            if gp then return end
            if inp.KeyCode == cfg.leaveKey then leaveGenerator() end
        end)
        notify("auto leave", "press " .. cfg.leaveKey.Name .. " near a generator", 3)
    else
        if leaveConn then leaveConn:Disconnect() leaveConn = nil end
    end
end, "auto_leave")
gameTab:keybind("leave keybind", "Q", false, function() leaveGenerator() end, "leave_key")
gameTab:slider("detection range", 5, 30, 15, function(v) cfg.leaveDist = v end, "leave_dist", 1)
gameTab:button("leave generator now", leaveGenerator)

gameTab:section("manual")
gameTab:button("complete all generators", function()
    local map = getMap()
    if not map then notify("error", "map not found") return end
    local done = 0
    pcall(function()
        local rem = RepStore:FindFirstChild("Remotes")
        if not rem then return end
        local genRem = rem:FindFirstChild("Generator")
        if not genRem then return end
        local repair = genRem:FindFirstChild("RepairEvent")
        local skill  = genRem:FindFirstChild("SkillCheckResultEvent")
        if not repair or not skill then return end
        for _, obj in ipairs(map:GetDescendants()) do
            if obj:IsA("Model") and obj.Name == "Generator" then
                for _, pt in ipairs(obj:GetChildren()) do
                    if pt.Name:find("GeneratorPoint") then
                        pcall(function()
                            for _ = 1, 10 do
                                repair:FireServer(pt, true)
                                skill:FireServer("success", 1, obj, pt)
                            end
                            done += 1
                        end)
                    end
                end
            end
        end
    end)
    notify(done > 0 and "done" or "failed", done > 0 and done .. " generator(s) completed" or "generators not found", 3)
end)

gameTab:section("killer")
gameTab:toggle("auto attack survivors", false, function(v)
    cfg.autoAttack = v
    if v then startAutoAttack() else stopAutoAttack() end
end, "auto_atk")
gameTab:slider("attack range", 5, 20, 10, function(v) cfg.attackRange = v end, "atk_range", 1)
gameTab:button("activate killer power", function()
    pcall(function()
        local rem = RepStore:FindFirstChild("Remotes")
        if not rem then return end
        local kf = rem:FindFirstChild("Killers") and rem.Killers:FindFirstChild("Killer")
        if not kf then return end
        local ap = kf:FindFirstChild("ActivatePower")
        if ap then ap:FireServer() notify("power", "killer power activated") end
    end)
end)
gameTab:button("basic attack", function()
    pcall(function()
        local rem = RepStore:FindFirstChild("Remotes")
        if not rem then return end
        local ba = rem:FindFirstChild("Attacks") and rem.Attacks:FindFirstChild("BasicAttack")
        if ba then ba:FireServer(false) notify("attack", "basic attack fired") end
    end)
end)

tpTab:section("generators")
tpTab:button("tp closest generator", function()
    local gens = getGenerators()
    if #gens == 0 then notify("not found", "no generators") return end
    if debounceTp(gens[1].part.CFrame) then notify("teleported", string.format("closest gen (%.0fm)", gens[1].dist)) end
end)
tpTab:button("tp farthest generator", function()
    local gens = getGenerators()
    if #gens == 0 then notify("not found", "no generators") return end
    if debounceTp(gens[#gens].part.CFrame) then notify("teleported", string.format("farthest gen (%.0fm)", gens[#gens].dist)) end
end)
tpTab:button("tp through all generators", function()
    local gens = getGenerators()
    if #gens == 0 then notify("not found", "no generators") return end
    task.spawn(function()
        for i, gen in ipairs(gens) do
            if not running or not hrp() then break end
            teleport(gen.part.CFrame)
            notify("generator " .. i, string.format("%d/%d (%.0fm)", i, #gens, gen.dist), 1)
            task.wait(cfg.tpDelay)
        end
        notify("done", "visited all generators")
    end)
end)

tpTab:section("other")
tpTab:button("tp nearest gate", function()
    local r = hrp()
    local map = getMap()
    if not r or not map then notify("error", "character or map not found") return end
    local best, bestDist = nil, math.huge
    for _, obj in ipairs(map:GetDescendants()) do
        if obj:IsA("Model") and obj.Name == "Gate" then
            local part = obj:FindFirstChildWhichIsA("BasePart")
            if part then
                local d = (part.Position - r.Position).Magnitude
                if d < bestDist then bestDist = d best = part end
            end
        end
    end
    if best then debounceTp(best.CFrame) notify("teleported", string.format("gate (%.0fm)", bestDist))
    else notify("not found", "no gates") end
end)
tpTab:button("escape game (survivor)", function()
    if not isSurvivor() then notify("error", "survivors only") return end
    local r = hrp()
    local map = getMap()
    if not r or not map then notify("error", "character or map not found") return end
    local gate
    for _, obj in ipairs(map:GetDescendants()) do
        if obj:IsA("Model") and obj.Name == "Gate" then gate = obj break end
    end
    if not gate then notify("not found", "no gates") return end
    local zone = gate:FindFirstChild("Escape") or gate:FindFirstChildWhichIsA("BasePart")
    if not zone then notify("error", "no escape zone") return end
    debounceTp(zone.CFrame, Vector3.new(0, 5, 0))
    task.wait(0.5)
    pcall(function()
        local rem = RepStore:FindFirstChild("Remotes")
        if not rem then return end
        local esc = rem:FindFirstChild("Gate") and rem.Gate:FindFirstChild("Escape")
        if esc then esc:FireServer() end
    end)
    notify("escape", "at exit gate, walk through", 3)
end)

tpTab:section("settings")
tpTab:slider("height offset", 0, 10, 3, function(v) cfg.tpOffset = v end, "tp_offset", 1)
tpTab:slider("multi-tp delay", 0.1, 5, 0.1, function(v) cfg.tpDelay = v end, "tp_delay", 0.1)
tpTab:toggle("safe teleport", true, function(v) cfg.safeTp = v end, "safe_tp")

setTab:section("performance")
setTab:toggle("disable particles", false, function(v) cfg.noParticles = v applyPerf() end, "no_particles")
setTab:toggle("lower graphics", false, function(v) cfg.lowGfx = v applyPerf() end, "low_gfx")
setTab:toggle("disable shadows", false, function(v) cfg.noShadows = v applyPerf() end, "no_shadows")
setTab:toggle("reduce render distance", false, function(v) cfg.lowRender = v applyPerf() end, "low_render")
setTab:toggle("distance culling", true, function(v) cfg.distCull = v end, "dist_cull")
setTab:button("apply all boosts", function()
    cfg.noParticles = true cfg.lowGfx = true cfg.noShadows = true cfg.lowRender = true cfg.distCull = true
    applyPerf()
    notify("performance", "all boosts applied")
end)
setTab:button("reset performance", function()
    cfg.noParticles = false cfg.lowGfx = false cfg.noShadows = false cfg.lowRender = false
    resetPerf()
    notify("performance", "reset to default")
end)

setTab:section("esp controls")
setTab:button("clear all esp", function() clearESP() notify("cleared", "esp cleared") end)
setTab:button("refresh esp", function() clearESP() lastESPUpdate = 0 updateESP() notify("refreshed", "esp refreshed") end)

setTab:section("script")
setTab:button("unload", unload)

task.spawn(function()
    local repair, skill
    while running do
        task.wait(0.2)
        if cfg.autoGen then
            pcall(function()
                if not repair or not skill then
                    local rem = RepStore:FindFirstChild("Remotes")
                    if not rem then return end
                    local genRem = rem:FindFirstChild("Generator")
                    if not genRem then return end
                    repair = genRem:FindFirstChild("RepairEvent")
                    skill  = genRem:FindFirstChild("SkillCheckResultEvent")
                end
                if not repair or not skill then return end
                local map = getMap()
                if not map then return end
                local isGreat = cfg.genMode == "great"
                for _, obj in ipairs(map:GetDescendants()) do
                    if obj:IsA("Model") and obj.Name == "Generator" then
                        for _, pt in ipairs(obj:GetChildren()) do
                            if pt.Name:find("GeneratorPoint") then
                                pcall(function()
                                    repair:FireServer(pt, true)
                                    skill:FireServer(isGreat and "success" or "neutral", isGreat and 1 or 0, obj, pt)
                                end)
                            end
                        end
                    end
                end
            end)
        end
    end
end)

if isMobile then
    task.wait(1)
    createMobileButtons()
    pcall(function()
        settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
        Lighting.GlobalShadows = false
        for _, obj in ipairs(workspace:GetDescendants()) do
            if obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Beam") then obj.Enabled = false end
        end
    end)
    notify("mobile", "auto-optimizations applied", 3)
end

print("Developer: goldgoldgoldblazn")
print("Discord: https://discord.gg/CnNqEVFxh6")
notify("Violence District", "loaded - by goldgoldgoldblazn", 3)
