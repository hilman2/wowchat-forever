local now = 1760000000

local function line(n, text, second)
    return {
        messageId = { epoch = (second or now - 60) * 1000000, position = n },
        author = { name = "Bert" },
        content = text or "Nachricht " .. n,
    }
end

local function guildClient(client)
    local c = client()
    local env = c.env
    c.club, c.stream, c.cache, c.requests = 11, 42, {}, {}
    env.IsInGuild = function() return not c.left end
    env.GetServerTime = function() return now end
    env.GetTime = function() return c.elapsed or 0 end
    env.Enum = { ClubStreamType = { Guild = 1, Officer = 2, Discord = 3 } }
    env.C_ChatInfo = { InChatMessagingLockdown = function() return c.locked end }
    env.ChatTypeInfo = env.ChatTypeInfo or { GUILD = {} }
    env.CHAT_GUILD_GET = "[Gilde] %s: "
    env.UNKNOWN = "Unbekannt"
    env.date = function(fmt, time) return os.date("!" .. fmt, time) end
    env.GetPlayerCommunityLink = function(_, display, club, stream)
        assert(club == c.club and stream == c.stream)
        return display
    end

    local function verify(club, stream)
        assert(not c.locked, "read history in chat lockdown")
        assert(club == c.club and stream == c.stream, "requested a different club or stream")
    end

    env.C_Club = {
        IsEnabled = function() return true end,
        GetGuildClubId = function() return c.club end,
        GetStreams = function(club)
            assert(club == c.club and not c.locked)
            if c.loading then return {} end
            return {
                { streamId = 40, streamType = 2 },
                { streamId = 41, streamType = 3 },
                { streamId = c.stream, streamType = 1 },
            }
        end,
        GetMessageRanges = function(club, stream)
            verify(club, stream)
            local items = c.cache
            if #items == 0 then return {} end
            return { { oldestMessageId = items[1].messageId, newestMessageId = items[#items].messageId } }
        end,
        RequestMoreMessagesBefore = function(club, stream, id, count)
            verify(club, stream)
            table.insert(c.requests, { before = id, count = count })
            return c.cached
        end,
        IsBeginningOfStream = function(club, stream, id)
            verify(club, stream)
            return c.complete and id == c.cache[1].messageId
        end,
        GetMessagesBefore = function(club, stream, id, count)
            verify(club, stream)
            local page = {}
            for i, message in ipairs(c.cache) do
                local key = message.messageId
                if key.position == id.position and key.epoch == id.epoch then
                    for j = math.max(1, i - count + 1), i do table.insert(page, c.cache[j]) end
                    return page
                end
            end
            return page
        end,
    }
    function c:receive()
        self:send("CLUB_MESSAGE_HISTORY_RECEIVED", self.club, self.stream)
    end
    function c:scroll(offset)
        self.guild.offset = offset
        self.guild:refreshed()
        self:tick()
    end
    return c
end

return function(client, check)
    do
        local c = guildClient(client)
        c.complete = true
        c.cache = { line(1), line(2), line(3), line(4), line(5), line(6) }
        c.cache[1].author.classID = 11
        c.cache[2].author.guid = "Player-2"
        c.cache[3].author.memberId = 24
        c.cache[4].author.classID = c.secret
        c.cache[4].author.guid = c.secret
        c.cache[5].author.memberId = 25
        c.cache[6].author.discordInfo = { fromDiscord = true, lastOnlineGUID = "Player-3" }
        c.env.ChatFrameUtil.GetNameForDiscordMessage = function() return "Eva" end
        c.env.ChatFrameUtil.FormatDiscordMessage = function(_, text) return text end
        c.env.C_Club.GetMemberInfo = function(club, member)
            if member == 25 then return { guid = "Player-2" } end
            assert(club == c.club and member == 24)
            return { classID = 11 }
        end
        c.env.GetPlayerCommunityLink = function(name, display)
            return "|HplayerCommunity:" .. name .. "|h" .. display .. "|h"
        end
        c:login()
        local function linked(i)
            return c.guild.lines[i]:match("%[Gilde%] (.*)")
        end
        check(linked(1), "|HplayerCommunity:Bert|h[|cffff7c0aBert|r]|h: Nachricht 1", "offline class and raw link target")
        check(linked(2), "|HplayerCommunity:Bert|h[|cff3fc7ebBert|r]|h: Nachricht 2", "history GUID fallback")
        check(linked(3), "|HplayerCommunity:Bert|h[|cffff7c0aBert|r]|h: Nachricht 3", "guild member class fallback")
        check(linked(4), "|HplayerCommunity:Bert|h[Bert]|h: Nachricht 4", "protected class data leaves the link intact")
        check(linked(5), "|HplayerCommunity:Bert|h[|cff3fc7ebBert|r]|h: Nachricht 5", "member GUID fallback")
        check(linked(6), "|cffff7c0aEva|r: Nachricht 6", "linked Discord character in guild history")
    end

    do
        local c = guildClient(client)
        c:login()
        check(#c.requests, 1, "ask for offline messages before opening the guild tab")
        c:send("CLUB_STREAMS_LOADED", c.club)
        c:send("PLAYER_ENTERING_WORLD")
        check(#c.requests, 1, "one request while history is in flight")
        c.cache = { line(1, "Hallo"), line(2, "Hallo", now), line(3, "Hallo", now) }
        c.complete = true
        c:message("CHAT_MSG_GUILD")
        c:send("CLUB_MESSAGE_ADDED", c.club, c.stream, c.cache[3].messageId)
        c:send("CLUB_MESSAGE_HISTORY_RECEIVED", c.club, 40)
        c:send("CLUB_MESSAGE_HISTORY_RECEIVED", 22, c.stream)
        check(#c.guild.lines, 1, "unrelated history cannot complete a guild request")
        c:receive()
        c:tick()
        local prefix = "|cffaaaaaa" .. os.date("!%d.%m. %H:%M", now - 60) .. "|r "
        check(c.guild.lines[1], prefix .. "[Gilde] [Bert]: Hallo", "offline message with its original time")
        check(c.guild.lines[2]:match("Hallo$"), "Hallo", "same text and second, different message ID")
        check(c.guild.lines[3], "Hallo", "live message stays at the bottom")
        check(#c.guild.lines, 3, "no live echo in history")
        check(c:badge(c.guild), "1", "only the live line increments the badge")
        c:select(c.guild)
        c:receive()
        c:send("PLAYER_ENTERING_WORLD")
        check(#c.guild.lines, 3, "no replay on tab change, zone change or duplicate event")
        check(#c.main.lines + #c.group.lines, 0, "history belongs to the guild tab only")
    end

    do
        local c = guildClient(client)
        c.club = nil
        c:login()
        c:message("CHAT_MSG_GUILD")
        c.loading, c.club = true, 11
        c:send("INITIAL_CLUBS_LOADED")
        check(#c.requests, 0, "wait for the channel list")
        c.loading = false
        c:send("CLUB_STREAMS_LOADED", c.club)
        c.locked = true
        c.cache = { line(1), line(2), line(3), line(4), line(5, "Hallo", now) }
        c.cache[2].destroyed = true
        c.cache[3].content = c.secret
        c.cache[4].author.name = c.secret
        c.complete = true
        c:receive()
        check(#c.guild.lines, 1, "defer a protected response")
        c.locked = false
        c:send("ADDON_RESTRICTION_STATE_CHANGED")
        c:tick()
        check(#c.guild.lines, 2, "skip deleted, protected and already delivered messages")
        check(c.guild.lines[1]:match("Nachricht 1$"), "Nachricht 1", "recover cached history after lockdown")
        c.left = true
        c:send("PLAYER_GUILD_UPDATE", "player")
        check(#c.guild.lines, 0, "clear old guild on leave")
        check(c:badge(c.guild), nil, "clear old guild unread count")
        c.left, c.club, c.cache = false, 12, {}
        c:send("PLAYER_GUILD_UPDATE", "player")
        c.cache = { line(1, "Neue Gilde", now + 60) }
        c:send("CLUB_MESSAGE_HISTORY_RECEIVED", 11, c.stream)
        check(#c.guild.lines, 0, "stale response after joining another guild")
        c:receive()
        check(c.guild.lines[1]:match("Neue Gilde$"), "Neue Gilde", "new guild has its own live boundary")
        check(c:badge(c.guild), nil, "backfill does not mark old posts unread")
    end

    do
        local c = guildClient(client)
        for i = 1, 225 do c.cache[i] = line(i) end
        c.cached, c.complete = true, true
        c:login()
        check(#c.guild.lines, 100, "initial history is paged")
        c:select(c.guild)
        c:scroll(20)
        check(#c.requests, 0, "reading recent posts does not fetch older pages")
        c:scroll(95)
        check(#c.guild.lines, 199, "inclusive cursor appears once")
        c:scroll(193)
        c:tick()
        check(#c.guild.lines, 225, "oldest page reached")
        for i, text in ipairs(c.guild.lines) do
            check(text:match("Nachricht (%d+)$"), tostring(i), "message order across pages")
        end
        check(#c.requests, 2, "stop at the beginning of the stream")
        c.env.FCF_Close(c.guild)
        check(c.guild.limit, 128, "restore window capacity on close")
    end

    do
        local c = guildClient(client)
        c:login()
        c:message("CHAT_MSG_GUILD")
        c:message("CHAT_MSG_GUILD")
        local later = line(3, "Hallo", now + 5)
        c:send("CLUB_MESSAGE_ADDED", c.club, c.stream, later.messageId)
        c.elapsed = 20
        c:select(c.guild)
        check(#c.requests, 2, "opening the tab retries a lost response")
        c.complete = true
        c.cache = { line(1), line(2, "Hallo", now), later }
        c:receive()
        check(#c.guild.lines, 3, "later club event cannot override an earlier live boundary")
        c.club = nil
        c:send("PLAYER_ENTERING_WORLD")
        check(#c.guild.lines, 3, "keep chat when a zone change briefly hides the club ID")
        c.club = 11
        c:send("CLUB_REMOVED", c.club)
        check(#c.guild.lines, 0, "forget removed guild while client membership is stale")
    end

    do
        local c = guildClient(client)
        c.cache = { line(50) }
        c:login()
        c:tick()
        check(c.requests[1].before.position, 50, "load an older page even with just one cached line")
        for i = 49, 1, -1 do table.insert(c.cache, 1, line(i)) end
        c:receive()
        check(#c.guild.lines, 50, "asynchronous older page")
        c:select(c.guild)
        c:scroll(45)
        c:scroll(46)
        check(#c.requests, 2, "one pending request across repeated scrolls")
        c.env.FCF_Close(c.guild)
        table.insert(c.cache, 1, line(0))
        c:receive()
        c:scroll(47)
        check(#c.guild.lines, 50, "closed tab ignores delayed history and scroll events")
    end
end
