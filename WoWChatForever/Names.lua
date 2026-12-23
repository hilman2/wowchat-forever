local _, Chat = ...

local function classColor(guid, classID)
    if not issecretvalue(classID) and classID then
        local info = C_CreatureInfo.GetClassInfo(classID)
        if info and RAID_CLASS_COLORS[info.classFile] then
            return RAID_CLASS_COLORS[info.classFile]
        end
    end
    if issecretvalue(guid) or type(guid) ~= "string" or not guid:match("^Player%-") then return end
    local _, class = GetPlayerInfoByGUID(guid)
    if issecretvalue(class) then return end
    if not class then _, class = UnitClassFromGUID(guid) end
    if not issecretvalue(class) then return RAID_CLASS_COLORS[class] end
end

function Chat.colorName(name, guid, classID)
    -- Blizzard applies its own class color before running sender filters.
    if issecretvalue(name) or not name or name:find("|c", 1, true) then return name end
    local color = classColor(guid, classID)
    if color then return color:WrapTextInColorCode(name) end
    return name
end

-- Only change the display name. Blizzard still builds the link from the
-- original sender, including the realm, and formats the message itself.
ChatFrameUtil.AddSenderNameFilter(function(_, name, ...)
    local guid = select(12, ...)
    local discord = select(15, ...)
    if not issecretvalue(discord) and discord and not issecretvalue(discord.userID) and discord.userID ~= 0 then
        guid = discord.lastOnlineGUID
    end
    return Chat.colorName(name, guid)
end)
