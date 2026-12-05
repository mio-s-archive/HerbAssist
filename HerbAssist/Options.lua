local _, HA = ...
local panel
local minimapButton

local function readCVar(name)
    if not (C_CVar and C_CVar.GetCVar and issecretvalue) then return end
    local ok, value = pcall(C_CVar.GetCVar, name)
    if ok and not issecretvalue(value) then return value end
end

local function readArc()
    local value = readCVar("SoftTargetInteractArc")
    if value == "0" or value == "1" or value == "2" then return value end
end

local function setDirection(before, wanted)
    if InCombatLockdown() or not (C_CVar and C_CVar.SetCVar) then return false end
    local ok = pcall(C_CVar.SetCVar, "SoftTargetInteractArc", wanted)
    if not ok or readArc() ~= wanted then return false end
    HA.db.previousArc = wanted == "2" and before or nil
    HA.db.keepInteractDirection = wanted ~= "2"
    return true
end

local function missingSetup()
    local mode = readCVar("SoftTargetInteract")
    local icons = readCVar("SoftTargetIconGameObject")
    if icons ~= "0" and icons ~= "1" then return end
    local needsInteract
    if mode == "0" or mode == "3" then
        needsInteract = mode == "0"
    elseif (mode == "1" or mode == "2") and IsUsingGamepad then
        local ok, gamepad = pcall(IsUsingGamepad)
        if not ok or issecretvalue(gamepad) or type(gamepad) ~= "boolean" then return end
        needsInteract = (mode == "1" and not gamepad) or (mode == "2" and gamepad)
    else
        return
    end
    local arc = readArc()
    local needsArc = (arc == "0" or arc == "1") and not HA.db.keepInteractDirection
    return needsInteract, icons == "0", needsArc and arc or nil
end

local function enableMinimapDrag(button)
    local function place()
        local angle = math.rad(HA.db.minimapAngle)
        button:ClearAllPoints()
        button:SetPoint("CENTER", Minimap, "CENTER",
            math.cos(angle) * Minimap:GetWidth() / 2,
            math.sin(angle) * Minimap:GetHeight() / 2)
    end
    local function followCursor()
        local cx, cy = Minimap:GetCenter()
        local w, h = Minimap:GetWidth(), Minimap:GetHeight()
        if not cx or not cy or w <= 0 or h <= 0 then return end
        local x, y = GetCursorPosition()
        local scale = Minimap:GetEffectiveScale()
        local dx, dy = (x / scale - cx) / w, (y / scale - cy) / h
        if dx == 0 and dy == 0 then return end
        HA.db.minimapAngle = math.deg(math.atan2(dy, dx))
        place()
    end

    local dragged = false
    button:RegisterForDrag("LeftButton")
    button:SetScript("OnMouseDown", function() dragged = false end)
    button:SetScript("OnDragStart", function()
        dragged = true
        if HA.db.minimapLocked then return end
        GameTooltip:Hide()
        followCursor()
        button:SetScript("OnUpdate", followCursor)
    end)
    button:SetScript("OnDragStop", function()
        button:SetScript("OnUpdate", nil)
        if not HA.db.minimapLocked then followCursor() end
    end)
    button:SetScript("OnHide", function() button:SetScript("OnUpdate", nil) end)
    button:SetScript("OnClick", function()
        if not dragged then HA.ToggleOptions() end
    end)
    Minimap:HookScript("OnSizeChanged", place)
    place()
end

function HA.RefreshMinimapButton()
    if not HA.db.showMinimapButton then
        if minimapButton then minimapButton:Hide() end
        return
    end
    if not Minimap then return end
    if not minimapButton then
        local button = CreateFrame("Button", "HerbAssistMinimapButton", Minimap)
        button:SetSize(32, 32)
        enableMinimapDrag(button)
        button:SetFrameLevel(Minimap:GetFrameLevel() + 8)
        local icon = button:CreateTexture(nil, "ARTWORK")
        icon:SetSize(20, 20)
        icon:SetPoint("CENTER")
        icon:SetTexture("Interface\\Icons\\INV_Misc_Herb_07")
        icon:SetTexCoord(.08, .92, .08, .92)
        local border = button:CreateTexture(nil, "OVERLAY")
        border:SetSize(54, 54)
        border:SetPoint("TOPLEFT")
        border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
        button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")
        button:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:SetText("HerbAssist")
            GameTooltip:AddLine("Click to open or close settings.", 1, 1, 1)
            GameTooltip:AddLine(HA.db.minimapLocked and "Position locked." or "Drag to move around the minimap.", 1, 1, 1)
            GameTooltip:Show()
        end)
        button:SetScript("OnLeave", function() GameTooltip:Hide() end)
        minimapButton = button
    end
    if HA.db.minimapLocked then minimapButton:SetScript("OnUpdate", nil) end
    minimapButton:Show()
end

local function makeOptions()
    local frame = CreateFrame("Frame", "HerbAssistOptions", UIParent)
    local width, compactHeight, detailHeight = 396, 202, 382
    local inset = 22
    local right = width - inset
    frame:SetSize(width, compactHeight)
    frame:SetPoint("CENTER")
    frame:SetMovable(true)
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:Hide()
    local border = CreateFrame("Frame", nil, frame, "DialogBorderTemplate")
    border:SetAllPoints(frame)
    border.Bg:SetAlpha(.90)
    local header = CreateFrame("Frame", nil, frame, "DialogHeaderTemplate")
    header:ClearAllPoints()
    header:SetPoint("TOP", frame, "TOP", 0, 0)
    header:SetHeaderFont("GameFontNormalMed1")
    header:Setup("HerbAssist")
    local details = CreateFrame("Frame", nil, frame)
    details:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -compactHeight)
    details:SetSize(width, detailHeight)
    details:Hide()
    local function label(value, x, y, font, parent)
        parent = parent or frame
        local text = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
        text:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
        text:SetText(value)
        return text
    end
    local function button(title, x, y, w, click, parent)
        parent = parent or frame
        local control = CreateFrame("Button", nil, parent, "MainMenuFrameButtonTemplate")
        control:SetNormalFontObject("GameFontHighlight")
        control:SetHighlightFontObject("GameFontHighlight")
        control:SetDisabledFontObject("GameFontDisable")
        control:SetSize(w, 24)
        control:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y-2)
        control:SetHitRectInsets(0, 0, -2, -2)
        control:SetText(title)
        control:SetScript("OnClick", click)
        return control
    end
    local titleBar = CreateFrame("Frame", nil, frame)
    titleBar:SetPoint("TOPLEFT")
    titleBar:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -36, 0)
    titleBar:SetHeight(38)
    titleBar:EnableMouse(true)
    titleBar:RegisterForDrag("LeftButton")

    -- Fractions of the available space keep the window reachable after a resize.
    local function placeWindow()
        local pos = HA.db.windowPosition
        frame:ClearAllPoints()
        if type(pos) == "table" and type(pos.x) == "number" and pos.x >= 0 and pos.x <= 1
            and type(pos.y) == "number" and pos.y >= 0 and pos.y <= 1 then
            frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT",
                pos.x * math.max(0, UIParent:GetWidth() - frame:GetWidth()),
                pos.y * math.max(0, UIParent:GetHeight() - frame:GetHeight()))
        else
            frame:SetPoint("CENTER", UIParent, "CENTER")
        end
    end
    local moving = false
    local function stopMoving()
        if not moving then return end
        frame:StopMovingOrSizing()
        moving = false
        frame:SetUserPlaced(false)
        local x, y = frame:GetLeft(), frame:GetBottom()
        if x and y then
            local width = math.max(1, UIParent:GetWidth() - frame:GetWidth())
            local height = math.max(1, UIParent:GetHeight() - frame:GetHeight())
            HA.db.windowPosition = {
                x = math.max(0, math.min(1, x / width)),
                y = math.max(0, math.min(1, y / height)),
            }
        end
    end
    titleBar:SetScript("OnDragStart", function()
        frame:StartMoving()
        moving = true
    end)
    titleBar:SetScript("OnDragStop", stopMoving)
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -8, -6)
    close:SetScript("OnClick", function() frame:Hide() end)
    tinsert(UISpecialFrames, "HerbAssistOptions")

    local stage = CreateFrame("Frame", nil, details)
    local previewWidth, previewHeight, previewDrop = width-2*inset, 128, 23
    stage:SetPoint("TOPLEFT", details, "TOPLEFT", inset, -198)
    stage:SetSize(previewWidth, previewHeight)
    stage:SetClipsChildren(true)
    local scene = stage:CreateTexture(nil, "BACKGROUND")
    scene:SetAllPoints()
    scene:SetTexture(HA.art .. "Meadow")
    -- The 2:1 meadow has its herb in the center. Crop it around the same
    -- anchor as the flies, allowing extra clearance above the flower.
    scene:SetTexCoord(0, 1, .5-(previewHeight+2*previewDrop)/previewWidth,
        .5+(previewHeight-2*previewDrop)/previewWidth)
    local preview = HA.CreateMarker(stage)
    preview:SetPoint("CENTER", stage, "CENTER", 0, -previewDrop)
    local night = false
    button("Try shade", inset, 336, 116, function(self)
        night = not night
        local level = night and .37 or 1
        scene:SetVertexColor(level, level, level)
        self:SetText(night and "Try sun" or "Try shade")
    end, details)

    local controls = {}
    local edit = CreateFrame("EditBox", nil, details, "InputBoxTemplate")
    local steadyButton, driftButton, message, colorSample, picker
    local fireflyButton, sparkleButton, resetButton
    local function sync()
        local look = HA.db.looks[HA.db.style]
        local gold = HA.db.style == "goldSparkle"
        fireflyButton.check:SetShown(not gold)
        sparkleButton.check:SetShown(gold)
        resetButton:SetText(gold and "Reset Gold Sparkle" or "Reset Fireflies")
        HA.StyleMarker(preview)
        for field, row in pairs(controls) do
            row.value:SetText(tostring(look[field]) .. row.unit)
            row.less:SetEnabled(look[field] > row.min)
            row.more:SetEnabled(look[field] < row.max)
        end
        edit:SetText(look.color:upper())
        picker:SetText(look.color:upper())
        local color = tonumber(look.color, 16)
        colorSample:SetColorTexture(math.floor(color/65536)/255, math.floor(color/256)%256/255, color%256/255)
        steadyButton.check:SetShown(not HA.db.drift)
        driftButton.check:SetShown(HA.db.drift)
        message:SetText("Preview")
    end
    local function changed()
        sync()
        HA.OnLookChanged()
    end

    local function stepper(field, title, y, unit, step, min, max)
        label(title, inset, y+7)
        local row = { min = min, max = max, unit = unit }
        row.value = label("", right-162, y+7)
        row.value:SetWidth(52)
        row.value:SetJustifyH("RIGHT")
        local function stepBy(delta)
            local look = HA.db.looks[HA.db.style]
            look[field] = math.max(min, math.min(max, look[field]+delta))
            changed()
        end
        row.less = button("−", right-96, y, 45, function() stepBy(-step) end)
        row.more = button("+", right-45, y, 45, function() stepBy(step) end)
        controls[field] = row
    end
    stepper("size", "Marker size", 88, " pt", 8, 64, 160)
    stepper("brightness", "Brightness", 129, "%", 5, 50, 100)

    local disclosure = CreateFrame("Button", nil, frame)
    disclosure:SetPoint("TOPLEFT", frame, "TOPLEFT", inset, -168)
    disclosure:SetSize(168, 28)
    local foldMark = disclosure:CreateTexture(nil, "ARTWORK")
    foldMark:SetSize(16, 16)
    foldMark:SetPoint("LEFT")
    local disclosureLabel = disclosure:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    disclosure:SetFontString(disclosureLabel)
    disclosureLabel:ClearAllPoints()
    disclosureLabel:SetPoint("LEFT", foldMark, "RIGHT", 6, 0)
    disclosure:SetText("More settings")
    disclosure:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    foldMark:SetTexture("Interface\\Buttons\\UI-PlusButton-Up")
    local function expand(show)
        local left, top = frame:GetLeft(), frame:GetTop()
        frame:SetHeight(compactHeight + (show and detailHeight or 0))
        if left and top then
            frame:ClearAllPoints()
            frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
        end
        details:SetShown(show)
        foldMark:SetTexture(show and "Interface\\Buttons\\UI-MinusButton-Up" or "Interface\\Buttons\\UI-PlusButton-Up")
        if not show then edit:ClearFocus() end
    end
    disclosure:SetScript("OnClick", function()
        expand(not details:IsShown())
    end)
    local setup, syncArc
    local function syncSetup()
        local interact, icons, arc = missingSetup()
        setup:SetShown((interact == true or icons == true or arc ~= nil) and C_CVar.SetCVar ~= nil)
        setup:SetEnabled(not InCombatLockdown())
        setup:SetText(InCombatLockdown() and "Set up after combat" or "Set up markers")
    end
    setup = button("Set up markers", right-160, 168, 160, function()
        local interact, icons, arc = missingSetup()
        if interact == nil or InCombatLockdown() or not C_CVar.SetCVar then return end
        if interact then pcall(C_CVar.SetCVar, "SoftTargetInteract", "3") end
        if icons then pcall(C_CVar.SetCVar, "SoftTargetIconGameObject", "1") end
        local directionApplied = not arc or setDirection(arc, "2")
        local stillInteract, stillIcons = missingSetup()
        syncSetup()
        syncArc()
        if not directionApplied then print("HerbAssist: WoW could not apply the all-around direction.") end
        if stillInteract == nil then
            print("HerbAssist: WoW could not confirm setup. Run /ha status beside a herb.")
        elseif stillInteract or stillIcons then
            if stillInteract then print("HerbAssist: Enable Interact Key in WoW's options to finish setup.") end
            if stillIcons then print("HerbAssist: Enable world-object icons in WoW's Interact Key options.") end
            if SettingsPanel and SettingsPanel.GetAllCategories and Settings and Settings.OpenToCategory then
                local categoryName = stillInteract and CONTROLS_LABEL or ACCESSIBILITY_GENERAL_LABEL
                local settingName = stillInteract and ENABLE_INTERACT_TEXT or INTERACT_ICONS_OPTION
                for _, category in ipairs(SettingsPanel:GetAllCategories()) do
                    if category:GetName() == categoryName then
                        Settings.OpenToCategory(category:GetID(), settingName)
                        break
                    end
                end
            end
        elseif directionApplied then
            print("HerbAssist: Markers are set up. Approach a nearby herb to try them.")
        end
    end)
    setup:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Set up markers")
        GameTooltip:AddLine("Enables missing Interact Key and world-object icon settings.", 1, 1, 1, true)
        local _, _, arc = missingSetup()
        if arc then
            GameTooltip:AddLine("Also enables all-around interaction for herbs and other objects. You can restore your direction in More settings.", 1, 1, 1, true)
        end
        GameTooltip:Show()
    end)
    setup:SetScript("OnLeave", function() GameTooltip:Hide() end)
    for _, event in ipairs({"CVAR_UPDATE", "GAME_PAD_ACTIVE_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED"}) do
        frame:RegisterEvent(event)
    end
    frame:SetScript("OnEvent", function(self)
        if self:IsVisible() then syncSetup(); syncArc() end
    end)
    local function styleButton(title, key, x, width)
        return button(title, x, 49, width, function()
            HA.db.style = key
            changed()
        end)
    end
    fireflyButton = styleButton("Fireflies", "fireflies", inset, 98)
    sparkleButton = styleButton("Gold Sparkle", "goldSparkle", inset+101, 125)
    picker = button(HA.db.looks[HA.db.style].color, right-120, 49, 120, function()
        if not ColorPickerFrame or not ColorPickerFrame.SetupColorPickerAndShow then
            expand(true)
            message:SetText("Enter a six-digit color and select Apply.")
            return
        end
        local look = HA.db.looks[HA.db.style]
        local original = look.color
        local rgb = tonumber(original, 16)
        ColorPickerFrame:SetupColorPickerAndShow({
            r = math.floor(rgb/65536)/255, g = math.floor(rgb/256)%256/255, b = rgb%256/255,
            swatchFunc = function()
                local r, g, b = ColorPickerFrame:GetColorRGB()
                look.color = string.format("%02X%02X%02X", math.floor(r*255+.5), math.floor(g*255+.5), math.floor(b*255+.5))
                changed()
            end,
            cancelFunc = function() look.color = original; changed() end,
        })
    end)
    colorSample = picker:CreateTexture(nil, "OVERLAY")
    colorSample:SetPoint("LEFT", 12, 0)
    colorSample:SetSize(12, 12)
    picker:GetFontString():ClearAllPoints()
    picker:GetFontString():SetPoint("CENTER", picker, "CENTER", 8, 0)
    edit:SetFontObject("GameFontHighlight")
    edit:SetSize(90, 28)
    label("Hex color", inset, 11, nil, details)
    edit:SetPoint("TOPLEFT", details, "TOPLEFT", right-184, -3)
    edit:SetAutoFocus(false)
    edit:SetMaxLetters(7)
    local function applyColor()
        local color = edit:GetText():match("^#?(%x%x%x%x%x%x)$")
        if not color then
            message:SetText("Enter a six-digit color, such as FFBFE4.")
            return
        end
        HA.db.looks[HA.db.style].color = color:upper()
        edit:ClearFocus()
        changed()
    end
    button("Apply", right-82, 3, 82, applyColor, details)
    edit:SetScript("OnEnterPressed", applyColor)
    edit:SetScript("OnEscapePressed", function(self) self:ClearFocus(); sync() end)

    label("Marker motion", inset, 47, nil, details)
    steadyButton = button("Steady", right-247, 39, 106, function()
        HA.db.drift = false
        changed()
    end, details)
    driftButton = button("Gentle drift", right-135, 39, 135, function()
        HA.db.drift = true
        changed()
    end, details)
    for _, choice in ipairs({fireflyButton, sparkleButton, steadyButton, driftButton}) do
        local caption = choice:GetFontString()
        caption:ClearAllPoints()
        caption:SetPoint("LEFT", choice, "LEFT", 25, 0)
        caption:SetPoint("RIGHT", choice, "RIGHT", -8, 0)
        caption:SetJustifyH("CENTER")
        choice.check = choice:CreateTexture(nil, "OVERLAY")
        choice.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
        choice.check:SetSize(16, 16)
        choice.check:SetPoint("LEFT", choice, "LEFT", 8, 0)
    end
    local positionLabel = label("Marker position", inset, 83, nil, details)
    local position = label("", right-243, 83, nil, details)
    local raise = button("Raise", right-162, 75, 78, function()
        HA.SetDrop(HA.WorldDrop(false) - 8)
    end, details)
    local lower = button("Lower", right-78, 75, 78, function()
        HA.SetDrop(HA.WorldDrop(false) + 8)
    end, details)
    local displayedDrop, displayedRoot
    HA.RefreshDrop = function()
        local drop = HA.WorldDrop(false)
        if displayedDrop == drop and displayedRoot == HA.rootSelected then return end
        displayedDrop = drop
        displayedRoot = HA.rootSelected
        positionLabel:SetText(displayedRoot and "Root position" or "Marker position")
        position:SetText(displayedRoot and "Nameplate" or drop .. " pt down")
        raise:SetEnabled(not displayedRoot and drop > 0)
        lower:SetEnabled(not displayedRoot and drop < HA.maxDrop)
    end
    label("Interact direction (WoW)", inset, 119, nil, details)
    local arcButton
    syncArc = function()
        local arc = readArc()
        if arc and arc ~= "2" then HA.db.previousArc = nil end
        local canRestore = HA.db.previousArc == "0" or HA.db.previousArc == "1"
        arcButton:SetText(arc == "2" and (canRestore and "Restore previous" or "All around") or "Use all around")
        arcButton:SetEnabled(arc ~= nil and (arc ~= "2" or canRestore))
    end
    arcButton = button("", right-172, 111, 172, function()
        local before = readArc()
        if not before then return end
        local wanted = before == "2" and HA.db.previousArc or "2"
        if before == "2" and wanted ~= "0" and wanted ~= "1" then return end
        if InCombatLockdown() then message:SetText("Change Interact Key direction outside combat."); return end
        if setDirection(before, wanted) then
            message:SetText("Preview")
        else
            message:SetText("WoW did not apply the requested direction.")
        end
        syncArc()
        syncSetup()
    end, details)
    local function minimapCheckbox(title, x, setting)
        local check = CreateFrame("CheckButton", nil, details, "UICheckButtonTemplate")
        check:SetSize(24, 24)
        check:SetPoint("TOPLEFT", details, "TOPLEFT", x, -144)
        local caption = check:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        caption:SetPoint("LEFT", check, "RIGHT", 4, 0)
        caption:SetText(title)
        check:SetHitRectInsets(0, -(4 + caption:GetStringWidth()), 0, 0)
        check:SetScript("OnClick", function(self)
            HA.db[setting] = self:GetChecked() and true or false
            HA.RefreshMinimapButton()
        end)
        return check
    end
    local showMinimap = minimapCheckbox("Show minimap button", inset, "showMinimapButton")
    local lockMinimap = minimapCheckbox("Lock position", width/2 + 8, "minimapLocked")
    message = label("Preview", inset, 178, nil, details)
    resetButton = button("Reset Fireflies", right-154, 336, 154, function()
        HA.db.looks[HA.db.style] = nil
        HA.InitSettings(HA.db)
        HA.db.drift = true
        changed()
    end, details)
    frame:SetScript("OnShow", function()
        syncSetup()
        showMinimap:SetChecked(HA.db.showMinimapButton)
        lockMinimap:SetChecked(HA.db.minimapLocked)
        placeWindow()
        sync()
        HA.RefreshDrop()
        syncArc()
    end)
    frame:SetScript("OnHide", function()
        stopMoving()
        edit:ClearFocus()
    end)
    local elapsedSinceZoom = 0
    details:SetScript("OnUpdate", function(_, elapsed)
        elapsedSinceZoom = elapsedSinceZoom + elapsed
        if elapsedSinceZoom >= .125 then
            elapsedSinceZoom = 0
            HA.RefreshDrop()
        end
    end)
    return frame
end

function HA.ToggleOptions()
    if not panel then panel = makeOptions() end
    panel:SetShown(not panel:IsShown())
end
