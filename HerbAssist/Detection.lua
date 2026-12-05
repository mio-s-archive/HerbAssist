local addonName, HA = ...
local token = "softinteract"
local maxRange = 10
local driver = CreateFrame("Frame")
local probe = driver:CreateTexture()
probe:Hide()
local marker = HA.CreateMarker(UIParent)
marker:Hide()

-- File identities from wowdev/wow-listfile, including disabled and crosshair art.
local herbCursor = {
    [131018] = true, [131045] = true, [4675631] = true,
    [4675683] = true, [7958141] = true, [7958221] = true,
}

local herbPath = {
    ["interface/cursor/gatherherbs"] = true,
    ["interface/cursor/unablegatherherbs"] = true,
    ["interface/cursor/crosshair/gatherherbs"] = true,
    ["interface/cursor/crosshair/unablegatherherbs"] = true,
    ["interface/cursor/uicursorgather2x"] = true,
    ["interface/cursor/crosshair/uicrosshairgather2x"] = true,
}
local herbAtlas = {}
for _, size in ipairs({32, 48, 64, 96, 128}) do
    for _, prefix in ipairs({"cursor_", "crosshair_"}) do
        herbAtlas[prefix .. "gatherherbs_" .. size] = true
        herbAtlas[prefix .. "unablegatherherbs_" .. size] = true
    end
end
local restricted = "The client restricted this reading."
local noObject = "WoW has no world object selected."
local status = "Waiting to enter the world."
local stage

-- Gathering object template IDs. Only used for the current, in-range soft target.
local herbObjects = {}
for _, id in ipairs({
    1617, 1618, 1619, 1620, 1621, 1622, 1623, 1624, 1628, 2041, 2042, 2043,
    2044, 2045, 2046, 2866, 3730, 142140, 142141, 142142, 142143, 142144,
    142145, 176583, 176584, 176586, 176587, 176588, 176589,
    -- Forever herb variants, including zone-specific duplicates. See docs/research.md.
    657380, 657457,  -- Silverleaf
    657382, 657456,  -- Peacebloom
    657383, 657458,  -- Earthroot
    657384, 657459,  -- Mageroyal
    657385, 657460,  -- Briarthorn
    657386, 657461,  -- Bruiseweed
    657387,          -- Wild Steelbloom
    657388,          -- Kingsblood
    657389,          -- Grave Moss
    657390,          -- Liferoot
    657391,          -- Fadeleaf
    657392,          -- Khadgar's Whisker
    657393,          -- Wintersbite
    657394,          -- Stranglekelp
    657395,          -- Firebloom
    657396,          -- Purple Lotus
    657397,          -- Goldthorn
    657398, 657468,  -- Arthas' Tears
    657399, 657462,  -- Sungrass
    657400,          -- Blindweed
    657401,          -- Ghost Mushroom
    657402, 657463,  -- Gromsblood
    657403, 657464,  -- Golden Sansam
    657404, 657465,  -- Dreamfoil
    657405, 657466,  -- Mountain Silversage
    657406,          -- Icecap
    657408, 657467,  -- Plaguebloom
    657409,          -- Black Lotus
    657410,          -- Demonsage
    657411,          -- Marefoil
    657454,          -- Wilted Peacebloom
    657455,          -- Stunted Silverleaf
}) do herbObjects[id] = true end

local rootObjects = {
    [1619] = true, [3726] = true, [657383] = true, [657458] = true, -- Earthroot
    [2041] = true, [657390] = true, -- Liferoot
}

local function displayValue(value)
    if type(value) == "number" then return tostring(value) end
    if type(value) == "string" then return value:sub(1, 128):gsub("[|%c]", "?") end
    return "none"
end

local function readCursor(unit, lowPriority, preferGamepad, details, label)
    probe:SetTexture(nil)
    local assigned = SetUnitCursorTexture(probe, unit, nil, lowPriority, preferGamepad)
    if issecretvalue(assigned) then return false, restricted end
    if assigned ~= true then
        if details then details[#details+1] = label .. ": no cursor" end
        return false
    end
    -- A named atlas can share its underlying file with unrelated cursor images.
    local atlas = probe:GetAtlas()
    if issecretvalue(atlas) then return false, restricted end
    if type(atlas) == "string" and atlas ~= "" then
        if details then details[#details+1] = label .. " atlas=" .. displayValue(atlas) end
        return herbAtlas[atlas:lower()] == true, nil, true
    end
    local texture = probe:GetTexture()
    if issecretvalue(texture) then return false, restricted end
    if type(texture) == "string" then
        local path = texture:lower():gsub("\\", "/"):gsub("%.blp$", "")
        if herbPath[path] then return true end
    elseif herbCursor[texture] then
        return true
    end
    local file = probe:GetTextureFileID()
    if issecretvalue(file) then return false, restricted end
    if details then
        details[#details+1] = label .. " texture=" .. displayValue(texture) .. " file=" .. displayValue(file)
    end
    return herbCursor[file] == true, nil, true
end

local function numberedUnit(unit)
    return type(unit) == "string" and unit:match("^nameplate%d+$")
end

local function identifyHerb(plate, details)
    local unit = plate and plate.GetUnit and plate:GetUnit()
    if issecretvalue(unit) then return false, restricted end
    if type(unit) == "string" and unit ~= "" and unit ~= token then
        local same = UnitIsUnit(unit, token)
        if issecretvalue(same) then return false, restricted end
        if same ~= true then return false, "The nameplate no longer belongs to the selected object." end
    else
        unit = token
    end
    -- Match the native nameplate driver's cursor arguments, using our own texture.
    local herb, failure, nativeCursor = readCursor(unit, nil, true, details, "Icon")
    if failure then return false, failure end
    local softCursor
    if not herb then
        herb, failure, softCursor = readCursor(token, true, false, details, "Interact")
        if failure then return false, failure end
    end

    -- A confirmed herb cursor is sufficient for normal placement when its model is unknown.
    local ok, guid = pcall(UnitGUID, token)
    if not ok or issecretvalue(guid) then
        if herb then return true, nil, false, nil, unit end
        return false, restricted
    end
    local entry
    if type(guid) == "string" then
        local id = guid:match("^GameObject%-%d+%-%d+%-%d+%-%d+%-(%d+)%-%x+$")
        entry = tonumber(id)
    end
    if details then details[#details+1] = "Object template=" .. displayValue(entry) end
    if rootObjects[entry] then return true, nil, true, guid, unit end
    if herb or herbObjects[entry] then return true, nil, false, entry and guid, unit end
    if not nativeCursor and not softCursor then return false, "The selected object has no recognized herb identity." end
    return false, "The selected object could not be identified as a herb."
end

local function trainedHerbalism(skillLine)
    if not (C_SkillInfo and C_SkillInfo.GetSkillLineInfoByID) then return false end
    local info = C_SkillInfo.GetSkillLineInfoByID(skillLine)
    if issecretvalue(info) or type(info) ~= "table" then return false end
    local rank = info.rank
    return not issecretvalue(rank) and type(rank) == "number" and rank > 0
end

local cultivation = 20552
local function gatheringEligibility()
    if trainedHerbalism(182) or trainedHerbalism(2944) then
        return true, "Herbalism trained."
    end
    -- The spell bank defaults to the player. Race alone does not establish readiness.
    local known = C_SpellBook.IsSpellKnown(cultivation)
    if issecretvalue(known) then return false, restricted end
    if known ~= true then return false, "Requires trained Herbalism or ready Cultivation." end
    local passive = C_Spell.IsSpellPassive(cultivation)
    if issecretvalue(passive) then return false, restricted end
    if passive ~= false then return false, "Active Cultivation is required without Herbalism." end

    local cooldown = C_Spell.GetSpellCooldown(cultivation)
    if issecretvalue(cooldown) or type(cooldown) ~= "table" then
        return false, "Cultivation readiness is unavailable."
    end
    local enabled, active = cooldown.isEnabled, cooldown.isActive
    if issecretvalue(enabled) or issecretvalue(active) then return false, restricted end
    if active == true then return false, "Cultivation is on cooldown." end
    if enabled ~= true or active ~= false then return false, "Cultivation is not ready." end
    local usable = C_Spell.IsSpellUsable(cultivation)
    if issecretvalue(usable) then return false, restricted end
    if usable ~= true then return false, "Cultivation is currently unavailable." end
    return true, "Cultivation ready."
end

local function selectedPlate(details)
    stage = "soft target"
    if not issecretvalue then return nil, "The client's restricted-value check is unavailable." end
    local object = UnitIsGameObject(token)
    if issecretvalue(object) then return nil, restricted end
    if object ~= true then return nil, noObject end
    stage = "gathering eligibility"
    local eligible, eligibility = gatheringEligibility()
    if not eligible then return nil, eligibility end
    if details then details[#details+1] = eligibility end
    stage = "range"
    local squared, checked
    if UnitDistanceSquared then squared, checked = UnitDistanceSquared(token) end
    if issecretvalue(squared) or issecretvalue(checked) then return nil, restricted end
    if checked == true then
        if type(squared) ~= "number" or not (squared >= 0) then return nil, "Distance unavailable." end
        if details then details[#details+1] = ("Measured distance to selected object: %.1f yd. HerbAssist limit: %d yd."):format(math.sqrt(squared), maxRange) end
        if squared > maxRange * maxRange then return nil, "The selected object is beyond " .. maxRange .. " yards." end
    else
        local reachable = UnitIsInInteractRange(token)
        if issecretvalue(reachable) then return nil, restricted end
        if reachable == true then
            if details then details[#details+1] = "Exact distance unavailable; within interaction reach." end
        elseif reachable == false and C_CVar and C_CVar.GetCVar then
            -- Forever can select objects outside the configured range when they
            -- are already interactable. That exception does not apply here.
            local setting = C_CVar.GetCVar("SoftTargetInteractRange")
            if issecretvalue(setting) then return nil, restricted end
            local limit = tonumber(setting)
            if not (limit and limit > 0 and limit <= maxRange) then
                return nil, "Outside gathering reach; exact distance unavailable and native selection range does not establish the " .. maxRange .. "-yard limit."
            end
            if details then details[#details+1] = "Exact distance unavailable; native selection limit " .. limit .. " yd (outside gathering reach)." end
        else
            return nil, "WoW has not confirmed a short range for this object."
        end
    end

    stage = "nameplate"
    local plate = C_NamePlate.GetNamePlateForUnit(token, false)
    if issecretvalue(plate) then return nil, restricted end
    if not plate then return nil, "No ordinary world anchor for the selected object." end
    if plate:IsForbidden() then return nil, restricted end
    local visible = plate:IsVisible()
    if issecretvalue(visible) then return nil, restricted end
    if visible ~= true then return nil, "The selected object's nameplate is hidden." end
    stage = "herb cursor"
    local herb, reason, root, guid, unit = identifyHerb(plate, details)
    if not herb then return nil, reason end
    return plate, nil, root, guid, unit
end

local anchor, appliedDrop, anchorGUID, anchorUnit, lastPlateResult

local function finiteNumber(value)
    return type(value) == "number" and value > -math.huge and value < math.huge
end

local function livePosition(unit)
    if not UnitPosition then return end
    local x, y, z, map = UnitPosition(unit)
    if issecretvalue(x) or issecretvalue(y) or issecretvalue(z) or issecretvalue(map) then
        return nil, restricted
    end
    if finiteNumber(x) and finiteNumber(y) and finiteNumber(z) and finiteNumber(map)
        and map >= 0 and not (x == 0 and y == 0 and z == 0) then
        return x, y, z, map
    end
end

local function previousPlateRange(unit, details)
    local squared, checked
    if UnitDistanceSquared then squared, checked = UnitDistanceSquared(unit) end
    if issecretvalue(squared) or issecretvalue(checked) then return false, restricted end
    local source = "nameplate distance"
    if checked ~= true then
        squared = nil -- WoW may return a number even when the check failed.
        local x, y, z, map = livePosition(unit)
        if y == restricted then return false, restricted end
        if x then
            local px, py, pz, playerMap = livePosition("player")
            if py == restricted then return false, restricted end
            if px and playerMap ~= map then return false, "Herb and player positions are on different maps." end
            if px then
                squared = (x-px)^2 + (y-py)^2 + (z-pz)^2
                source = "distance from live positions"
            end
        end
        if not squared then
            local reach = UnitIsInInteractRange(unit)
            if issecretvalue(reach) then return false, restricted end
            if reach == true then
                if details then details[#details+1] = "Same herb within gathering reach; exact distance unavailable." end
                return true
            end
            if reach == false then return false, "Same herb outside gathering reach; distance unavailable." end
            return false, "Same herb nameplate visible; distance and gathering reach unavailable."
        end
    end
    if not finiteNumber(squared) or squared < 0 then return false, "Invalid nameplate distance." end
    if squared > maxRange * maxRange then return false, "Same herb nameplate visible; beyond 10 yards." end
    if details then details[#details+1] = ("Verified %s: %.1f yd."):format(source, math.sqrt(squared)) end
    return true
end

-- Check only the previous herb's own ordinary plate. A recycled frame or a
-- shared object template cannot establish that this is the same plant.
local function checkPreviousPlate(details)
    stage = "previous nameplate"
    if anchor:IsForbidden() then return nil, restricted end
    local visible = anchor:IsVisible()
    if issecretvalue(visible) then return nil, restricted end
    if not visible then return nil, "The previous herb's nameplate is hidden." end
    local unit = anchor.GetUnit and anchor:GetUnit()
    if issecretvalue(unit) then return nil, restricted end
    -- The driver can clear the frame's token during a removal notification.
    -- A saved token is only a lookup key; verify the live frame and full GUID below.
    if unit == nil or unit == token or unit == "" then unit = anchorUnit end
    if not numberedUnit(unit) then
        return nil, "The previous frame has no independent nameplate unit."
    end
    local plate = C_NamePlate.GetNamePlateForUnit(unit, false)
    if issecretvalue(plate) then return nil, restricted end
    if plate ~= anchor then return nil, "WoW no longer provides the previous herb's nameplate." end
    if not anchorGUID then return nil, "Nameplate visible; original herb identity unavailable." end
    local guid = UnitGUID(unit)
    if issecretvalue(guid) then return nil, restricted end
    if not guid then return nil, "Nameplate visible; current object identity unavailable." end
    if guid ~= anchorGUID then return nil, "WoW reassigned the previous herb's nameplate." end
    local occupied = UnitExists(token)
    if issecretvalue(occupied) then return nil, restricted end
    if occupied then return nil, "Same herb nameplate visible; WoW selected another interaction target." end
    local eligible, reason = gatheringEligibility()
    if not eligible then return nil, reason end

    -- The interaction selection range no longer applies to this unit.
    stage = "previous nameplate distance"
    local inRange, rangeReason = previousPlateRange(unit, details)
    if not inRange then return nil, rangeReason end
    return plate, nil, HA.rootSelected, guid, unit
end

local function clear()
    HA.rootSelected = nil
    marker:Hide()
    marker:ClearAllPoints()
    anchor, anchorGUID, anchorUnit = nil, nil, nil
end

local function refresh(details)
    local plate, reason, root, guid, unit = selectedPlate(details)
    local turnedAway = reason == noObject
    if turnedAway and anchor then
        plate, reason, root, guid, unit = checkPreviousPlate(details)
    end
    if not plate then
        if anchor then lastPlateResult = reason end
        status = turnedAway and lastPlateResult and ("Last herb check: " .. lastPlateResult) or reason
        if anchor then clear() end
        return
    end
    stage = "marker placement"
    lastPlateResult = nil
    if plate ~= anchor or not guid or guid ~= anchorGUID then anchorUnit = nil end
    anchorUnit = numberedUnit(unit) or anchorUnit
    anchorGUID = guid
    HA.rootSelected = root
    local drop = HA.WorldDrop(true)
    if anchor ~= plate and HA.db.style == "fireflies" and HA.db.drift then HA.StartFlight(marker) end
    if anchor ~= plate or appliedDrop ~= drop then
        marker:ClearAllPoints()
        marker:SetPoint("CENTER", plate, "CENTER", 0, -drop)
        anchor = plate
        appliedDrop = drop
    end
    marker:Show()
    status = turnedAway and "Showing the marker on the same herb's visible nameplate." or "Showing the marker on the selected herb."
end

-- Restrictions may change between querying a frame and anchoring to it.
local function safeRefresh(details)
    local ok = pcall(refresh, details)
    if not ok then
        status = "The client could not complete the " .. stage .. " check."
        lastPlateResult = status
        clear()
    end
end

local inWorld = false
-- Two voluntary samples of the player's own position; discarded after use.
local measureStart
local function measure()
    if not inWorld or InCombatLockdown() or not UnitPosition or not issecretvalue then
        measureStart = nil
        print("HerbAssist: position measurement is unavailable here.")
        return
    end
    local ok, x, y, z, map = pcall(livePosition, "player")
    if not ok or not x then
        measureStart = nil
        print("HerbAssist: WoW did not supply a readable player position. Measurement cleared.")
        return
    end
    if not measureStart or measureStart.map ~= map then
        measureStart = {x=x, y=y, z=z, map=map}
        print("HerbAssist: starting spot marked. Run /herbassist measure again at the icon or Fireflies threshold.")
        return
    end
    local yards = math.sqrt((x-measureStart.x)^2 + (y-measureStart.y)^2 + (z-measureStart.z)^2)
    measureStart = nil
    print(("HerbAssist: %.1f yd straight-line distance between your two spots."):format(yards))
end
local function command(message)
    local action, argument = (message or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    if action == "measure" then measure(); return end
    if action == "drop" then
        if HA.rootSelected then
            print("HerbAssist: this root follows its nameplate automatically.")
            return
        end
        local value = tonumber(argument:match("^%d+$") or "")
        if value and value <= HA.maxDrop then
            HA.SetDrop(value)
        end
        print(("HerbAssist: current marker drop %d UI points. Use /herbassist drop 0-%d to calibrate here."):format(HA.WorldDrop(false), HA.maxDrop))
        return
    end
    if action ~= "status" then
        HA.ToggleOptions()
        return
    end
    local details = {}
    if inWorld then safeRefresh(details) end
    print("HerbAssist 0.1.31: " .. status)
    if #details > 0 and status ~= restricted then print(table.concat(details, " / ")) end
    if C_CVar and C_CVar.GetCVar and issecretvalue then
        local readings = {}
        for _, name in ipairs({"SoftTargetInteract", "SoftTargetIconGameObject", "SoftTargetNameplateInteract", "SoftTargetInteractArc", "SoftTargetInteractRange", "SoftTargetInteractOnlyInRange"}) do
            local ok, value = pcall(C_CVar.GetCVar, name)
            if ok and not issecretvalue(value) and type(value) == "string" then
                readings[#readings+1] = name .. "=" .. value
            end
        end
        if #readings > 0 then print(table.concat(readings, "  ")) end
    end
end
local elapsedSinceCheck = 0
local function update(_, elapsed)
    elapsedSinceCheck = elapsedSinceCheck + elapsed
    if elapsedSinceCheck >= .125 then
        elapsedSinceCheck = 0
        safeRefresh()
    end
end

-- Version 0.1.30 recorded "0" only when it temporarily enabled this CVar.
-- Finish an interrupted restore once, independently of selection or marker style.
local function finishTrialRestore()
    if HA.db.restoreInteractPlate ~= "0" or InCombatLockdown() then return end
    if not (C_CVar and C_CVar.GetCVar and C_CVar.SetCVar and issecretvalue) then return end
    local name = "SoftTargetNameplateInteract"
    local ok, value = pcall(C_CVar.GetCVar, name)
    if not ok or issecretvalue(value) then return end
    if value == "1" then
        if not pcall(C_CVar.SetCVar, name, "0") then return end
        ok, value = pcall(C_CVar.GetCVar, name)
    end
    if ok and not issecretvalue(value) and value == "0" then HA.db.restoreInteractPlate = nil end
end

driver:RegisterEvent("ADDON_LOADED")
driver:SetScript("OnEvent", function(self, event, name)
    if event == "ADDON_LOADED" then
        if name ~= addonName then return end
        self:UnregisterEvent(event)
        HerbAssistDB = HA.InitSettings(HerbAssistDB)
        HerbAssistDB.herbInteractPlate = nil
        HA.StyleMarker(marker)
        HA.OnLookChanged = function() HA.StyleMarker(marker) end
        SLASH_HERBASSIST1 = "/herbassist"
        SLASH_HERBASSIST2 = "/ha"
        SlashCmdList.HERBASSIST = command
        for _, watched in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_LEAVING_WORLD",
            "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_SOFT_INTERACT_CHANGED",
            "NAME_PLATE_UNIT_REMOVED", "NAME_PLATE_UNIT_ADDED" }) do
            self:RegisterEvent(watched)
        end
    elseif event == "PLAYER_LEAVING_WORLD" then
        measureStart = nil
        inWorld = false
        lastPlateResult = nil
        status = "Waiting to enter the world."
        self:SetScript("OnUpdate", nil)
        clear()
    else
        if event == "PLAYER_ENTERING_WORLD" then
            inWorld = true
            finishTrialRestore()
            HA.RefreshMinimapButton()
        elseif event == "PLAYER_REGEN_ENABLED" then
            finishTrialRestore()
        elseif event == "PLAYER_REGEN_DISABLED" then
            measureStart = nil
        end
        if not inWorld then return end
        if event == "NAME_PLATE_UNIT_REMOVED" then
            if anchor then
                local ok, unit
                if not anchor:IsForbidden() and anchor.GetUnit then ok, unit = pcall(anchor.GetUnit, anchor) end
                if not ok or issecretvalue(unit) or issecretvalue(name) then
                    lastPlateResult = "The nameplate removal could not be read safely."
                    clear()
                elseif numberedUnit(name) and (name == anchorUnit or name == unit) then
                    lastPlateResult = "WoW removed the herb's nameplate."
                    clear()
                elseif not numberedUnit(name) or not numberedUnit(unit) then
                    -- The event is ambiguous. Hide until the next live check of
                    -- the selected herb or of the previous plate, identity and range.
                    marker:Hide()
                end
            end
        else
            safeRefresh()
        end
        self:SetScript("OnUpdate", update)
    end
end)
