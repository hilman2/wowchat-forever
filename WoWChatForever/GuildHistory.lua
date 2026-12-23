local _, Chat = ...

local PAGE_SIZE, NEAR_TOP, MAX_LINES = 100, 30, 5000
local history, previousLimit

Chat.historyEvents = {
    INITIAL_CLUBS_LOADED = true,
    PLAYER_GUILD_UPDATE = true,
    CLUB_REMOVED = true,
    CLUB_STREAMS_LOADED = true,
    CLUB_STREAM_ADDED = true,
    CLUB_STREAM_SUBSCRIBED = true,
    CLUB_MESSAGE_HISTORY_RECEIVED = true,
    CLUB_MESSAGE_ADDED = true,
    ADDON_RESTRICTION_STATE_CHANGED = true,
    PLAYER_REGEN_ENABLED = true,
}

local function earlier(a, b)
    return a.epoch < b.epoch or (a.epoch == b.epoch and a.position < b.position)
end

local function newestMessage()
    local ranges = C_Club.GetMessageRanges(history.club, history.stream)
    local range = ranges and ranges[#ranges]
    if range and not earlier(range.newestMessageId, range.oldestMessageId) then
        return range.newestMessageId
    end
end

local function guildName(author)
    local classID, guid = author.classID, author.guid
    -- Older posts can carry just a member ID, even when the guild roster
    -- already knows the character's class.
    if not issecretvalue(classID) and not classID
        and not issecretvalue(author.memberId) and author.memberId then
        local member = C_Club.GetMemberInfo(history.club, author.memberId)
        if member then
            classID = member.classID
            if not issecretvalue(guid) and not guid then guid = member.guid end
        end
    end
    return Chat.colorName(author.name, guid, classID)
end

local function prepend(frame, message)
    local author, text, id = message.author, message.content, message.messageId
    if message.destroyed or issecretvalue(text) or issecretvalue(author.name) then return end

    local name = author.name or UNKNOWN
    if author.discordInfo and author.discordInfo.fromDiscord then
        name = ChatFrameUtil.GetNameForDiscordMessage(author.discordInfo)
        name = Chat.colorName(name, author.discordInfo.lastOnlineGUID)
        text = ChatFrameUtil.FormatDiscordMessage(author.discordInfo, text)
    elseif author.name then
        name = GetPlayerCommunityLink(name, "[" .. guildName(author) .. "]", history.club, history.stream, id.epoch, id.position)
    end
    local stamp = date("%d.%m. %H:%M", math.floor(id.epoch / 1000000))
    local color = ChatTypeInfo.GUILD
    frame:BackFillMessage("|cffaaaaaa" .. stamp .. "|r " .. CHAT_GUILD_GET:format(name) .. text,
        color.r, color.g, color.b, color.id)
end

local function readPage(frame, newest)
    local messages = C_Club.GetMessagesBefore(history.club, history.stream, newest, PAGE_SIZE)
    if not messages then return end

    -- The API includes the boundary message. Prepending in reverse preserves
    -- both the server order and any live lines that arrived during the request.
    local before = history.oldest
    for i = #messages, 1, -1 do
        if frame:GetNumMessages() >= frame:GetMaxLines() then break end
        local message = messages[i]
        local id = message.messageId
        if not history.oldest or earlier(id, history.oldest) then
            history.oldest = id
            if not history.live or earlier(id, history.live) then
                prepend(frame, message)
            end
        end
    end
    history.done = before == history.oldest
end

local function needsPage(frame)
    local count = frame:GetNumMessages()
    if count >= frame:GetMaxLines() then return false end
    if not history.oldest or count < NEAR_TOP then return true end
    return frame:IsVisible() and count - frame:GetScrollOffset() <= NEAR_TOP
end

local function waiting()
    -- If a response was lost, let the next tab visit or scroll retry it.
    return history.requestedAt and GetTime() - history.requestedAt < 10
end

local function loadPage(frame, received)
    if waiting() or history.done or not needsPage(frame) then return end
    local club, stream, oldest = history.club, history.stream, history.oldest
    if oldest and C_Club.IsBeginningOfStream(club, stream, oldest) then
        history.done = true
        return
    end

    local newest = oldest or newestMessage()
    if not received and (oldest or not newest) then
        history.requestedAt = GetTime()
        if not C_Club.RequestMoreMessagesBefore(club, stream, oldest, PAGE_SIZE) then return end
        history.requestedAt = nil
        newest = oldest or newestMessage()
    end
    if not newest then return end
    readPage(frame, newest)
    -- On login the cache can contain only the latest live line, too little
    -- for a scrollbar. Fill a screen before waiting for a scroll.
    if oldest ~= history.oldest and needsPage(frame) then
        C_Timer.After(0, Chat.refreshGuildHistory)
    end
end

local function onRefresh(frame)
    if frame == Chat.windows.guild and history and not history.done and not waiting()
        and frame:GetScrollOffset() > 0 and needsPage(frame) then
        -- Blizzard clears the display's dirty flag after these callbacks.
        C_Timer.After(0, Chat.refreshGuildHistory)
    end
end

function Chat.stopGuildHistory()
    if previousLimit then
        Chat.windows.guild:SetMaxLines(previousLimit)
        previousLimit = nil
    end
    history = nil
end

function Chat.guildMessageReceived()
    -- CHAT_MSG_GUILD can arrive before the club stream has subscribed.
    if history and not history.live and not history.oldest then
        history.live = { epoch = GetServerTime() * 1000000, position = 0 }
    end
end

local function recordLiveId(clubId, streamId, id)
    if issecretvalue(clubId) or issecretvalue(streamId) then return end
    if not history or history.oldest or history.club ~= clubId or history.stream ~= streamId then return end
    if issecretvalue(id) or issecretvalue(id.epoch) or issecretvalue(id.position) then return end
    -- Refine the second-resolution fallback only for the same second. The
    -- stream may have subscribed after the first live message was delivered.
    if not history.live or earlier(id, history.live)
        or (not history.exact and id.epoch < history.live.epoch + 1000000) then
        history.live, history.exact = id, true
    end
end

function Chat.refreshGuildHistory(event, clubId, streamId, messageId)
    local frame = Chat.windows.guild
    if not frame or not C_Club then return end
    if event == "CLUB_MESSAGE_ADDED" then
        recordLiveId(clubId, streamId, messageId)
        return
    end

    local club = C_Club.GetGuildClubId()
    local removed = event == "CLUB_REMOVED" and history and clubId == history.club
    if history and (removed or not IsInGuild() or (history.club and club and history.club ~= club)) then
        frame:Clear()
        Chat.markRead(frame)
        history = nil
        if removed and clubId == club then return end
    end
    if not IsInGuild() then return end
    history = history or {}
    if not club or not C_Club.IsEnabled() then return end
    history.club = club

    local received = event == "CLUB_MESSAGE_HISTORY_RECEIVED"
    if received then
        if clubId ~= club or streamId ~= history.stream or not history.requestedAt then return end
        history.requestedAt = nil
    end
    if C_ChatInfo.InChatMessagingLockdown() then return end
    if not history.stream then
        for _, stream in ipairs(C_Club.GetStreams(club) or {}) do
            if stream.streamType == Enum.ClubStreamType.Guild then
                history.stream = stream.streamId
                break
            end
        end
        if not history.stream then return end
    end
    if not previousLimit then
        previousLimit = frame:GetMaxLines()
        frame:SetMaxLines(math.max(MAX_LINES, previousLimit))
        frame:AddOnDisplayRefreshedCallback(onRefresh)
    end
    if event == "CLUB_STREAM_SUBSCRIBED" and clubId == club and streamId == history.stream then
        history.requestedAt = nil
    end
    loadPage(frame, received)
end
