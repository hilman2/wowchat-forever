local _, Chat = ...

-- Only player messages trigger unread counts. NPC dialogue is handled separately.
Chat.routes = {
    CHAT_MSG_GUILD = "guild",
    CHAT_MSG_GUILD_DISCORD = "guild",
    CHAT_MSG_OFFICER = "guild",
    CHAT_MSG_PARTY = "group",
    CHAT_MSG_PARTY_LEADER = "group",
    CHAT_MSG_RAID = "group",
    CHAT_MSG_RAID_LEADER = "group",
    CHAT_MSG_RAID_WARNING = "group",
    CHAT_MSG_INSTANCE_CHAT = "group",
    CHAT_MSG_INSTANCE_CHAT_LEADER = "group",
}

local dungeonDialogue = {
    "CHAT_MSG_MONSTER_SAY", "CHAT_MSG_MONSTER_YELL",
    "CHAT_MSG_MONSTER_WHISPER", "CHAT_MSG_MONSTER_EMOTE",
}

local groupDialogue = {
    "CHAT_MSG_MONSTER_PARTY", "CHAT_MSG_RAID_BOSS_EMOTE", "CHAT_MSG_RAID_BOSS_WHISPER",
}

local quietGroups = {
    "SYSTEM", "LOOT", "MONEY", "CURRENCY", "OPENING", "TRADESKILLS", "SKILL",
    "PET_INFO", "COMBAT_MISC_INFO", "COMBAT_XP_GAIN", "COMBAT_HONOR_GAIN",
    "COMBAT_FACTION_CHANGE", "ACHIEVEMENT", "GUILD_ACHIEVEMENT", "COLLECTED_APPEARANCE",
    "BG_HORDE", "BG_ALLIANCE", "BG_NEUTRAL", "TARGETICONS", "BN_INLINE_TOAST_ALERT",
    "PING", "CHANNEL", "ERRORS", "IGNORED",
}

-- These notifications are registered directly by ChatFrameMixin, independently
-- of the message groups selected in the chat settings.
local directEvents = {
    "CHAT_MSG_CHANNEL", "CHAT_MSG_COMMUNITIES_CHANNEL",
    "CHAT_SERVER_DISCONNECTED", "CHAT_SERVER_RECONNECTED", "BN_CONNECTED", "BN_DISCONNECTED",
    "CHAT_REGIONAL_STATUS_CHANGED", "CHAT_REGIONAL_SEND_FAILED", "NOTIFY_CHAT_SUPPRESSED",
}

local function subscribe(frame, events, enabled)
    for _, event in ipairs(events) do
        if enabled then
            frame:RegisterEvent(event)
        else
            frame:UnregisterEvent(event)
        end
    end
end

function Chat.updateDialogue()
    local group = Chat.windows.group
    if not group then return end
    local enabled = not WoWChatForeverDB.hideNPC
    local _, kind = IsInInstance()
    subscribe(group, groupDialogue, enabled)
    subscribe(group, dungeonDialogue, enabled and (kind == "party" or kind == "raid"))
end

function Chat.configureMessages()
    local main = DEFAULT_CHAT_FRAME
    for _, group in ipairs(quietGroups) do
        subscribe(main, ChatTypeGroup[group], false)
    end
    subscribe(main, { "GUILD_MOTD", "BN_CONNECTED", "BN_DISCONNECTED", "CHAT_REGIONAL_STATUS_CHANGED" }, false)

    for _, frame in pairs(Chat.windows) do
        frame:UnregisterAllMessageGroups()
        subscribe(frame, directEvents, false)
    end

    -- Blizzard copies message groups into General when closing a tab. Register
    -- individual events so that closing ours cannot change saved subscriptions.
    for event, destination in pairs(Chat.routes) do
        local frame = Chat.windows[destination]
        if frame then
            frame:RegisterEvent(event)
            main:UnregisterEvent(event)
        elseif main:ContainsMessageGroup(ChatTypeGroupInverted[event]) then
            main:RegisterEvent(event)
        end
    end
    Chat.updateDialogue()
end

function Chat.releaseWindow(key, frame)
    -- A closed Blizzard window may be reused for another channel this session.
    for event, destination in pairs(Chat.routes) do
        if destination == key then frame:UnregisterEvent(event) end
    end
    if key == "group" then
        subscribe(frame, groupDialogue, false)
        subscribe(frame, dungeonDialogue, false)
    end
    subscribe(frame, directEvents, true)
end

-- deDE numbers its placeholders (%1$s, %2$d). Other clients use %s and %d.
local rollPattern = RANDOM_ROLL_RESULT
    :gsub("%%%d+%$", "%%")
    :gsub("([%^%$%(%)%.%[%]%*%+%-%?])", "%%%1")
    :gsub("%%s", ".+")
    :gsub("%%d", "%%d+")
    :gsub("|1이;가;", ".-")

rollPattern = "^" .. rollPattern .. "$"

function Chat.isRoll(text)
    return not issecretvalue(text) and text:match(rollPattern) ~= nil
end

function Chat.isMine(author, guid)
    if not issecretvalue(guid) and guid and guid ~= "" then
        local player = UnitGUID("player")
        return not issecretvalue(player) and guid == player
    end
    if not issecretvalue(author) and author then
        local name, realm = UnitFullName("player")
        if issecretvalue(name) or issecretvalue(realm) or not name then return false end
        return author == name or (realm and author == name .. "-" .. realm)
    end
    return false
end
