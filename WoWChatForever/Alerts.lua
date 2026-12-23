local _, Chat = ...
local badges = {}

local function makeBadge(frame)
    local tab = FCFTab_GetChatTabByID(frame:GetID())
    local badge = CreateFrame("Frame", nil, tab)
    badge:SetSize(18, 18)
    badge:SetPoint("TOPRIGHT", -1, 0)
    badge:SetIgnoreParentAlpha(true)

    local rim = badge:CreateTexture(nil, "BACKGROUND")
    rim:SetAtlas("CircleMask")
    rim:SetVertexColor(0.13, 0.04, 0.03)
    rim:SetAllPoints()
    local fill = badge:CreateTexture(nil, "ARTWORK")
    fill:SetAtlas("CircleMask")
    fill:SetVertexColor(0.85, 0.11, 0.12)
    fill:SetSize(16, 16)
    fill:SetPoint("CENTER")

    badge.label = badge:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    badge.label:SetPoint("CENTER", 0, 0.5)
    badge.count = 0
    badges[frame] = badge
    return badge
end

function Chat.markUnread(frame)
    if not frame or frame:IsVisible() then return end
    local badge = badges[frame] or makeBadge(frame)
    if badge.count == 0 then
        FCF_StartAlertFlash(frame)
        badge:Show()
    end
    badge.count = badge.count + 1
    badge.label:SetText(badge.count > 9 and "9+" or badge.count)
end

function Chat.markRead(frame)
    local badge = badges[frame]
    if badge and badge.count > 0 then
        badge.count = 0
        badge:Hide()
        FCF_StopAlertFlash(frame)
    end
end

-- Keep real raid warnings and boss emotes in their own slots. The ping rows
-- follow the warning frame when the player moves it in Edit Mode.
local function makePing()
    local row = CreateFrame("Frame", nil, UIParent)
    row:SetFrameStrata("HIGH")
    row:SetSize(800, 54)
    row:SetClampedToScreen(true)

    local label = row:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    label:SetAllPoints()
    label:SetMaxLines(2)
    label:SetTextColor(1, 0.8, 0.24)
    label:SetShadowOffset(2, -2)
    label:SetShadowColor(0, 0, 0, 1)
    row.label = label

    local animation = row:CreateAnimationGroup()
    local fade = animation:CreateAnimation("Alpha")
    fade:SetStartDelay(3)
    fade:SetDuration(0.7)
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0)
    animation:SetScript("OnFinished", function()
        row:Hide()
        label:ClearText()
    end)
    row.animation = animation
    return row
end

local latest, previous

function Chat.showPing(text, author)
    previous, latest = latest, previous or makePing()
    if previous then
        previous:ClearAllPoints()
        previous:SetPoint("BOTTOM", RaidWarningFrame, "TOP", 0, 52)
    end
    latest.animation:Stop()
    latest:ClearAllPoints()
    latest:SetPoint("BOTTOM", RaidWarningFrame, "TOP", 0, 0)
    -- WoW may protect both fields during combat. Pass them straight to the
    -- font string so the client renders the sender and the native ping icon.
    latest.label:SetFormattedText(CHAT_PING_GET .. "%s", author, text)
    latest:Show()
    latest.animation:Play()
end
