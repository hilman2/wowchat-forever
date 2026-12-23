local _, Chat = ...
local events = CreateFrame("Frame")
local ready = false

local function onEvent(_, event, ...)
    if event == "PLAYER_ENTERING_WORLD" then
        if not ready then
            Chat.setup()
            ready = true
        else
            Chat.updateDialogue()
            Chat.updateGroup()
        end
        Chat.refreshGuildHistory()
    elseif not ready then
        return
    elseif Chat.historyEvents[event] then
        Chat.refreshGuildHistory(event, ...)
    elseif event == "UPDATE_CHAT_WINDOWS" then
        Chat.refresh()
    elseif event == "ZONE_CHANGED_NEW_AREA" then
        Chat.updateDialogue()
    elseif event == "GROUP_ROSTER_UPDATE" or event == "GROUP_JOINED" or event == "GROUP_LEFT" then
        Chat.updateGroup()
    elseif event == "CHAT_MSG_SYSTEM" then
        local text = ...
        if Chat.isRoll(text) then
            local frame = IsInRaid() and Chat.windows.group or DEFAULT_CHAT_FRAME
            ChatFrameUtil.DisplaySystemMessage(frame, text)
            Chat.markUnread(frame)
        end
    elseif event == "CHAT_MSG_PING" then
        local text, author = ...
        Chat.showPing(text, author, select(12, ...))
    else
        if event == "CHAT_MSG_GUILD" or event == "CHAT_MSG_GUILD_DISCORD" then
            Chat.guildMessageReceived()
        end
        local author = select(2, ...)
        local guid = select(12, ...)
        local hidden = select(16, ...)
        if not hidden and not Chat.isMine(author, guid) then
            Chat.markUnread(Chat.windows[Chat.routes[event]])
        end
    end
end

events:SetScript("OnEvent", onEvent)
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("UPDATE_CHAT_WINDOWS")
events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
events:RegisterEvent("GROUP_ROSTER_UPDATE")
events:RegisterEvent("GROUP_JOINED")
events:RegisterEvent("GROUP_LEFT")
events:RegisterEvent("CHAT_MSG_SYSTEM")
events:RegisterEvent("CHAT_MSG_PING")
for event in pairs(Chat.historyEvents) do
    events:RegisterEvent(event)
end
for event in pairs(Chat.routes) do
    events:RegisterEvent(event)
end

SLASH_WOWCHATFOREVER1 = "/wcf"
SlashCmdList.WOWCHATFOREVER = function(command)
    local de = GetLocale() == "deDE"
    local action = command:lower():match("^%s*(.-)%s*$")
    if action == "test" then
        Chat.showPing(PING_SUBJECT_TYPE_ASSIST_POINT, UnitName("player"), UnitGUID("player"))
    elseif action == "npc" and ready then
        WoWChatForeverDB.hideNPC = not WoWChatForeverDB.hideNPC
        Chat.updateDialogue()
        local label = de and "NPC-Dialoge im Gruppen-Tab" or "NPC dialogue in group tab"
        local status = WoWChatForeverDB.hideNPC and VIDEO_OPTIONS_DISABLED or VIDEO_OPTIONS_ENABLED
        UIErrorsFrame:AddMessage(label .. " · " .. status, 1, 0.82, 0)
    else
        local help = de and "/wcf test für einen Beispielping · /wcf npc für NPC-Dialoge"
            or "/wcf test to preview a ping · /wcf npc to toggle NPC dialogue"
        UIErrorsFrame:AddMessage(help, 1, 0.82, 0)
    end
end
