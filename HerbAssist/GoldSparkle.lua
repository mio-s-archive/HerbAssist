local _, HA = ...
local starCount = 4

-- Adapted from Lueur 1.4.0's Sparkle effect. See THIRD_PARTY_NOTICES.txt.
local function layer(group, asset, level, blend)
    local texture = group:CreateTexture(nil, level)
    texture:SetTexture(HA.art .. asset)
    texture:SetBlendMode(blend)
    texture:SetPoint("CENTER", group, "CENTER")
    return texture
end

local function scatter(star)
    local angle = math.random() * 2 * math.pi
    local radius = math.sqrt(math.random()) * .4
    star.x, star.y = math.cos(angle) * radius, math.sin(angle) * radius
    star.life = 1.0 + .9 * math.random()
    star.scale = .55 + .75 * math.random()
end

local function createGroup(marker)
    local group = CreateFrame("Frame", nil, marker)
    group:SetAllPoints(marker)
    group:EnableMouse(false)
    group.shade = layer(group, "Lueurglow", "BACKGROUND", "BLEND")
    group.haze = layer(group, "Lueurglow", "BORDER", "ADD")
    group.dust, group.stars = {}, {}
    group.time = 0
    for i = 1, 3 do group.dust[i] = layer(group, "Lueurglow", "ARTWORK", "ADD") end
    for i = 1, starCount do
        local star = { texture = layer(group, "Lueurflare", "OVERLAY", "ADD") }
        scatter(star)
        star.age = star.life * (i - .5) / starCount
        group.stars[i] = star
    end
    return group
end

local function draw(group, elapsed)
    group.time = group.time + elapsed
    local size, t = group.size, group.time
    local breath = (.5 + .5 * math.sin(t * 1.6))
    local diameter = size * (1.45 + .08 * breath)
    group.haze:SetSize(diameter, diameter)
    group.haze:SetAlpha(.48 * (.90 + .10 * breath))
    for i, mote in ipairs(group.dust) do
        local climb = (t * .14 + (i - .5) / #group.dust) % 1
        local x = (i - 2) * .24 + math.sin(t * .9 + i * 2.3) * .05
        mote:SetPoint("CENTER", group, "CENTER", x * size, (climb - .45) * .8 * size)
        mote:SetAlpha(.75 * math.sin(math.pi * climb))
    end
    for _, star in ipairs(group.stars) do
        star.age = star.age + elapsed
        if star.age >= star.life then
            scatter(star)
            star.age = -.5 * math.random()
        end
        -- Steady keeps every star legible even if motion stopped between glints.
        local shine = group.steady and .8 or math.sin(math.pi * math.max(0, star.age) / star.life)
        local width = size * .48 * star.scale * (.4 + .6 * shine)
        star.texture:SetSize(width, width)
        star.texture:SetPoint("CENTER", group, "CENTER", star.x * size, star.y * size)
        star.texture:SetAlpha(.84 * shine)
    end
end

function HA.ShowGoldSparkle(marker, look, r, g, b)
    local group = marker.sparkle or createGroup(marker)
    marker.sparkle = group
    group.size, group.steady = look.size, not HA.db.drift
    group:SetAlpha(look.brightness / 100)
    group.shade:SetSize(look.size * 1.9, look.size * 1.9)
    group.shade:SetVertexColor(0, 0, 0, .28)
    group.haze:SetVertexColor(r, g, b)
    for _, mote in ipairs(group.dust) do
        mote:SetSize(look.size * .11, look.size * .11)
        mote:SetVertexColor(.22 + .78*r, .22 + .78*g, .22 + .78*b)
    end
    for _, star in ipairs(group.stars) do
        star.texture:SetVertexColor(.48 + .52*r, .48 + .52*g, .48 + .52*b)
    end
    draw(group, 0)
    group:SetScript("OnUpdate", HA.db.drift and draw or nil)
    group:Show()
end
