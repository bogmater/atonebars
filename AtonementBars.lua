-- AtonementBars 6.1 - Midnight (estructura CompactPartyFrameMember confirmada)

AtonementBarsDB = AtonementBarsDB or {
    enabled = true,
    debug = false,
    useGradient = true,
    showTimerText = true,
    timerTextPosition = "center",
    barHeight = 5,
    barMode = "full",
    barAlphaPct = 35,
    barTexture = "Interface\\TargetingFrame\\UI-StatusBar",
}
AtonementBarsDB.enabled = not not AtonementBarsDB.enabled
AtonementBarsDB.debug = not not AtonementBarsDB.debug
AtonementBarsDB.useGradient = AtonementBarsDB.useGradient ~= false
AtonementBarsDB.showTimerText = AtonementBarsDB.showTimerText ~= false
AtonementBarsDB.timerTextPosition = tostring(AtonementBarsDB.timerTextPosition or "center")
AtonementBarsDB.barHeight = tonumber(AtonementBarsDB.barHeight) or 5
AtonementBarsDB.barMode = tostring(AtonementBarsDB.barMode or "full")
AtonementBarsDB.barAlphaPct = tonumber(AtonementBarsDB.barAlphaPct) or 35
AtonementBarsDB.barTexture = tostring(AtonementBarsDB.barTexture or "Interface\\TargetingFrame\\UI-StatusBar")

local function GetBarHeight()
    local h = tonumber(AtonementBarsDB and AtonementBarsDB.barHeight) or 5
    if h < 1 then h = 1 end
    if h > 20 then h = 20 end
    return h
end

local function GetBarMode()
    local m = tostring(AtonementBarsDB and AtonementBarsDB.barMode or "full"):lower()
    if m ~= "full" and m ~= "bottom" then m = "full" end
    return m
end

local function GetBarAlphaPct()
    local a = tonumber(AtonementBarsDB and AtonementBarsDB.barAlphaPct) or 35
    if a < 0 then a = 0 end
    if a > 100 then a = 100 end
    return a
end

local function GetBarAlpha()
    return GetBarAlphaPct() / 100
end

local function UseGradient()
    return AtonementBarsDB and AtonementBarsDB.useGradient ~= false
end

local function ShowTimerText()
    return AtonementBarsDB and AtonementBarsDB.showTimerText ~= false
end

local function GetTimerTextPosition()
    local p = tostring(AtonementBarsDB and AtonementBarsDB.timerTextPosition or "center"):lower()
    if p ~= "top" and p ~= "center" and p ~= "bottom" then p = "center" end
    return p
end

local bars   = {}
local active = {}
local ticker = nil
local hasDanders = false

local ATONEMENT = 194384
local PWS       = 17
local RENEW     = 139
local RADIANCE  = 194509

local BUILTIN_TEXTURES = {
    { name = "Default", path = "Interface\\TargetingFrame\\UI-StatusBar" },
    { name = "RaidBar", path = "Interface\\RaidFrame\\Raid-Bar-Hp-Fill" },
    { name = "UIStatusBar", path = "Interface\\PaperDollInfoFrame\\UI-Character-Skills-Bar" },
    { name = "UIStatusBar2", path = "Interface\\PaperDollInfoFrame\\UI-Character-Skills-Bar2" },
}

local function GetLSM()
    if _G.LibStub then
        return _G.LibStub("LibSharedMedia-3.0", true)
    end
    return nil
end

local function FindBuiltinTexture(token)
    if not token then return nil end
    local t = tostring(token):lower()
    for _, item in ipairs(BUILTIN_TEXTURES) do
        if t == item.name:lower() or t == item.path:lower() then
            return item
        end
    end
    return nil
end

local function FindLSMTextureName(name)
    local lsm = GetLSM()
    if not lsm or not name or name == "" then return nil end
    if lsm:IsValid("statusbar", name) then return name end
    local wanted = name:lower()
    for _, mediaName in ipairs(lsm:List("statusbar") or {}) do
        if mediaName:lower() == wanted then
            return mediaName
        end
    end
    return nil
end

local function ResolveBarTexture(token)
    local fallback = BUILTIN_TEXTURES[1]
    local requested = tostring(token or "")
    if requested == "" then
        return fallback.path, fallback.name, true
    end

    local builtin = FindBuiltinTexture(requested)
    if builtin then
        return builtin.path, builtin.name, true
    end

    local lsmName = FindLSMTextureName(requested)
    local lsm = GetLSM()
    if lsm and lsmName then
        return lsm:Fetch("statusbar", lsmName), lsmName, true
    end

    if requested:find("\\") then
        return requested, requested, true
    end

    return fallback.path, fallback.name, false
end

local function GetCurrentTextureLabel()
    local _, label = ResolveBarTexture(AtonementBarsDB and AtonementBarsDB.barTexture)
    return label
end

local function Log(...)
    if AtonementBarsDB.debug then print("|cFF33FF99[Atone]|r", ...) end
end

local function FrameName(frame)
    if not frame then return "nil" end
    return (frame.GetName and frame:GetName()) or tostring(frame)
end

local function SafeShown(frame)
    if not frame or not frame.IsShown then return "nil" end
    local ok, shown = pcall(frame.IsShown, frame)
    if not ok then return "err" end
    return shown and "true" or "false"
end

local function SafeVisible(frame)
    if not frame or not frame.IsVisible then return "nil" end
    local ok, visible = pcall(frame.IsVisible, frame)
    if not ok then return "err" end
    return visible and "true" or "false"
end

local function SafeSize(frame)
    if not frame or not frame.GetWidth or not frame.GetHeight then return "nil" end
    local okW, w = pcall(frame.GetWidth, frame)
    local okH, h = pcall(frame.GetHeight, frame)
    if not okW or not okH then return "err" end
    return tostring(w) .. "x" .. tostring(h)
end

local function DebugFrame(prefix, frame, unit)
    if not AtonementBarsDB.debug then return end
    local parent = frame and frame.GetParent and frame:GetParent()
    Log(prefix,
        "unit=", tostring(unit),
        "frame=", FrameName(frame),
        "frame.unit=", frame and tostring(frame.unit) or "nil",
        "shown=", SafeShown(frame),
        "visible=", SafeVisible(frame),
        "size=", SafeSize(frame),
        "parent=", FrameName(parent))
end

local function BarColor(p)
    if p > 0.66 then return 0, 1, 0
    elseif p > 0.33 then return 1, 1, 0
    else return 1, 0.2, 0 end
end

local function ApplyBarLayout(bar, parent)
    if not bar or not parent then return end
    bar:ClearAllPoints()
    if GetBarMode() == "full" then
        bar:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
        bar:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 0, 0)
        bar:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", 0, 0)
        bar:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)
    else
        bar:SetHeight(GetBarHeight())
        bar:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", 0, 0)
        bar:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)
    end
end

local function ApplyBarTexture(bar)
    if not bar then return end
    local texturePath = ResolveBarTexture(AtonementBarsDB and AtonementBarsDB.barTexture)
    bar:SetStatusBarTexture(texturePath)
end

local function ApplyBarVisual(bar, p)
    if not bar then return end
    local r, g, b
    if UseGradient() then
        r, g, b = BarColor(p or 1)
    else
        r, g, b = 0, 1, 0
    end
    local a = GetBarAlpha()
    bar:SetStatusBarColor(r, g, b, a)
    if bar.bg then
        bar.bg:SetColorTexture(0, 0, 0, a)
    end
end

local function ApplyBarTextLayout(bar)
    if not bar or not bar.txt then return end
    bar.txt:ClearAllPoints()
    local pos = GetTimerTextPosition()
    if pos == "top" then
        bar.txt:SetPoint("TOP", bar, "TOP", 0, -2)
    elseif pos == "bottom" then
        bar.txt:SetPoint("BOTTOM", bar, "BOTTOM", 0, 2)
    else
        bar.txt:SetPoint("CENTER", bar, "CENTER")
    end

    if ShowTimerText() then
        bar.txt:Show()
    else
        bar.txt:Hide()
    end
end

local function RefreshBarConfig()
    for _, bar in pairs(bars) do
        local parent = bar.GetParent and bar:GetParent()
        if parent then
            ApplyBarLayout(bar, parent)
        end
        ApplyBarTexture(bar)
        ApplyBarVisual(bar, 1)
        ApplyBarTextLayout(bar)
    end
end

-- ─── Crear barra ──────────────────────────────────────────────────────────────
-- La barra cubre todo el frame para un overlay completo.
local function CreateBar(parent)
    local bar = CreateFrame("StatusBar", nil, parent)
    ApplyBarLayout(bar, parent)
    bar:SetFrameStrata("HIGH")
    bar:SetFrameLevel(parent:GetFrameLevel() + 10)

    bar.bg = bar:CreateTexture(nil, "BACKGROUND")
    bar.bg:SetAllPoints(bar)

    bar.txt = bar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    bar.txt:SetTextColor(1, 1, 1)
    ApplyBarTextLayout(bar)

    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    ApplyBarTexture(bar)
    ApplyBarVisual(bar, 1)
    bar:Hide()
    DebugFrame("CreateBar parent", parent)
    Log("CreateBar bar=", FrameName(bar), "parent=", FrameName(parent), "size=", SafeSize(bar))
    return bar
end

local function GetBar(frame)
    if not bars[frame] then bars[frame] = CreateBar(frame) end
    return bars[frame]
end

local function DetectDandersFrames()
    local df = _G.DandersFrames
    hasDanders = type(df) == "table" and type(df.unitFrameMap) == "table"
    if hasDanders then
        Log("DandersFrames detectado")
    else
        Log("DandersFrames no disponible")
    end
end

local function IsVisibleUnitFrame(frame, unit, minWidth)
    return frame
        and frame.unit == unit
        and frame.IsShown and frame:IsShown()
    and frame.IsVisible and frame:IsVisible()
        and frame.GetWidth
        and (frame:GetWidth() or 0) >= minWidth
end

-- ─── FindUnitFrame ────────────────────────────────────────────────────────────
-- En Midnight (party): CompactPartyFrameMember1=player, 2=party1 ... 5=party4
-- En raid:             CompactRaidFrame1..40  o hijos de CompactRaidFrameContainer
--
-- REGLA: solo aceptar frames con w >= 40 para descartar los iconos de 11x11
local function FindUnitFrame(unit)
    local MIN_W = 40

    if hasDanders then
        local df = _G.DandersFrames
        local map = df and df.unitFrameMap
        local f = map and map[unit]
        if IsVisibleUnitFrame(f, unit, MIN_W) then
            DebugFrame("FindUnitFrame Danders", f, unit)
            Log("Frame por Danders:", unit)
            return f
        end
    end

    -- Raid: container moderno con EnumerateActive
    if CompactRaidFrameContainer then
        if CompactRaidFrameContainer.EnumerateActive then
            for f in CompactRaidFrameContainer:EnumerateActive() do
                if IsVisibleUnitFrame(f, unit, MIN_W) then
                    DebugFrame("FindUnitFrame RaidActive", f, unit)
                    return f
                end
            end
        end
        -- hijos directos y sus hijos (grupos)
        for i = 1, CompactRaidFrameContainer:GetNumChildren() do
            local c = select(i, CompactRaidFrameContainer:GetChildren())
            if c then
                if IsVisibleUnitFrame(c, unit, MIN_W) then
                    DebugFrame("FindUnitFrame RaidChild", c, unit)
                    return c
                end
                if c.GetNumChildren then
                    for j = 1, c:GetNumChildren() do
                        local sf = select(j, c:GetChildren())
                        if IsVisibleUnitFrame(sf, unit, MIN_W) then
                            DebugFrame("FindUnitFrame RaidSubChild", sf, unit)
                            return sf
                        end
                    end
                end
            end
        end
    end

    -- Party / player fuera de raid
    if not IsInRaid() and CompactPartyFrame then
        for i = 1, CompactPartyFrame:GetNumChildren() do
            local f = select(i, CompactPartyFrame:GetChildren())
            if IsVisibleUnitFrame(f, unit, MIN_W) then
                DebugFrame("FindUnitFrame Party", f, unit)
                return f
            end
        end
    end

    -- _G directo
    for i = 1, 40 do
        local f = _G["CompactRaidFrame"..i]
        if IsVisibleUnitFrame(f, unit, MIN_W) then
            DebugFrame("FindUnitFrame RaidGlobal", f, unit)
            return f
        end
    end
    if not IsInRaid() then
        for i = 1, 5 do
            local f = _G["CompactPartyFrameMember"..i]
            if IsVisibleUnitFrame(f, unit, MIN_W) then
                DebugFrame("FindUnitFrame PartyGlobal", f, unit)
                return f
            end
        end
    end

    Log("FindUnitFrame none", tostring(unit))
    return nil
end

-- ─── Aura API unificada ───────────────────────────────────────────────────────
-- IMPORTANTE: En Midnight, C_UnitAuras.GetBuffDataByIndex devuelve campos
-- "secret/tainted" que no se pueden comparar con variables del addon.
-- Solución: usar C_UnitAuras.GetPlayerAuraBySpellID (busca por spellId seguro)
-- o AuraUtil.FindAuraByName como fallback.
-- Nombre del spell cacheado una vez al cargar (los nombres no estan tainted)
local function GetAtonement(unit)
    if not UnitExists(unit) then return nil end

    -- Estrategia para Midnight donde spellId esta tainted:
    --
    -- 1) Primero verificamos si el PLAYER tiene Atonement activo en absoluto
    --    usando GetPlayerAuraBySpellID (busqueda interna segura de Blizzard).
    --    Si no lo tenemos, no hay nada que mostrar para ninguna unidad.
    --
    -- 2) Si lo tenemos, buscamos en la unidad objetivo el buff cuyo
    --    sourceUnit == "player" (string limpio, nunca tainted).
    --    Como ya sabemos que TENEMOS Atonement activo, el unico buff
    --    nuestro con ese spellId en esa unidad ES Atonement.
    --    (No podemos tener dos buffs distintos con sourceUnit=player
    --    del mismo spell en el mismo objetivo.)

    if not C_UnitAuras then return nil end
    -- Ignorar unidades enemigas: sus auras estan tainted y no pueden tener Atonement
    if not UnitIsFriend("player", unit) then return nil end

    -- En Midnight, los campos de auras pueden estar tainted dependiendo del contexto
    -- (enemigos cercanos, PvP, etc). Ni == ni tostring() funcionan con valores muy tainted.
    -- Unica solucion robusta: pcall en cada comparacion para capturar el error.
    local atonementStr = tostring(ATONEMENT)
    for i = 1, 120 do
        local data = C_UnitAuras.GetAuraDataByIndex(unit, i, "HELPFUL")
        if data then
            -- pcall captura el error de taint sin que el addon explote
            local okSrc, isMine = pcall(function()
                return tostring(data.sourceUnit) == "player"
            end)
            local okSpell, isAtone = pcall(function()
                return tostring(data.spellId) == atonementStr
            end)
            if okSrc and isMine and okSpell and isAtone then
                -- duration y expirationTime tambien pueden estar tainted,
                -- usarlos dentro de pcall por si acaso
                local okDur, dur = pcall(function() return data.duration end)
                local okExp, exp = pcall(function() return data.expirationTime end)
                if okDur and okExp and dur and exp then
                    return dur, exp
                end
            end
        end
    end

    return nil, nil
end

-- ─── Ticker ───────────────────────────────────────────────────────────────────
local function Tick()
    local now = GetTime()
    local any = false
    for unit, info in pairs(active) do
        local rem = info.endTime - now
        local bar = info.frame and bars[info.frame]
        if not bar or rem <= 0 then
            if AtonementBarsDB.debug then
                Log("Tick hide", tostring(unit), "rem=", tostring(rem), "bar=", FrameName(bar), "frame=", FrameName(info.frame), "barShown=", SafeShown(bar), "frameShown=", SafeShown(info.frame))
            end
            if bar then bar:Hide() end
            active[unit] = nil
        else
            any = true
            local p = info.duration > 0 and (rem / info.duration) or 0
            bar:SetMinMaxValues(0, info.duration)
            bar:SetValue(rem)
            ApplyBarVisual(bar, p)
            if bar.txt then
                if ShowTimerText() then
                    bar.txt:SetFormattedText("%.1f", rem)
                    if not bar.txt:IsShown() then bar.txt:Show() end
                elseif bar.txt:IsShown() then
                    bar.txt:Hide()
                end
            end
            bar:Show()
            if AtonementBarsDB.debug and rem > info.duration - 0.2 then
                Log("Tick show", tostring(unit), "bar=", FrameName(bar), "frame=", FrameName(info.frame), "barShown=", SafeShown(bar), "frameShown=", SafeShown(info.frame))
            end
        end
    end
    if not any and ticker then ticker:Cancel(); ticker = nil end
end

local function StartTicker()
    if not ticker then ticker = C_Timer.NewTicker(0.1, Tick) end
end

-- ─── Aplicar ──────────────────────────────────────────────────────────────────
local function Apply(unit, duration, expiration, predicted)
    if not UnitExists(unit) then return end
    -- no sobreescribir dato real con predicción
    if predicted and active[unit] and not active[unit].predicted then return end

    local frame = FindUnitFrame(unit)
    if not frame then Log("Sin frame para:", unit); return end

    local dur  = duration or 15
    local endT = expiration or (GetTime() + dur)
    local bar  = GetBar(frame)

    if not predicted and active[unit] and not active[unit].predicted then
        local cur = active[unit]
        local sameDur = math.abs((cur.duration or 0) - dur) < 0.05
        local sameEnd = math.abs((cur.endTime or 0) - endT) < 0.1
        if sameDur and sameEnd then
            cur.frame = frame
            bar:Show()
            StartTicker()
            return
        end
    end

    active[unit] = { endTime = endT, duration = dur, frame = frame, predicted = predicted or false }
    bar:SetMinMaxValues(0, dur)
    bar:SetValue(endT - GetTime())
    ApplyBarVisual(bar, 1)
    bar:Show()
    StartTicker()
    DebugFrame("Apply frame", frame, unit)
    DebugFrame("Apply bar", bar, unit)
    Log("Apply state", tostring(unit), "dur=", tostring(dur), "rem=", tostring(endT - GetTime()), "barShown=", SafeShown(bar), "frameShown=", SafeShown(frame), "barParent=", FrameName(bar:GetParent()))
    Log("Apply", predicted and "(pred)" or "(real)", unit, dur)
end

-- ─── Refresh ──────────────────────────────────────────────────────────────────
local function RefreshUnit(unit)
    if not UnitExists(unit) then
        if active[unit] then
            local f = active[unit].frame
            if f and bars[f] then bars[f]:Hide() end
            active[unit] = nil
        end
        return
    end
    local dur, exp = GetAtonement(unit)
    if dur and exp then
        Apply(unit, dur, exp, false)
    elseif active[unit] then
        local f = active[unit].frame
        if f and bars[f] then bars[f]:Hide() end
        if AtonementBarsDB.debug and active[unit].predicted then
            Log("Clear predicted", unit)
        end
        active[unit] = nil
    end
end

local function RefreshAll()
    if not AtonementBarsDB.enabled then
        for _, b in pairs(bars) do b:Hide() end
        active = {}
        if ticker then ticker:Cancel(); ticker = nil end
        return
    end
    if IsInRaid() then
        for i = 1, GetNumGroupMembers() do RefreshUnit("raid"..i) end
    else
        for i = 1, GetNumGroupMembers() do RefreshUnit("party"..i) end
        RefreshUnit("player")
    end
end

local optionsPanel = nil
local optionsCategory = nil
local optionsBuilt = false
local optionsUpdating = false
local optionsWidgets = {}

local function GetTextureChoices()
    local choices = {}
    local seen = {}

    local function addChoice(label, value)
        local key = tostring(value or ""):lower()
        if key == "" or seen[key] then return end
        seen[key] = true
        choices[#choices + 1] = { label = label, value = value }
    end

    for _, item in ipairs(BUILTIN_TEXTURES) do
        addChoice(item.name, item.name)
    end

    local lsm = GetLSM()
    if lsm then
        local names = lsm:List("statusbar") or {}
        table.sort(names)
        for _, name in ipairs(names) do
            addChoice("LSM: " .. name, name)
        end
    end

    local current = tostring(AtonementBarsDB and AtonementBarsDB.barTexture or "")
    if current ~= "" then
        local _, label = ResolveBarTexture(current)
        addChoice("Current: " .. label, current)
    end

    return choices
end

local function UpdateOptionsPanel()
    if not optionsBuilt then return end
    optionsUpdating = true

    if optionsWidgets.enabled then
        optionsWidgets.enabled:SetChecked(AtonementBarsDB.enabled)
    end
    if optionsWidgets.debug then
        optionsWidgets.debug:SetChecked(AtonementBarsDB.debug)
    end
    if optionsWidgets.gradient then
        optionsWidgets.gradient:SetChecked(UseGradient())
    end
    if optionsWidgets.timerText then
        optionsWidgets.timerText:SetChecked(ShowTimerText())
    end
    if optionsWidgets.timerPosTop and optionsWidgets.timerPosCenter and optionsWidgets.timerPosBottom then
        local pos = GetTimerTextPosition()
        optionsWidgets.timerPosTop:SetChecked(pos == "top")
        optionsWidgets.timerPosCenter:SetChecked(pos == "center")
        optionsWidgets.timerPosBottom:SetChecked(pos == "bottom")
    end
    if optionsWidgets.height then
        optionsWidgets.height:SetValue(GetBarHeight())
    end
    if optionsWidgets.alpha then
        optionsWidgets.alpha:SetValue(GetBarAlphaPct())
    end
    if optionsWidgets.modeFull and optionsWidgets.modeBottom then
        local mode = GetBarMode()
        optionsWidgets.modeFull:SetChecked(mode == "full")
        optionsWidgets.modeBottom:SetChecked(mode == "bottom")
    end
    if optionsWidgets.textureCurrent then
        optionsWidgets.textureCurrent:SetText("Current: " .. GetCurrentTextureLabel())
    end
    if optionsWidgets.textureDropdown and UIDropDownMenu_SetText and UIDropDownMenu_Initialize then
        if optionsWidgets.textureDropdownInit then
            UIDropDownMenu_Initialize(optionsWidgets.textureDropdown, optionsWidgets.textureDropdownInit)
        end
        UIDropDownMenu_SetText(optionsWidgets.textureDropdown, GetCurrentTextureLabel())
    end

    optionsUpdating = false
end

local function BuildOptionsPanel()
    if optionsBuilt then return end

    local panel = CreateFrame("Frame", "AtonementBarsOptionsPanel", UIParent)
    panel.name = "Atonement Bars"

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("Atonement Bars")

    local subtitle = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    subtitle:SetText("Configure bars shown on party and raid unit frames.")

    local enabled = CreateFrame("CheckButton", "AtonementBarsEnabledCheck", panel, "InterfaceOptionsCheckButtonTemplate")
    enabled:SetPoint("TOPLEFT", subtitle, "BOTTOMLEFT", 0, -16)
    local enabledLabel = enabled.Text or _G[enabled:GetName() .. "Text"]
    if enabledLabel then enabledLabel:SetText("Enabled") end
    enabled:SetScript("OnClick", function(self)
        if optionsUpdating then return end
        AtonementBarsDB.enabled = self:GetChecked() and true or false
        RefreshAll()
    end)

    local debug = CreateFrame("CheckButton", "AtonementBarsDebugCheck", panel, "InterfaceOptionsCheckButtonTemplate")
    debug:SetPoint("TOPLEFT", enabled, "BOTTOMLEFT", 0, -6)
    local debugLabel = debug.Text or _G[debug:GetName() .. "Text"]
    if debugLabel then debugLabel:SetText("Debug") end
    debug:SetScript("OnClick", function(self)
        if optionsUpdating then return end
        AtonementBarsDB.debug = self:GetChecked() and true or false
    end)

    local gradient = CreateFrame("CheckButton", "AtonementBarsGradientCheck", panel, "InterfaceOptionsCheckButtonTemplate")
    gradient:SetPoint("TOPLEFT", debug, "BOTTOMLEFT", 0, -6)
    local gradientLabel = gradient.Text or _G[gradient:GetName() .. "Text"]
    if gradientLabel then gradientLabel:SetText("Use Color Gradient") end
    gradient:SetScript("OnClick", function(self)
        if optionsUpdating then return end
        AtonementBarsDB.useGradient = self:GetChecked() and true or false
        RefreshBarConfig()
        RefreshAll()
    end)

    local timerText = CreateFrame("CheckButton", "AtonementBarsTimerTextCheck", panel, "InterfaceOptionsCheckButtonTemplate")
    timerText:SetPoint("TOPLEFT", gradient, "BOTTOMLEFT", 0, -6)
    local timerTextLabel = timerText.Text or _G[timerText:GetName() .. "Text"]
    if timerTextLabel then timerTextLabel:SetText("Show Timer Text") end
    timerText:SetScript("OnClick", function(self)
        if optionsUpdating then return end
        AtonementBarsDB.showTimerText = self:GetChecked() and true or false
        RefreshBarConfig()
        RefreshAll()
    end)

    local timerPosLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    timerPosLabel:SetPoint("TOPLEFT", timerText, "BOTTOMLEFT", 0, -8)
    timerPosLabel:SetText("Timer Position")

    local timerPosTop = CreateFrame("CheckButton", "AtonementBarsTimerPosTop", panel, "InterfaceOptionsCheckButtonTemplate")
    timerPosTop:SetPoint("TOPLEFT", timerPosLabel, "BOTTOMLEFT", 0, -6)
    local timerPosTopLabel = timerPosTop.Text or _G[timerPosTop:GetName() .. "Text"]
    if timerPosTopLabel then timerPosTopLabel:SetText("Top") end
    timerPosTop:SetScript("OnClick", function(self)
        if optionsUpdating then return end
        if not self:GetChecked() then UpdateOptionsPanel(); return end
        AtonementBarsDB.timerTextPosition = "top"
        RefreshBarConfig()
        RefreshAll()
        UpdateOptionsPanel()
    end)

    local timerPosCenter = CreateFrame("CheckButton", "AtonementBarsTimerPosCenter", panel, "InterfaceOptionsCheckButtonTemplate")
    timerPosCenter:SetPoint("TOPLEFT", timerPosTop, "BOTTOMLEFT", 0, -4)
    local timerPosCenterLabel = timerPosCenter.Text or _G[timerPosCenter:GetName() .. "Text"]
    if timerPosCenterLabel then timerPosCenterLabel:SetText("Center") end
    timerPosCenter:SetScript("OnClick", function(self)
        if optionsUpdating then return end
        if not self:GetChecked() then UpdateOptionsPanel(); return end
        AtonementBarsDB.timerTextPosition = "center"
        RefreshBarConfig()
        RefreshAll()
        UpdateOptionsPanel()
    end)

    local timerPosBottom = CreateFrame("CheckButton", "AtonementBarsTimerPosBottom", panel, "InterfaceOptionsCheckButtonTemplate")
    timerPosBottom:SetPoint("TOPLEFT", timerPosCenter, "BOTTOMLEFT", 0, -4)
    local timerPosBottomLabel = timerPosBottom.Text or _G[timerPosBottom:GetName() .. "Text"]
    if timerPosBottomLabel then timerPosBottomLabel:SetText("Bottom") end
    timerPosBottom:SetScript("OnClick", function(self)
        if optionsUpdating then return end
        if not self:GetChecked() then UpdateOptionsPanel(); return end
        AtonementBarsDB.timerTextPosition = "bottom"
        RefreshBarConfig()
        RefreshAll()
        UpdateOptionsPanel()
    end)

    local height = CreateFrame("Slider", "AtonementBarsHeightSlider", panel, "OptionsSliderTemplate")
    height:SetPoint("TOPLEFT", timerPosBottom, "BOTTOMLEFT", 6, -24)
    height:SetWidth(260)
    height:SetMinMaxValues(1, 20)
    height:SetValueStep(1)
    if height.SetObeyStepOnDrag then height:SetObeyStepOnDrag(true) end
    _G[height:GetName() .. "Low"]:SetText("1")
    _G[height:GetName() .. "High"]:SetText("20")
    _G[height:GetName() .. "Text"]:SetText("Bar Height")
    height:SetScript("OnValueChanged", function(self, value)
        if optionsUpdating then return end
        AtonementBarsDB.barHeight = math.floor((value or 1) + 0.5)
        RefreshBarConfig()
        RefreshAll()
    end)

    local alpha = CreateFrame("Slider", "AtonementBarsAlphaSlider", panel, "OptionsSliderTemplate")
    alpha:SetPoint("TOPLEFT", height, "BOTTOMLEFT", 0, -34)
    alpha:SetWidth(260)
    alpha:SetMinMaxValues(0, 100)
    alpha:SetValueStep(1)
    if alpha.SetObeyStepOnDrag then alpha:SetObeyStepOnDrag(true) end
    _G[alpha:GetName() .. "Low"]:SetText("0")
    _G[alpha:GetName() .. "High"]:SetText("100")
    _G[alpha:GetName() .. "Text"]:SetText("Alpha %")
    alpha:SetScript("OnValueChanged", function(self, value)
        if optionsUpdating then return end
        AtonementBarsDB.barAlphaPct = math.floor((value or 0) + 0.5)
        RefreshBarConfig()
        RefreshAll()
    end)

    local modeLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    modeLabel:SetPoint("TOPLEFT", alpha, "BOTTOMLEFT", -6, -30)
    modeLabel:SetText("Bar Mode")

    local modeFull = CreateFrame("CheckButton", "AtonementBarsModeFull", panel, "InterfaceOptionsCheckButtonTemplate")
    modeFull:SetPoint("TOPLEFT", modeLabel, "BOTTOMLEFT", 0, -8)
    local modeFullLabel = modeFull.Text or _G[modeFull:GetName() .. "Text"]
    if modeFullLabel then modeFullLabel:SetText("Full") end
    modeFull:SetScript("OnClick", function(self)
        if optionsUpdating then return end
        if self:GetChecked() then
            AtonementBarsDB.barMode = "full"
            RefreshBarConfig()
            RefreshAll()
            UpdateOptionsPanel()
        end
    end)

    local modeBottom = CreateFrame("CheckButton", "AtonementBarsModeBottom", panel, "InterfaceOptionsCheckButtonTemplate")
    modeBottom:SetPoint("TOPLEFT", modeFull, "BOTTOMLEFT", 0, -6)
    local modeBottomLabel = modeBottom.Text or _G[modeBottom:GetName() .. "Text"]
    if modeBottomLabel then modeBottomLabel:SetText("Bottom") end
    modeBottom:SetScript("OnClick", function(self)
        if optionsUpdating then return end
        if self:GetChecked() then
            AtonementBarsDB.barMode = "bottom"
            RefreshBarConfig()
            RefreshAll()
            UpdateOptionsPanel()
        end
    end)

    local textureLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    textureLabel:SetPoint("TOPLEFT", modeBottom, "BOTTOMLEFT", 0, -18)
    textureLabel:SetText("Texture")

    local textureCurrent = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    textureCurrent:SetPoint("TOPLEFT", textureLabel, "BOTTOMLEFT", 0, -4)
    textureCurrent:SetText("")

    local textureDropdown = CreateFrame("Frame", "AtonementBarsTextureDropdown", panel, "UIDropDownMenuTemplate")
    textureDropdown:SetPoint("TOPLEFT", textureCurrent, "BOTTOMLEFT", -16, -4)
    if UIDropDownMenu_SetWidth then UIDropDownMenu_SetWidth(textureDropdown, 260) end
    if UIDropDownMenu_SetText then UIDropDownMenu_SetText(textureDropdown, GetCurrentTextureLabel()) end

    local function textureDropdownInit(_, level)
        if not UIDropDownMenu_CreateInfo or not UIDropDownMenu_AddButton then return end
        if level and level ~= 1 then return end
        for _, choice in ipairs(GetTextureChoices()) do
            local info = UIDropDownMenu_CreateInfo()
            info.text = choice.label
            info.value = choice.value
            local currentPath = ResolveBarTexture(AtonementBarsDB and AtonementBarsDB.barTexture)
            local choicePath = ResolveBarTexture(choice.value)
            info.checked = currentPath == choicePath
            info.func = function(self)
                AtonementBarsDB.barTexture = self.value
                RefreshBarConfig()
                RefreshAll()
                UpdateOptionsPanel()
            end
            UIDropDownMenu_AddButton(info, 1)
        end
    end

    if UIDropDownMenu_Initialize then
        UIDropDownMenu_Initialize(textureDropdown, textureDropdownInit)
    end

    local testBtn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    testBtn:SetPoint("TOPLEFT", textureDropdown, "BOTTOMLEFT", 16, -8)
    testBtn:SetSize(120, 22)
    testBtn:SetText("Test (15s)")
    testBtn:SetScript("OnClick", function()
        local n = 0
        Apply("player", 15, nil, true); n = n + 1
        if IsInRaid() then
            for i = 1, GetNumGroupMembers() do
                local u = "raid" .. i
                if UnitExists(u) then Apply(u, 15, nil, true); n = n + 1 end
            end
        else
            for i = 1, GetNumGroupMembers() do
                local u = "party" .. i
                if UnitExists(u) then Apply(u, 15, nil, true); n = n + 1 end
            end
        end
        print("|cFF33FF99[Atone]|r Barras en", n, "unidades.")
    end)

    local resetBtn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    resetBtn:SetPoint("LEFT", testBtn, "RIGHT", 10, 0)
    resetBtn:SetSize(90, 22)
    resetBtn:SetText("Reset")
    resetBtn:SetScript("OnClick", function()
        AtonementBarsDB = {
            enabled = true,
            debug = false,
            useGradient = true,
            showTimerText = true,
            timerTextPosition = "center",
            barHeight = 5,
            barMode = "full",
            barAlphaPct = 35,
            barTexture = "Interface\\TargetingFrame\\UI-StatusBar",
        }
        RefreshBarConfig()
        RefreshAll()
        UpdateOptionsPanel()
        print("|cFF33FF99[Atone]|r Config reseteada")
    end)

    panel:SetScript("OnShow", UpdateOptionsPanel)

    optionsPanel = panel
    optionsWidgets.enabled = enabled
    optionsWidgets.debug = debug
    optionsWidgets.gradient = gradient
    optionsWidgets.timerText = timerText
    optionsWidgets.timerPosTop = timerPosTop
    optionsWidgets.timerPosCenter = timerPosCenter
    optionsWidgets.timerPosBottom = timerPosBottom
    optionsWidgets.height = height
    optionsWidgets.alpha = alpha
    optionsWidgets.modeFull = modeFull
    optionsWidgets.modeBottom = modeBottom
    optionsWidgets.textureCurrent = textureCurrent
    optionsWidgets.textureDropdown = textureDropdown
    optionsWidgets.textureDropdownInit = textureDropdownInit
    optionsBuilt = true
end

local function RegisterOptionsPanel()
    if optionsCategory or (optionsPanel and optionsPanel.registeredLegacy) then return end
    BuildOptionsPanel()
    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        local category = Settings.RegisterCanvasLayoutCategory(optionsPanel, optionsPanel.name, optionsPanel.name)
        Settings.RegisterAddOnCategory(category)
        optionsCategory = category
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(optionsPanel)
        optionsPanel.registeredLegacy = true
    end
end

local function OpenOptionsPanel()
    RegisterOptionsPanel()
    UpdateOptionsPanel()
    if Settings and Settings.OpenToCategory and optionsCategory and optionsCategory.GetID then
        Settings.OpenToCategory(optionsCategory:GetID())
    elseif InterfaceOptionsFrame_OpenToCategory and optionsPanel then
        InterfaceOptionsFrame_OpenToCategory(optionsPanel)
        InterfaceOptionsFrame_OpenToCategory(optionsPanel)
    end
end

-- ─── Eventos ──────────────────────────────────────────────────────────────────
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("GROUP_ROSTER_UPDATE")
ev:RegisterEvent("UNIT_AURA")
ev:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")

ev:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        local addonName = ...
        if addonName == "DandersFrames" then
            DetectDandersFrames()
            C_Timer.After(0.2, RefreshAll)
        end
        return
    end

    if event == "PLAYER_ENTERING_WORLD" then
        RegisterOptionsPanel()
    end

    if not AtonementBarsDB.enabled then return end
    if event == "PLAYER_ENTERING_WORLD" then
        DetectDandersFrames()
        C_Timer.After(1.5, RefreshAll)
    elseif event == "GROUP_ROSTER_UPDATE" then
        C_Timer.After(0.5, RefreshAll)
    elseif event == "UNIT_AURA" then
        local unit = ...
        if unit == "player" or UnitInParty(unit) or UnitInRaid(unit) then
            if unit == "player" and IsInRaid() then
                local idx = UnitInRaid("player")
                if idx then
                    unit = "raid"..idx
                end
            end
            RefreshUnit(unit)
        end
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        local caster, _, spellId = ...
        if caster ~= "player" then return end
        if spellId == PWS or spellId == RENEW then
            if UnitExists("target") and UnitIsFriend("player", "target") then
                Apply("target", 15, nil, true)
            end
        elseif spellId == RADIANCE then
            local n = 0
            for i = 1, 40 do
                local u = "raid"..i
                if UnitExists(u) then
                    Apply(u, 15, nil, true)
                    n = n + 1
                    if n >= 5 then break end
                end
            end
        end
    end
end)

-- ─── Slash ────────────────────────────────────────────────────────────────────
SLASH_ATONE1 = "/atone"
SlashCmdList["ATONE"] = function(input)
    local raw = (input or ""):match("^%s*(.-)%s*$")
    local cmd, arg = raw:match("^(%S+)%s*(.-)$")
    cmd = (cmd or ""):lower()
    arg = arg or ""

    if cmd == "on" then
        AtonementBarsDB.enabled = true
        print("|cFF33FF99[Atone]|r Habilitado"); RefreshAll()

    elseif cmd == "off" then
        AtonementBarsDB.enabled = false
        print("|cFF33FF99[Atone]|r Deshabilitado")
        for _, b in pairs(bars) do b:Hide() end
        active = {}
        if ticker then ticker:Cancel(); ticker = nil end

    elseif cmd == "debug" then
        AtonementBarsDB.debug = not AtonementBarsDB.debug
        print("|cFF33FF99[Atone]|r Debug:", AtonementBarsDB.debug and "ON" or "OFF")

    elseif cmd == "test" then
        print("|cFF33FF99[Atone]|r Test 15s...")
        local n = 0
        Apply("player", 15, nil, true); n = n + 1
        if IsInRaid() then
            for i = 1, GetNumGroupMembers() do
                local u = "raid"..i
                if UnitExists(u) then Apply(u, 15, nil, true); n = n + 1 end
            end
        else
            for i = 1, GetNumGroupMembers() do
                local u = "party"..i
                if UnitExists(u) then Apply(u, 15, nil, true); n = n + 1 end
            end
        end
        print("|cFF33FF99[Atone]|r Barras en", n, "unidades. Si no aparecen activa debug y repite.")

    elseif cmd == "reset" then
        AtonementBarsDB = {
            enabled = true,
            debug = false,
            useGradient = true,
            showTimerText = true,
            timerTextPosition = "center",
            barHeight = 5,
            barMode = "full",
            barAlphaPct = 35,
            barTexture = "Interface\\TargetingFrame\\UI-StatusBar",
        }
        RefreshBarConfig()
        print("|cFF33FF99[Atone]|r Config reseteada")

    elseif cmd == "height" then
        local value = tonumber(arg)
        if arg == "" or not value then
            print("|cFF33FF99[Atone]|r Altura actual:", GetBarHeight(), "(uso: /atone height 8)")
        else
            if value < 1 then value = 1 end
            if value > 20 then value = 20 end
            AtonementBarsDB.barHeight = value
            RefreshBarConfig()
            print("|cFF33FF99[Atone]|r Altura de barra:", value)
            RefreshAll()
        end

    elseif cmd == "alpha" then
        local value = arg:gsub("%%", "")
        value = tonumber(value)
        if arg == "" or not value then
            print("|cFF33FF99[Atone]|r Alpha actual:", GetBarAlphaPct() .. "%", "(uso: /atone alpha 35)")
        else
            if value < 0 then value = 0 end
            if value > 100 then value = 100 end
            AtonementBarsDB.barAlphaPct = value
            RefreshBarConfig()
            print("|cFF33FF99[Atone]|r Alpha de barra:", value .. "%")
            RefreshAll()
        end

    elseif cmd == "mode" then
        local m = arg:lower()
        if m == "" then
            print("|cFF33FF99[Atone]|r Modo actual:", GetBarMode(), "(uso: /atone mode full|bottom)")
        elseif m == "full" or m == "bottom" then
            AtonementBarsDB.barMode = m
            RefreshBarConfig()
            print("|cFF33FF99[Atone]|r Modo:", m)
            RefreshAll()
        else
            print("|cFF33FF99[Atone]|r Uso: /atone mode full|bottom")
        end

    elseif cmd == "gradient" then
        local g = arg:lower()
        if g == "" then
            print("|cFF33FF99[Atone]|r Gradiente:", UseGradient() and "ON" or "OFF", "(uso: /atone gradient on|off)")
        elseif g == "on" then
            AtonementBarsDB.useGradient = true
            RefreshBarConfig()
            RefreshAll()
            print("|cFF33FF99[Atone]|r Gradiente: ON")
        elseif g == "off" then
            AtonementBarsDB.useGradient = false
            RefreshBarConfig()
            RefreshAll()
            print("|cFF33FF99[Atone]|r Gradiente: OFF")
        else
            print("|cFF33FF99[Atone]|r Uso: /atone gradient on|off")
        end

    elseif cmd == "text" then
        local t = arg:lower()
        if t == "" then
            print("|cFF33FF99[Atone]|r Texto:", ShowTimerText() and "ON" or "OFF", "(uso: /atone text on|off)")
        elseif t == "on" then
            AtonementBarsDB.showTimerText = true
            RefreshBarConfig()
            RefreshAll()
            print("|cFF33FF99[Atone]|r Texto: ON")
        elseif t == "off" then
            AtonementBarsDB.showTimerText = false
            RefreshBarConfig()
            RefreshAll()
            print("|cFF33FF99[Atone]|r Texto: OFF")
        else
            print("|cFF33FF99[Atone]|r Uso: /atone text on|off")
        end

    elseif cmd == "textpos" then
        local p = arg:lower()
        if p == "" then
            print("|cFF33FF99[Atone]|r Posicion texto:", GetTimerTextPosition(), "(uso: /atone textpos top|center|bottom)")
        elseif p == "top" or p == "center" or p == "bottom" then
            AtonementBarsDB.timerTextPosition = p
            RefreshBarConfig()
            RefreshAll()
            print("|cFF33FF99[Atone]|r Posicion texto:", p)
        else
            print("|cFF33FF99[Atone]|r Uso: /atone textpos top|center|bottom")
        end

    elseif cmd == "texture" then
        if arg == "" then
            local names = {}
            for _, item in ipairs(BUILTIN_TEXTURES) do names[#names + 1] = item.name end
            print("|cFF33FF99[Atone]|r Textura actual:", GetCurrentTextureLabel())
            print("|cFF33FF99[Atone]|r Built-in:", table.concat(names, ", "))
            print("|cFF33FF99[Atone]|r Uso: /atone texture <nombreLSM|path>")
        else
            local _, label, ok = ResolveBarTexture(arg)
            if ok then
                AtonementBarsDB.barTexture = arg
                RefreshBarConfig()
                print("|cFF33FF99[Atone]|r Textura:", label)
                RefreshAll()
            else
                print("|cFF33FF99[Atone]|r Textura no valida. Usa /atone texture para ver opciones.")
            end
        end

    elseif cmd == "options" or cmd == "gui" then
        OpenOptionsPanel()

    else
        print("|cFF33FF99[Atone]|r on / off / debug / test / reset")
        print("|cFF33FF99[Atone]|r height <1-20> / alpha <0-100> / mode full|bottom / gradient on|off")
        print("|cFF33FF99[Atone]|r text on|off / textpos top|center|bottom")
        print("|cFF33FF99[Atone]|r texture / texture <nombreLSM|path>")
        print("|cFF33FF99[Atone]|r options (abre AddOns)")
    end

    -- Cerrar chat input
    local eb = (SELECTED_CHAT_FRAME and SELECTED_CHAT_FRAME.editBox) or ChatFrame1EditBox
    if eb and eb.IsShown and eb:IsShown() then
        eb:ClearFocus()
        eb:SetText("")
        eb:Hide()
    end
end

RegisterOptionsPanel()

C_Timer.After(2, function()
    DetectDandersFrames()
    RefreshAll()
end)
