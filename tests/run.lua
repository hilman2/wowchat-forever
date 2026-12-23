local client = dofile("tests/client.lua")
local passed = 0

local function check(actual, expected, what)
    if actual ~= expected then
        error(("%s: expected %s, got %s"):format(what, tostring(expected), tostring(actual)), 2)
    end
    passed = passed + 1
end

local function only(c, event, receiver)
    local counts = {}
    for _, win in pairs(c.frames) do counts[win] = #win.lines end
    c:message(event)
    for win, count in pairs(counts) do
        check(#win.lines - count, win == receiver and 1 or 0, event .. " in " .. win.name)
    end
end

do
    local c = client()
    c:login()
    -- A full settings reload restores the player's noisy subscriptions.
    c:loadSettings()
    c:send("UPDATE_CHAT_WINDOWS")
    for event in ([[CHAT_MSG_LOOT CHAT_MSG_GUILD_ITEM_LOOTED CHAT_MSG_TRADESKILLS
        CHAT_MSG_MONEY CHAT_MSG_CURRENCY CHAT_MSG_OPENING CHAT_MSG_SYSTEM CHAT_MSG_COMBAT_MISC_INFO
        CHAT_MSG_COMBAT_FACTION_CHANGE CHAT_MSG_COMBAT_XP_GAIN CHAT_MSG_SKILL CHAT_MSG_PET_INFO
        CHAT_MSG_COMBAT_HONOR_GAIN CHAT_MSG_ACHIEVEMENT CHAT_MSG_GUILD_ACHIEVEMENT CHAT_MSG_TARGETICONS
        GUILD_MOTD PLAYER_LEVEL_UP CHAT_MSG_CHANNEL_JOIN CHAT_MSG_CHANNEL_NOTICE]]):gmatch("%S+") do
        only(c, event, nil)
    end
    check(c:badge(c.guild), nil, "no guild item notification")
    check(c:badge(c.group), nil, "no loot notification")
    for event in ("CHAT_MSG_PARTY CHAT_MSG_PARTY_LEADER CHAT_MSG_RAID CHAT_MSG_RAID_LEADER " ..
        "CHAT_MSG_RAID_WARNING CHAT_MSG_INSTANCE_CHAT CHAT_MSG_INSTANCE_CHAT_LEADER"):gmatch("%S+") do
        only(c, event, c.group)
    end
    only(c, "CHAT_MSG_GUILD", c.guild)
    only(c, "CHAT_MSG_OFFICER", c.guild)
    only(c, "CHAT_MSG_GUILD_DISCORD", c.guild)
    only(c, "CHAT_MSG_WHISPER", c.main)
    only(c, "CHAT_MSG_SAY", c.main)
    only(c, "CHAT_MSG_CHANNEL", c.main)
    check(c:badge(c.group), "7", "party and raid share one unread counter")
    check(c:badge(c.guild), "3", "guild counter is independent")
    c:message("CHAT_MSG_GUILD", "Ada-Realm")
    c:message("CHAT_MSG_GUILD", "Ada", "Player-1")
    check(c:badge(c.guild), "3", "own guild messages stay read")
    c:select(c.guild)
    check(c:badge(c.guild), nil, "visiting clears counter")
    c:message("CHAT_MSG_GUILD")
    check(c:badge(c.guild), nil, "reading guild chat")
    for _ = 1, 4 do c:message("CHAT_MSG_RAID") end
    check(c:badge(c.group), "9+", "badge stays inside tab")
    c:select(c.group)
    check(c:badge(c.group), nil, "cleared group badge")
    c:message("CHAT_MSG_GUILD", c.secret, c.secret)
    check(c:badge(c.guild), "1", "protected message counted without inspecting fields")
end

do
    local c = client()
    c:login()
    check(c.active, c.main, "solo start")
    c:select(c.guild)
    check(c.guild.editBox.kind, "GUILD", "guild input")
    c.party = true
    c:send("GROUP_JOINED")
    check(c.active, c.group, "party joined")
    check(c.group.editBox.kind, "PARTY", "party input")
    c:select(c.guild)
    c:send("GROUP_ROSTER_UPDATE")
    c:send("PLAYER_ENTERING_WORLD", false, false)
    check(c.active, c.guild, "roster change or zoning cannot steal focus")
    check(c.opened, 2, "no new windows after zoning")
    c.raid = true
    c:send("GROUP_ROSTER_UPDATE")
    check(c.group.name, "Raid", "rename in place")
    check(c.active, c.guild, "conversion preserves manual selection")
    c:select(c.group)
    check(c.group.editBox.kind, "RAID", "raid input")
    c.instance = true
    c:send("GROUP_ROSTER_UPDATE")
    check(c.group.editBox.kind, "INSTANCE_CHAT", "instance input")
    c.party, c.raid, c.instance = false, false, false
    c:send("GROUP_LEFT")
    check(c.group.name, "Gruppe", "reset title")
    check(c.active, c.guild, "return to previous tab")
end

do
    local c = client({ style = "classic" })
    c:login()
    c.editing = c.main.editBox
    c.raid = true
    c:send("GROUP_ROSTER_UPDATE")
    check(c.active, c.main, "do not redirect a draft")
    c:endEdit()
    check(c.active, c.group, "select raid after sending")
    check(c.main.editBox.kind, "RAID", "shared input on raid tab")
    c:select(c.guild)
    check(c.main.editBox.kind, "GUILD", "shared input on guild tab")
    c:select(c.main)
    check(c.main.editBox.kind, "SAY", "restore shared input")
    c.raid = false
    c:send("GROUP_ROSTER_UPDATE")
    check(c.active, c.main, "leaving preserves manual selection")
end

do
    local c = client()
    c.party = true
    c:login()
    check(c.active, c.group, "reload while grouped")
    c:select(c.guild)
    c:message("CHAT_MSG_MONSTER_SAY")
    check(#c.group.lines, 0, "town NPCs stay out of party")
    c:message("CHAT_MSG_MONSTER_PARTY")
    check(#c.group.lines, 1, "NPC party instructions")
    c.zone = "party"
    c:send("PLAYER_ENTERING_WORLD")
    for event in ([[CHAT_MSG_MONSTER_SAY CHAT_MSG_MONSTER_YELL CHAT_MSG_MONSTER_EMOTE
        CHAT_MSG_MONSTER_WHISPER CHAT_MSG_RAID_BOSS_WHISPER CHAT_MSG_RAID_BOSS_EMOTE]]):gmatch("%S+") do
        c:message(event)
    end
    check(#c.group.lines, 7, "instance dialogue")
    check(#c.guild.lines, 0, "guild stays free of NPCs")
    check(c:badge(c.group), nil, "NPCs do not trigger badges")
    c.env.SlashCmdList.WOWCHATFOREVER("npc")
    c:message("CHAT_MSG_MONSTER_PARTY")
    c:message("CHAT_MSG_RAID_BOSS_EMOTE")
    c:message("CHAT_MSG_MONSTER_YELL")
    check(#c.group.lines, 7, "strict player chat")
    only(c, "CHAT_MSG_RAID_WARNING", c.group)
    c.env.SlashCmdList.WOWCHATFOREVER("NPC")
    c.zone = "raid"
    c:send("ZONE_CHANGED_NEW_AREA")
    c:message("CHAT_MSG_MONSTER_YELL")
    check(#c.group.lines, 9, "raid dialogue")
    c.zone = nil
    c:send("PLAYER_ENTERING_WORLD")
    c:message("CHAT_MSG_MONSTER_YELL")
    check(#c.group.lines, 9, "overworld restored")
end

do
    local c = client()
    c:login()
    c:select(c.group)
    local roll = "Bärt-Realm würfelt. Ergebnis: 27 (10-50)"
    c:send("CHAT_MSG_SYSTEM", c.secret)
    c:send("CHAT_MSG_SYSTEM", roll .. " für [Schwert]")
    c:send("CHAT_MSG_SYSTEM", "Bärt würfelt! Ergebnis: 27 (10-50)")
    c:send("CHAT_MSG_SYSTEM", "Bärt hat für [Schwert] Bedarf gewählt.")
    c:send("CHAT_MSG_LOOT", roll)
    check(#c.main.lines, 0, "ordinary loot and lookalikes")
    c:send("CHAT_MSG_SYSTEM", roll)
    check(#c.main.lines, 1, "one manual roll")
    check(c.main.lines[1], roll, "German result with custom range")
    check(c:badge(c.main), "1", "unseen roll")
    check(#c.group.lines + #c.guild.lines, 0, "solo rolls only in General")
    local en = client({ roll = "%s rolls %d (%d-%d)" })
    en:login()
    en:send("CHAT_MSG_SYSTEM", "Ada rolls 100 (1-100)")
    check(#en.main.lines, 1, "English result")
end

do
    local c = client()
    local roll = "Bärt-Realm würfelt. Ergebnis: 27 (10-50)"
    c.raid = true
    c:login()
    c:select(c.guild)
    c:send("CHAT_MSG_LOOT", roll)
    c:send("CHAT_MSG_SYSTEM", roll .. " für [Schwert]")
    c:send("CHAT_MSG_SYSTEM", "Bärt hat für [Schwert] Bedarf gewählt.")
    c:send("CHAT_MSG_SYSTEM", c.secret)
    check(#c.group.lines, 0, "loot and protected system messages stay out of Raid")
    c:send("CHAT_MSG_SYSTEM", roll)
    check(c.group.lines[1], roll, "manual roll in Raid while reading Guild")
    check(#c.main.lines + #c.guild.lines, 0, "no copy of raid roll in General or Guild")
    check(c:badge(c.group), "1", "only the manual roll increments the Raid badge")
    check(c:badge(c.main), nil, "raid roll leaves General badge alone")
    check(c.active, c.guild, "roll does not change tabs")
    c:select(c.group)
    c.instance = true
    c:send("GROUP_ROSTER_UPDATE")
    c:send("CHAT_MSG_SYSTEM", roll)
    check(#c.group.lines, 2, "one more roll in an instance raid")
    check(c:badge(c.group), nil, "visible raid rolls stay read")
    c.raid, c.instance, c.party = false, false, true
    c:send("GROUP_ROSTER_UPDATE")
    c:send("CHAT_MSG_SYSTEM", roll)
    check(c.main.lines[1], roll, "party rolls go back to General")
    check(#c.group.lines, 2, "party chat stays free of rolls")
    c.raid = true
    c:send("GROUP_ROSTER_UPDATE")
    c.env.FCF_Close(c.group)
    c:send("CHAT_MSG_SYSTEM", roll)
    check(#c.main.lines, 2, "closed Raid tab falls back to General")
end

do
    local c = client()
    c:login()
    c:send("CHAT_MSG_PING", "Warnung: 25%", "Bert")
    check(c.rows[1].label.text, "Bert: Warnung: 25%", "ping keeps original text")
    c:send("CHAT_MSG_PING", c.secret, c.secret)
    check(c.rows[2].label.args[2], c.secret, "protected ping rendered directly")
    c.env.SlashCmdList.WOWCHATFOREVER("test")
    check(#c.rows, 2, "recycle ping rows")
    check(c.rows[1].label.text, "Ada: Helfen", "local preview")
    c.rows[1].animation:OnFinished()
    check(c.rows[1].shown, false, "expired ping")
    check(#c.main.lines + #c.guild.lines + #c.group.lines, 0, "no ping in chat")
end

do
    local c = client({ existing = { [4] = "Gilde" } })
    c:login()
    check(c.frames[4].events.CHAT_MSG_GUILD, nil, "do not claim a tab based on name alone")
    check(next(c.group.messageTypeList), nil, "nothing to persist in General on close")
    c:message("CHAT_MSG_PARTY")
    c.env.FCF_Close(c.group)
    check(c:badge(c.group), nil, "release the badge on close")
    check(c.group.events.CHAT_MSG_PARTY, nil, "release player chat on close")
    check(c.group.events.CHAT_MSG_MONSTER_PARTY, nil, "release dialogue on close")
    check(c.group.events.CHAT_MSG_CHANNEL, true, "restore channel handling for slot reuse")
    only(c, "CHAT_MSG_RAID", c.main)
    local reload = client({ saved = c.env.WoWChatForeverDB, existing = { [4] = "Gilde", [6] = "Gilde" } })
    reload:login()
    check(reload.opened, 1, "only recreate closed window")
    check(reload.guild.id, 6, "reuse the saved guild window")
    local full = client({ max = 4, existing = { [4] = "Eigener Tab" } })
    full:login()
    only(full, "CHAT_MSG_RAID_WARNING", full.main)
    only(full, "CHAT_MSG_GUILD", full.main)
end

do
    local c = client()
    c:login()
    c.env.SlashCmdList.WOWCHATFOREVER("npc")
    local reloaded = client({ saved = c.env.WoWChatForeverDB, existing = { [4] = "Gruppe", [5] = "Gilde" } })
    reloaded.raid, reloaded.zone = true, "raid"
    reloaded:login()
    check(reloaded.opened, 0, "reuse both saved tabs")
    check(reloaded.active, reloaded.group, "raid already in progress")
    check(reloaded.group.name, "Raid", "rename reused tab")
    reloaded:message("CHAT_MSG_MONSTER_YELL")
    check(#reloaded.group.lines, 0, "remember strict mode after reload")
    local changed = client({ saved = c.env.WoWChatForeverDB, existing = { [4] = "Handel", [5] = "Gilde" } })
    changed:login()
    check(changed.frames[4].events.CHAT_MSG_CHANNEL, true, "preserve a reassigned slot")
    check(changed.group.id, 6, "replace only the missing group tab")
end

do
    local function sender(c, event, name, guid, discord)
        return c.env.ChatFrameUtil.GetDecoratedSenderName("CHAT_MSG_" .. event,
            "Hallo", name, "", "", "", "", 0, 1, "", 0, 15, guid, 0, false, discord)
    end
    local c = client({ classColors = "1" })
    c:login()
    local mage = "|cff3fc7ebBert-Realm|r"
    local druid = "|cffff7c0aEva|r"
    for kind in ([[GUILD OFFICER PARTY PARTY_LEADER RAID RAID_LEADER RAID_WARNING INSTANCE_CHAT
        INSTANCE_CHAT_LEADER SAY YELL CHANNEL WHISPER WHISPER_INFORM EMOTE TEXT_EMOTE]]):gmatch("%S+") do
        check(sender(c, kind, "Bert-Realm", "Player-2"), mage, "sender class with native colors off in " .. kind)
    end
    check(sender(c, "GUILD", "Eva", "Player-3"), druid, "resolve class from an active unit")
    check(sender(c, "GUILD", "Ben", "Player-4"), "Ben", "unknown player")
    check(sender(c, "RAID", "Ben", c.secret), "Ben", "protected GUID")
    check(sender(c, "RAID", c.secret, "Player-2"), c.secret, "protected sender")
    check(sender(c, "MONSTER_PARTY", "Eva", "Creature-3"), "Eva", "NPC stays uncolored")
    check(sender(c, "GUILD", mage, "Player-2"), mage, "already decorated sender")
    c.env.Enum = { DiscordDisplayNameType = { GlobalName = 1 } }
    local discord = { userID = 123, lastOnlineGUID = "Player-3", lastOnlineName = "Eva" }
    check(sender(c, "GUILD_DISCORD", "Eva", "", discord), druid, "linked Discord character")
    c:message("CHAT_MSG_PING", "Eva", "Player-3")
    check(c.rows[1].label.text, druid .. ": Hallo", "only the ping sender has a class color")
    local native = client({ classColors = "0" })
    native:login()
    check(sender(native, "GUILD", "Bert-Realm", "Player-2"), mage, "no double color with native colors on")
end

dofile("tests/history.lua")(client, check)

print(("WoWChat Forever: %d checks passed"):format(passed))
