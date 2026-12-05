local _, HA = ...
HA.art = "Interface\\AddOns\\HerbAssist\\Art\\"
HA.maxDrop = 240

local function clampNumber(value, low, high, default)
    if type(value) ~= "number" or value ~= value then return default end
    return math.min(high, math.max(low, value))
end

local function normalizeLook(look, color, size)
    if type(look) ~= "table" then look = {} end
    if type(look.color) ~= "string" or not look.color:match("^%x%x%x%x%x%x$") then
        look.color = color
    end
    look.size = clampNumber(look.size, 64, 160, size)
    look.brightness = clampNumber(look.brightness, 50, 100, 100)
    return look
end

function HA.InitSettings(saved)
    local db = type(saved) == "table" and saved or {}
    db.style = db.style == "goldSparkle" and "goldSparkle" or "fireflies"
    db.drift = db.drift ~= false
    db.showMinimapButton = db.showMinimapButton ~= false
    db.minimapLocked = db.minimapLocked == true
    if type(db.minimapAngle) ~= "number" or not (db.minimapAngle >= -180 and db.minimapAngle <= 180) then
        db.minimapAngle = -135
    end
    db.drop = math.floor(clampNumber(db.drop, 0, HA.maxDrop, 80))
    if type(db.dropZoom) ~= "number" or not (db.dropZoom >= 0 and db.dropZoom < math.huge) then
        db.dropZoom = nil
    end
    db.locator = nil -- Obsolete screen cue preference from 0.1.4.
    db.maxRange = nil -- The release uses a fixed 10-yard range.
    if type(db.looks) ~= "table" then db.looks = {} end
    db.looks.fireflies = normalizeLook(db.looks.fireflies, "FFBFE4", 96)
    db.looks.goldSparkle = normalizeLook(db.looks.goldSparkle, "FFC243", 120)
    HA.db = db
    return db
end

local function cameraZoom()
    if not GetCameraZoom or not issecretvalue then return end
    local ok, z = pcall(GetCameraZoom)
    if ok and not issecretvalue(z) and type(z) == "number" and z >= 0 and z < math.huge then return z end
end

function HA.WorldDrop(captureReference)
    if HA.rootSelected then return 0 end -- Center the Fireflies on WoW's moving nameplate.
    local db = HA.db
    local drop = db.drop
    local zoom = cameraZoom()
    if not zoom then return drop end
    if captureReference and not db.dropZoom then db.dropZoom = zoom end
    if not db.dropZoom then return drop end
    -- Approximate perspective at gathering range. The five-yard depth term
    -- keeps first-person placement finite without requiring object coordinates.
    local scale = math.max(.25, math.min(2.5, (db.dropZoom + 5) / (zoom + 5)))
    return math.floor(drop * scale + .5)
end

function HA.SetDrop(value)
    if HA.rootSelected then return end
    HA.db.drop = math.max(0, math.min(HA.maxDrop, value))
    HA.db.dropZoom = cameraZoom()
    if HA.RefreshDrop then HA.RefreshDrop() end
end

-- Offsets are fractions of the marker size, measured from the herb's anchor.
local fireflies = { {-.27, -.02, .19}, {.08, .30, .24}, {.29, .04, .15} }
local function placeFly(marker, i)
    local fly, part = fireflies[i], marker.parts[i]
    local dx, dy = 0, 0
    if marker.flight then
        local path = marker.flight[i]
        local t = marker.time * path.speed + path.phase
        dx = path.x + .030 * math.sin(t)
        dy = path.y + .035 * math.cos(t * .77 + path.phase)
    end
    part:SetPoint("CENTER", marker, "CENTER", (fly[1]+dx)*marker.span, (fly[2]+dy)*marker.span)
end

local function drift(marker, elapsed)
    marker.time = marker.time + elapsed
    for i = 1, 3 do placeFly(marker, i) end
end

function HA.StartFlight(marker)
    marker.flight = {}
    marker.time = 0
    for i = 1, 3 do
        marker.flight[i] = {
            x = (math.random() - .5) * .085,
            y = (math.random() - .5) * .095,
            speed = .60 + .50 * math.random(),
            phase = 2 * math.pi * math.random(),
        }
        placeFly(marker, i)
    end
end

function HA.CreateMarker(parent)
    local marker = CreateFrame("Frame", nil, parent)
    marker:EnableMouse(false)
    marker.parts = {}
    for i = 1, 3 do marker.parts[i] = marker:CreateTexture(nil, "ARTWORK") end
    return marker
end

function HA.StyleMarker(marker)
    local look = HA.db.looks[HA.db.style]
    marker.span = look.size
    marker:SetSize(look.size, look.size)
    local rgb = tonumber(look.color, 16)
    local r, g, b = math.floor(rgb/65536), math.floor(rgb/256)%256, rgb%256
    local gold = HA.db.style == "goldSparkle"
    for _, part in ipairs(marker.parts) do part:SetShown(not gold) end
    if gold then
        marker:SetScript("OnUpdate", nil)
        HA.ShowGoldSparkle(marker, look, r/255, g/255, b/255)
        return
    end
    if marker.sparkle then
        marker.sparkle:SetScript("OnUpdate", nil)
        marker.sparkle:Hide()
    end
    if HA.db.drift then
        if not marker.flight then HA.StartFlight(marker) end
    else
        marker.flight = nil
    end
    marker:SetScript("OnUpdate", HA.db.drift and drift or nil)
    local brightness = look.brightness / (100*255)
    for i, part in ipairs(marker.parts) do
        part:ClearAllPoints()
        part:SetTexture(HA.art .. "Firefly")
        part:SetVertexColor(r*brightness, g*brightness, b*brightness)
        local size = marker.span * fireflies[i][3]
        part:SetSize(size, size)
        placeFly(marker, i)
    end
end
