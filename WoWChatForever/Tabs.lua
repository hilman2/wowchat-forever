local _, Chat = ...

Chat.windows = {}
local windows = Chat.windows
local groupChannel, returnTo, classicChannel
local pendingGroupUpdate = false

local function selected()
    return FCFDock_GetSelectedWindow(GENERAL_CHAT_DOCK)
end

local function selectTab(frame)
    if frame and frame.isDocked and frame ~= selected() then
        FCF_Tab_OnClick(FCFTab_GetChatTabByID(frame:GetID()), "LeftButton")
    end
end

local function openWindow(key, title)
    local saved = WoWChatForeverDB[key]
    -- Blizzard reuses window IDs after a tab is closed. Never take over a
    -- player's own tab just because its title or ID matches.
    if saved and not FCF_IsChatWindowIndexReserved(saved.id)
        and FCF_IsChatWindowIndexActive(saved.id)
        and GetChatWindowInfo(saved.id) == saved.title then
        return FCF_GetChatFrameByID(saved.id)
    end

    local frame = FCF_OpenNewWindow(title, true)
    if frame then
        WoWChatForeverDB[key] = { id = frame:GetID(), title = title }
    else
        local message = GetLocale() == "deDE"
            and "Kein freier Chat-Tab für %s. Schließe einen Tab und gib /reload ein."
            or "No free chat tab for %s. Close a tab and type /reload."
        ChatFrameUtil.DisplaySystemMessageInPrimary("WoWChat Forever · " .. message:format(title))
    end
    return frame
end

local function currentChannel()
    if IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
    if IsInRaid() then return "RAID" end
    if IsInGroup() then return "PARTY" end
end

local function setChannel(frame)
    if ChatFrameUtil.GetActiveWindow() then return end
    local channel
    if frame == windows.group then
        channel = groupChannel
    elseif frame == windows.guild and IsInGuild() then
        channel = "GUILD"
    end

    -- Classic chat shares one edit box across every tab. Restore the previous
    -- target before returning to General or another player-created tab.
    local box = frame.editBox
    if GetCVar("chatStyle") == "classic" then
        box = DEFAULT_CHAT_FRAME.editBox
        if channel then
            classicChannel = classicChannel or box:GetStickyType()
        elseif classicChannel then
            channel, classicChannel = classicChannel, nil
        end
    end
    if channel then
        box:SetChatType(channel)
        box:SetStickyType(channel)
        box:UpdateHeader()
    end
end

local function updateTitle()
    local frame = windows.group
    if not frame then return end
    local title = IsInRaid() and "Raid" or PARTY
    if frame.name ~= title then
        FCF_SetWindowName(frame, title, true)
        FCF_DockUpdate()
    end
end

function Chat.updateGroup()
    if not windows.group then return end
    if ChatFrameUtil.GetActiveWindow() then
        pendingGroupUpdate = true
        return
    end
    pendingGroupUpdate = false
    local before = groupChannel
    groupChannel = currentChannel()
    updateTitle()
    if before == groupChannel then return end

    if groupChannel and not before then
        returnTo = selected()
        selectTab(windows.group)
    elseif not groupChannel then
        if selected() == windows.group then
            if not returnTo or not returnTo.isDocked or returnTo == windows.group then
                returnTo = DEFAULT_CHAT_FRAME
            end
            selectTab(returnTo)
        end
        returnTo = nil
    end
    if selected() == windows.group then setChannel(windows.group) end
end

function Chat.refresh()
    Chat.configureMessages()
    updateTitle()
end

local function onClose(frame, fallback)
    local closed = fallback or frame or FCF_GetCurrentChatFrame()
    for key, window in pairs(windows) do
        if window == closed then
            Chat.markRead(window)
            if key == "guild" then Chat.stopGuildHistory() end
            Chat.releaseWindow(key, window)
            windows[key] = nil
            WoWChatForeverDB[key] = nil
            Chat.configureMessages()
            return
        end
    end
end

function Chat.setup()
    WoWChatForeverDB = WoWChatForeverDB or {}
    local original = selected()
    windows.group = openWindow("group", PARTY)
    windows.guild = openWindow("guild", GUILD)
    selectTab(original)
    Chat.configureMessages()

    hooksecurefunc("FCF_Close", onClose)
    hooksecurefunc("FCFDock_SelectWindow", function(dock, frame)
        if dock == GENERAL_CHAT_DOCK then
            Chat.markRead(frame)
            setChannel(frame)
            if frame == windows.guild then Chat.refreshGuildHistory() end
        end
    end)
    EventRegistry:RegisterCallback("ChatFrame.OnEditBoxFocusLost", function()
        if pendingGroupUpdate then C_Timer.After(0, Chat.updateGroup) end
    end, Chat)

    Chat.updateGroup()
end
