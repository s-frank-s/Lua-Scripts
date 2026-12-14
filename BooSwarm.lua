local booSwarm = {}

local booImages = {
    Graphics.loadImageResolved("BooSwarm/Boo1.png"),
    Graphics.loadImageResolved("BooSwarm/Boo2.png"),
    Graphics.loadImageResolved("BooSwarm/Boo3.png"),
    Graphics.loadImageResolved("BooSwarm/Boo4.png")
}

local boos = {}

--Boo Settings
local SWAY = 40
local BOB  = 20
local SWOOP_TIME = 5 * 60
local U_WIDTH = 96
local U_GAP   = 48
local U_DEPTH = 64
local SHY_RADIUS = 128
local SHY_PUSH = 48
local SHY_DRIFT = 0.05


-- Each level calls this once with its own numbers
function booSwarm.create(settings)
    for _, sec in ipairs(settings.section) do
        local bounds = Section(sec).boundary
        for i = 1, settings.count do
            table.insert(boos, {
                homeX     = bounds.left + math.random() * (bounds.right - bounds.left),
                homeY     = bounds.top + math.random() * settings.height,
                phase     = math.random() * 2 * math.pi,
                speed     = 0.01 + math.random() * 0.01,
                image     = booImages[math.random(1, #booImages)],
                dangerous = settings.dangerous,
                swooping  = false,
                swoopU    = 0,
                shy       = settings.shy,
                pushX     = 0,
                pushY     = 0,
            })
        end
    end
end

function booSwarm.onInitAPI()
    registerEvent(booSwarm, "onDraw")
end

function booSwarm.onDraw()

    for _, b in ipairs(boos) do
        local t = lunatime.tick() * b.speed + b.phase

        local alpha = 0.5 + math.sin(t * 0.7) * 0.3

        local frame = math.floor(lunatime.tick() / 8) % 2
        if math.cos(t) > 0 then
            frame = frame + 2
        end
        local sourceY = frame * 32

        local x = b.homeX + math.sin(t) * SWAY
        local y = b.homeY + math.cos(t * 1.3) * BOB

        local wantX, wantY = 0, 0

        if b.shy and not b.swooping then
            for _, p in ipairs(Player.get()) do
                local dx = (x + 16) - (p.x + p.width / 2)
                local dy = (y + 16) - (p.y + p.height / 2)
                local dist = math.sqrt(dx * dx + dy * dy)

                if dist > 0 and dist < SHY_RADIUS then
                    local strength = (1 - dist / SHY_RADIUS) * SHY_PUSH
                    wantX = wantX + (dx / dist) * strength
                    wantY = wantY + (dy / dist) * strength
                end
            end
        end

        b.pushX = b.pushX + (wantX - b.pushX) * SHY_DRIFT
        b.pushY = b.pushY + (wantY - b.pushY) * SHY_DRIFT
        x = x + b.pushX
        y = y + b.pushY

        if b.dangerous and not b.swooping then
            for _, p in ipairs(Player.get()) do
                local px = p.x + p.width / 2
                local py = p.y + p.height / 2

                local below = py > y
                local near  = math.abs(px - (x + 16)) < 32

                if below and near and math.random(100) == 1 then
                    b.swooping = true
                    b.swoopU   = 0
                    if math.random(100) <= 15 then
                        b.targetX = px - 16
                        b.targetY = py - 16
                    else
                        local offset = (math.random() * 2 - 1) * U_WIDTH
                        b.targetX = px - 16 + offset
                        b.targetY = py - 16 - U_GAP - U_DEPTH * (offset / U_WIDTH) ^ 2
                    end
                    break
                end
            end
        end

        if b.swooping then
            b.swoopU = b.swoopU + 1 / SWOOP_TIME

            local s = math.sin(math.pi * b.swoopU)
            x = x + (b.targetX - x) * s
            y = y + (b.targetY - y) * s

            alpha = alpha + (1 - alpha) * s

            if s > 0.5 then
                for _, p in ipairs(Player.get()) do
                    local touching = x < p.x + p.width
                                and x + 32 > p.x
                                and y < p.y + p.height
                                and y + 32 > p.y
                    if touching then
                        p:harm()
                    end
                end
            end


            if b.swoopU >= 1 then
                b.swooping = false
            end
        end

        Graphics.drawImageToSceneWP(b.image, x, y, 0, sourceY, 32, 32, alpha, -75)

    end
end

return booSwarm