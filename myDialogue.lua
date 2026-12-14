local myDialogue = {}

local textplus = require("textplus")
local handycam = require("handycam")

function myDialogue.onInitAPI()
    registerEvent(myDialogue, "onMessageBox")
    registerEvent(myDialogue, "onDraw")
    registerEvent(myDialogue, "onInputUpdate")
    registerEvent(myDialogue, "onCameraDraw")
end

local DIALOGUE_ZOOM = 2

local BOX_GAP = 16

local FADE_TIME = 24
local GHOST_ALPHA = 0.3

myDialogue.fadeU = 1

local BOX_W  = 280
local TEXT_W = BOX_W - 32
local TYPE_SPEED = 0.5
local bubbleImg = Graphics.loadImageResolved("myDialogue/dialogueBox.png")
local tailImg = Graphics.loadImageResolved("myDialogue/dialogueTail.png")
local SFX_BLIP = "myDialogue/dialogueBlip.wav"
local arrowImg = Graphics.loadImageResolved("myDialogue/dialogueArrow.png")

local function startFade(target)
    myDialogue.fadeFrom = myDialogue.alpha or 1
    myDialogue.fadeTo   = target
    myDialogue.fadeU    = 0
end

local function cameraFor(pl)
    local cameras = Camera.get()
    local first = cameras[1]

    local screenW, screenH = 800, 600
    if Graphics.getMainFramebufferSize then
        screenW, screenH = Graphics.getMainFramebufferSize()
    end

    local isSplit = first.width < screenW or first.height < screenH
    if isSplit and cameras[pl.idx] then
        return cameras[pl.idx], pl.idx
    end
    return first, 1
end

local function smoothstep(u)
    return u * u * (3 - 2 * u)
end

function myDialogue.open(text, plr, talker)

    myDialogue.active  = true
    myDialogue.pages = {}

    myDialogue.name = nil
    local name, rest = string.match(text, "^{name=([^}]*)}(.*)")
    if name then
        myDialogue.name = name
        text = rest
    end

    myDialogue.nameLayout = nil
    if myDialogue.name then
        myDialogue.nameLayout = textplus.layout(myDialogue.name, nil, {
        xscale = 2,
        yscale = 2,
        color  = Color.black,
    })
    end

    for piece in string.gmatch(text, "[^|]+") do
        table.insert(myDialogue.pages, piece)
    end

    myDialogue.layouts = {}
    for i, page in ipairs(myDialogue.pages) do
        myDialogue.layouts[i] = textplus.layout(page, TEXT_W, {
            xscale = 2,
            yscale = 2,
            color  = Color.black,      -- dark text on the white bubble
        })
    end

    myDialogue.page = 1
    myDialogue.chars = 0
    myDialogue.talker  = talker
    myDialogue.player  = plr
    myDialogue.realFrame = plr.frame
    local _, idx = cameraFor(plr)
    myDialogue.camIdx = idx

    local cam = Camera.get()[idx]
    local offset = -(cam.height / DIALOGUE_ZOOM) / 4

    if talker then
        handycam[myDialogue.camIdx]:transition{
            zoom    = DIALOGUE_ZOOM,
            targets = {talker},
            yOffset = offset,
            time    = 0.75,
            ease    = smoothstep,
            runWhilePaused = true,
        }
    end

    startFade(GHOST_ALPHA)
    SFX.play(47)
    Misc.pause()

end

local function nearestNPC(id, plr)
    local best, bestDist = nil, math.huge

    for _, n in ipairs(NPC.get(id, plr.section)) do
        local dx = (n.x + n.width / 2) - (plr.x + plr.width / 2)
        local dy = (n.y + n.height / 2) - (plr.y + plr.height / 2)
        local dist = dx * dx + dy * dy

        if dist < bestDist then
            best, bestDist = n, dist
        end
    end

    return best
end

function myDialogue.onMessageBox(eventObj, message, plr, talker)
    eventObj.cancelled = true
    plr = plr or player

    local id, rest = string.match(message, "^{npc=(%d+)}(.*)")
    if id then
        message = rest
        talker  = nearestNPC(tonumber(id), plr)
    end

    myDialogue.open(message, plr, talker)
end

function myDialogue.say(text, talker)
    if myDialogue.active or myDialogue.closing then
        return
    end

    local plr = Player.getNearest(talker.x + talker.width / 2, talker.y + talker.height / 2)

    myDialogue.open(text, plr, talker)
end

function myDialogue.onDraw()

    if myDialogue.fadeU < 1 then
        myDialogue.fadeU = math.min(myDialogue.fadeU + 1 / FADE_TIME, 1)
        local s = smoothstep(myDialogue.fadeU)
        myDialogue.alpha = myDialogue.fadeFrom + (myDialogue.fadeTo - myDialogue.fadeFrom) * s
    end

    if myDialogue.closing and myDialogue.fadeU >= 1 then
        myDialogue.closing = false
        myDialogue.player.frame = myDialogue.realFrame
        Misc.unpause()
    end

    if not myDialogue.active then
        return
    end

    local before = math.floor(myDialogue.chars)
    local pageLen = #myDialogue.pages[myDialogue.page]
    myDialogue.chars = math.min(myDialogue.chars + TYPE_SPEED, pageLen)
    local after  = math.floor(myDialogue.chars)

    if after > before and after % 2 == 0 then
        SFX.play(SFX_BLIP)
    end

    if myDialogue.player.rawKeys.jump == KEYS_PRESSED then

    if myDialogue.chars < pageLen then
        myDialogue.chars = pageLen
    else
        myDialogue.page  = myDialogue.page + 1
        myDialogue.chars = 0
    end

        if myDialogue.page > #myDialogue.pages then
            myDialogue.active = false
            myDialogue.blockJump = true
            myDialogue.closing = true
            startFade(1)

            if myDialogue.talker then
                handycam[myDialogue.camIdx]:transition{
                zoom               = false,
                targets            = false,
                yOffset            = false,
                time               = 0.75,
                ease               = smoothstep,
                runWhilePaused     = true,

            }
            end
        end
    end
end

local C = 8

local function drawBubble(x, y, w, h, p)
    -- white middle
    Graphics.drawBox{x = x + 2, y = y + 2, width = w - 4, height = h - 4, color = Color.white, priority = p}

    -- black edges, 2 pixels thick, between the corners
    Graphics.drawBox{x = x + C,     y = y,         width = w - 2 * C, height = 2, color = Color.black, priority = p}  -- top
    Graphics.drawBox{x = x + C,     y = y + h - 2, width = w - 2 * C, height = 2, color = Color.black, priority = p}  -- bottom
    Graphics.drawBox{x = x,         y = y + C,     width = 2, height = h - 2 * C, color = Color.black, priority = p}  -- left
    Graphics.drawBox{x = x + w - 2, y = y + C,     width = 2, height = h - 2 * C, color = Color.black, priority = p}  -- right

    -- the four corners, cut out of the 24x24 image
    Graphics.drawImageWP(bubbleImg, x,         y,         0,      0,      C, C, p)   -- top-left
    Graphics.drawImageWP(bubbleImg, x + w - C, y,         24 - C, 0,      C, C, p)   -- top-right
    Graphics.drawImageWP(bubbleImg, x,         y + h - C, 0,      24 - C, C, C, p)   -- bottom-left
    Graphics.drawImageWP(bubbleImg, x + w - C, y + h - C, 24 - C, 24 - C, C, C, p)   -- bottom-right
end

function myDialogue.onCameraDraw(camIdx)
    if (not myDialogue.active and not myDialogue.closing) or camIdx ~= myDialogue.camIdx then
        return
    end

    myDialogue.player.frame = -50

    local cam = Camera.get()[camIdx]

    myDialogue.player:render{
        x        = myDialogue.player.x,
        y        = myDialogue.player.y,
        frame    = myDialogue.realFrame,
        color    = Color.white .. myDialogue.alpha,
        priority = -20,
}

    if not myDialogue.active then
        return
    end

    local L = myDialogue.layouts[myDialogue.page]
    local PAD  = 16
    local boxW = L.width + PAD * 2
    local boxH = L.height + PAD * 2

    local boxX, boxY = (cam.width * 0.5) - boxW / 2, cam.height - boxH - 16

    local sx = nil

    local npc = myDialogue.talker
    if npc and npc.isValid then
        local headX = npc.x + npc.width / 2
        local headY = npc.y

        local sx2, sy = handycam[myDialogue.camIdx]:worldToScreen(headX, headY)
        sx = sx2

        boxX = sx - boxW / 2
        boxY = sy - boxH - BOX_GAP
    end

    local tagRoom = 0
    if myDialogue.nameLayout then
        tagRoom = myDialogue.nameLayout.height + 4 - C
    end

    boxX = math.max(16, math.min(cam.width - boxW - 16, boxX))
    boxY = math.max(16 + tagRoom, math.min(cam.height - boxH - 16, boxY))

    drawBubble(boxX, boxY, boxW, boxH, 6)

    if sx then
        local tw = 24
        local tailX = sx - tw / 2
        tailX = math.max(boxX + C, math.min(boxX + boxW - C - tw, tailX))
        Graphics.drawImageWP(tailImg, tailX, boxY + boxH - 2, 6.05)
    end

    local NL = myDialogue.nameLayout
    if NL then
        local tagW = NL.width + 16
        local tagH = NL.height + 4
        local tagX = boxX + 8
        local tagY = boxY - tagH + C

        drawBubble(tagX, tagY, tagW, tagH, 5.9)

    -- NEW: white box that erases the bubble's top line under the tab
        Graphics.drawBox{
            x        = tagX + 2,
            y        = boxY,
            width    = tagW - 4,
            height   = 2,
            color    = Color.white,
            priority = 6.01,
        }

        textplus.render{
            layout   = NL,
            x        = tagX + 8,
            y        = tagY + 4,
            priority = 6.1,
        }
    end

    textplus.render{
        layout   = L,
        x        = boxX + PAD,
        y        = boxY + PAD,
        priority = 6.1,
        limit = math.floor(myDialogue.chars),
    }

    local pageLen = #myDialogue.pages[myDialogue.page]
    local doneTyping = myDialogue.chars >= pageLen
    local morePages  = myDialogue.page < #myDialogue.pages

    if doneTyping and morePages then
        local bob = math.floor(math.sin(lunatime.drawtick() * 0.15) * 2)
        Graphics.drawImageWP(arrowImg, boxX + boxW - 22, boxY + boxH - 16 + bob, 6.1)
    end

end

function myDialogue.onInputUpdate()

    if myDialogue.blockJump then

        if myDialogue.player.keys.jump then
            myDialogue.player.keys.jump = false
        else
            myDialogue.blockJump = false
        end

    end
end


return myDialogue