-- Launch a fresh character for each scenario. With WOW_UI_ADDONS set, use the
-- Forever client's actual chat subscriptions, name formatter and filter registry.
local function subscriptions(env)
    local dir = os.getenv("WOW_UI_ADDONS")
    if dir then
        local function loadUI(path)
            setfenv(assert(loadfile(dir .. "/Blizzard_ChatFrameBase/" .. path)), env)()
        end
        env.CopyTable = function(t)
            local copy = {}
            for k, v in pairs(t) do copy[k] = v end
            return copy
        end
        env.tinsert = table.insert
        env.tContains = function(list, key)
            for _, value in pairs(list) do
                if key == value then return true end
            end
        end
        loadUI("Shared/ChatTypeInfoConstants.lua")
        loadUI("Mainline/ChatTypeInfoConstantsOverride.lua")
        loadUI("Shared/ChatFrame.lua")
        env.ChatFrameConstants = { MaxRememberedWhisperTargets = 2 }
        env.canaccessvalue = function(value) return not env.issecretvalue(value) end
        env.securecallfunction = function(fn, ...) return fn(...) end
        env.SecureTypes = {
            CreateSecureMap = function() return {} end,
            CreateSecureArray = function()
                return {
                    FindInTableIf = function(self, predicate)
                        for k, v in ipairs(self) do if predicate(v) then return k end end
                    end,
                    Insert = table.insert,
                    Enumerate = ipairs,
                }
            end,
        }
        loadUI("Shared/ChatFrameUtil.lua")
        loadUI("Shared/ChatFrameFilters.lua")
    else
        local filter
        env.ChatFrameUtil = {
            AddSenderNameFilter = function(fn) filter = fn end,
            DisplaySystemMessage = function(frame, text) frame:AddMessage(text) end,
            GetDecoratedSenderName = function(event, ...)
                local name = select(2, ...)
                if filter then return filter(event, name, ...) or name end
                return name
            end,
        }
        local groups = {
            PARTY = { "CHAT_MSG_PARTY", "CHAT_MSG_MONSTER_PARTY" },
            GUILD = { "CHAT_MSG_GUILD", "GUILD_MOTD" },
            GUILD_ACHIEVEMENT = { "CHAT_MSG_GUILD_ACHIEVEMENT", "CHAT_MSG_GUILD_ITEM_LOOTED" },
            SYSTEM = { "CHAT_MSG_SYSTEM", "PLAYER_LEVEL_UP" },
            MONSTER_BOSS_EMOTE = { "CHAT_MSG_RAID_BOSS_EMOTE" },
            MONSTER_BOSS_WHISPER = { "CHAT_MSG_RAID_BOSS_WHISPER" },
            CHANNEL = { "CHAT_MSG_CHANNEL_NOTICE", "CHAT_MSG_CHANNEL_JOIN" },
        }
        local types = [[SAY YELL EMOTE WHISPER BN_WHISPER PARTY_LEADER GUILD_DISCORD OFFICER
            RAID RAID_LEADER RAID_WARNING INSTANCE_CHAT INSTANCE_CHAT_LEADER MONSTER_SAY
            MONSTER_YELL MONSTER_EMOTE MONSTER_WHISPER LOOT MONEY TRADESKILLS OPENING CURRENCY
            SKILL PET_INFO COMBAT_MISC_INFO COMBAT_XP_GAIN COMBAT_HONOR_GAIN COMBAT_FACTION_CHANGE
            ACHIEVEMENT COLLECTED_APPEARANCE BG_HORDE BG_ALLIANCE BG_NEUTRAL TARGETICONS
            BN_INLINE_TOAST_ALERT PING ERRORS IGNORED]]
        for kind in types:gmatch("%S+") do groups[kind] = { "CHAT_MSG_" .. kind } end
        env.ChatTypeGroup = groups
        env.ChatFrameMixin = {
            ContainsMessageGroup = function(self, key) return self.messageTypeList[key] end,
            AddSingleMessageType = function(self, event)
                self.messageTypeList[env.ChatTypeGroupInverted[event]] = true
                self:RegisterEvent(event)
            end,
            UnregisterAllMessageGroups = function(self)
                for key in pairs(self.messageTypeList) do
                    for _, ev in ipairs(groups[key]) do self:UnregisterEvent(ev) end
                end
                self.messageTypeList = {}
            end,
        }
    end
    env.ChatTypeGroupInverted = {}
    for key, events in pairs(env.ChatTypeGroup) do
        for _, name in ipairs(events) do env.ChatTypeGroupInverted[name] = key end
    end
end

local function classColor(hex)
    return { WrapTextInColorCode = function(_, text) return "|c" .. hex .. text .. "|r" end }
end

return function(options)
    options = options or {}
    local c = { frames = {}, rows = {}, badges = {}, timers = {}, secret = {}, opened = 0 }
    local env = setmetatable({
        SlashCmdList = {}, GENERAL_CHAT_DOCK = {}, UIParent = {}, RaidWarningFrame = {},
        PARTY = "Gruppe", GUILD = "Gilde", CHAT_PING_GET = "%s: ",
        PING_SUBJECT_TYPE_ASSIST_POINT = "Helfen", LE_PARTY_CATEGORY_INSTANCE = 2,
        VIDEO_OPTIONS_ENABLED = "Aktiviert", VIDEO_OPTIONS_DISABLED = "Deaktiviert",
        RANDOM_ROLL_RESULT = options.roll or "%1$s würfelt. Ergebnis: %2$d (%3$d-%4$d)",
        WoWChatForeverDB = options.saved,
        GetLocale = function() return "deDE" end,
        GetCVar = function(name)
            if name == "chatClassColorOverride" then return options.classColors or "1" end
            assert(name == "chatStyle")
            return options.style or "im"
        end,
        C_ChatInfo = { IsTimerunningPlayer = function() return false end },
        RAID_CLASS_COLORS = { MAGE = classColor("ff3fc7eb"), DRUID = classColor("ffff7c0a") },
        C_CreatureInfo = { GetClassInfo = function(id)
            assert(id ~= c.secret)
            if id == 11 then return { classFile = "DRUID" } end
        end },
        GetPlayerInfoByGUID = function(guid)
            if guid == "Player-2" then return "Magier", "MAGE" end
        end,
        UnitClassFromGUID = function(guid)
            assert(guid ~= c.secret)
            if guid == "Player-3" then return "Druide", "DRUID" end
        end,
        IsInInstance = function() return c.zone ~= nil, c.zone or "none" end,
        IsInGroup = function(category)
            if category == 2 then return c.instance end
            return c.party or c.raid or c.instance
        end,
        IsInRaid = function() return c.raid end,
        IsInGuild = function() return true end,
        UnitGUID = function() return "Player-1" end,
        UnitFullName = function() return "Ada", "Realm" end,
        UnitName = function() return "Ada" end,
        issecretvalue = function(value) return value == c.secret end,
        C_Timer = { After = function(_, fn) table.insert(c.timers, fn) end },
        EventRegistry = { RegisterCallback = function(_, event, callback)
            assert(event == "ChatFrame.OnEditBoxFocusLost")
            c.focusLost = callback
        end },
        UIErrorsFrame = { AddMessage = function(_, text) c.notice = text end },
    }, { __index = _G })
    env._G = env
    c.env = env
    subscriptions(env)

    local function noop() end
    local widget = {}
    for method in ([[SetSize SetAtlas SetAllPoints SetPoint SetVertexColor SetIgnoreParentAlpha
        SetFrameStrata SetClampedToScreen SetMaxLines SetShadowOffset SetShadowColor SetTextColor
        ClearAllPoints SetStartDelay SetDuration SetFromAlpha SetToAlpha Stop Play UpdateHeader]]):gmatch("%S+") do
        widget[method] = noop
    end
    local function object()
        return setmetatable({ events = {}, shown = true }, { __index = widget })
    end
    function widget:RegisterEvent(name) self.events[name] = true end
    function widget:UnregisterEvent(name) self.events[name] = nil end
    function widget:SetScript(name, fn) self[name] = fn end
    function widget:Show() self.shown = true end
    function widget:Hide() self.shown = false end
    function widget:IsVisible() return self.shown end
    function widget:GetID() return self.id end
    function widget:SetChatType(kind) self.kind = kind end
    function widget:SetStickyType(kind) self.sticky = kind end
    function widget:GetStickyType() return self.sticky end
    function widget:SetText(text) self.text = tostring(text) end
    function widget:ClearText() self.text = nil end
    function widget:SetFormattedText(fmt, name, text)
        self.args = { name, text }
        if name ~= c.secret and text ~= c.secret then self.text = fmt:format(name, text) end
    end
    widget.CreateTexture, widget.CreateFontString = object, object
    widget.CreateAnimationGroup, widget.CreateAnimation = object, object
    function env.CreateFrame(_, _, parent)
        local new = object()
        if parent == env.UIParent then
            table.insert(c.rows, new)
        elseif parent then
            c.badges[parent.id] = new
        else
            c.listener = new
        end
        return new
    end

    local function chatFrame(id, title)
        local frame = object()
        for k, v in pairs(env.ChatFrameMixin) do frame[k] = v end
        frame.id, frame.isDocked, frame.name, frame.savedTitle = id, true, title, title
        frame.editBox, frame.lines, frame.messageTypeList = object(), {}, {}
        frame.limit, frame.offset = 128, 0
        function frame:AddMessage(text) table.insert(self.lines, text) end
        function frame:GetMaxLines() return self.limit end
        function frame:SetMaxLines(limit) self.limit = limit end
        function frame:GetNumMessages() return #self.lines end
        function frame:GetScrollOffset() return self.offset end
        function frame:AddOnDisplayRefreshedCallback(fn) self.refreshed = fn end
        function frame:Clear() self.lines, self.offset = {}, 0 end
        function frame:BackFillMessage(text)
            assert(#self.lines < self.limit, "history displaced a live line")
            table.insert(self.lines, 1, text)
        end
        frame.editBox.sticky = "SAY"
        frame:RegisterEvent("CHAT_MSG_CHANNEL")
        frame:RegisterEvent("CHAT_SERVER_DISCONNECTED")
        frame:Hide()
        c.frames[id] = frame
        return frame
    end
    function c:loadSettings()
        for _, f in pairs(self.frames) do f:UnregisterAllMessageGroups() end
        for event in pairs(env.ChatTypeGroupInverted) do self.main:AddSingleMessageType(event) end
    end
    c.main = chatFrame(1, "Allgemein")
    for id, name in pairs(options.existing or {}) do chatFrame(id, name) end
    c:loadSettings()
    env.DEFAULT_CHAT_FRAME = c.main
    function env.ChatFrameUtil.GetActiveWindow() return c.editing end
    function env.ChatFrameUtil.DisplaySystemMessageInPrimary(text) table.insert(c.main.lines, text) end
    function env.GetChatWindowInfo(id) return c.frames[id].savedTitle end
    function env.FCF_IsChatWindowIndexReserved(id) return id <= 3 end
    function env.FCF_IsChatWindowIndexActive(id) return c.frames[id] ~= nil end
    function env.FCF_GetChatFrameByID(id) return c.frames[id] end
    env.FCFTab_GetChatTabByID = env.FCF_GetChatFrameByID
    function env.FCFDock_GetSelectedWindow() return c.active end
    function env.FCFDock_SelectWindow(_, frame)
        if c.active then c.active:Hide() end
        c.active = frame
        frame:Show()
    end
    function env.FCF_Tab_OnClick(tab, button)
        assert(button == "LeftButton")
        env.FCFDock_SelectWindow(env.GENERAL_CHAT_DOCK, tab)
    end
    function env.FCF_OpenNewWindow(title, noDefault)
        assert(noDefault)
        for id = 4, options.max or 10 do
            if not c.frames[id] then
                local frame = chatFrame(id, title)
                env.FCFDock_SelectWindow(env.GENERAL_CHAT_DOCK, frame)
                c.opened = c.opened + 1
                return frame, id
            end
        end
    end
    function env.FCF_Close(frame)
        if frame == c.active then c:select(c.main) end
        frame.isDocked = nil
        frame:UnregisterAllMessageGroups()
        c.frames[frame.id] = nil
    end
    function env.FCF_SetWindowName(frame, title, temporary)
        assert(temporary)
        frame.name = title
    end
    env.FCF_DockUpdate = noop
    function env.FCF_StartAlertFlash(frame) frame.flashing = true end
    function env.FCF_StopAlertFlash(frame) frame.flashing = false end
    function env.hooksecurefunc(key, fn)
        local before = assert(env[key])
        env[key] = function(...) before(...) fn(...) end
    end
    function c:select(frame) self.env.FCF_Tab_OnClick(frame, "LeftButton") end
    function c:send(event, ...)
        for _, frame in pairs(self.frames) do
            if frame.events[event] then table.insert(frame.lines, (...)) end
        end
        if self.listener.events[event] then self.listener:OnEvent(event, ...) end
    end
    function c:message(event, name, guid)
        self:send(event, "Hallo", name or "Bert", "", "", "", "", 0, 0, "", 0, 15, guid, 0, false, false, false)
    end
    function c:badge(frame)
        local b = self.badges[frame.id]
        return b and b.shown and b.label.text or nil
    end
    function c:login()
        self:send("PLAYER_ENTERING_WORLD", true, false)
        self.group, self.guild = self.addon.windows.group, self.addon.windows.guild
    end
    function c:tick()
        local timers = self.timers
        self.timers = {}
        for _, fn in ipairs(timers) do fn() end
    end
    function c:endEdit()
        self.focusLost()
        self.editing = nil
        self:tick()
    end
    c:select(c.main)
    c.addon = {}
    for file in io.lines("WoWChatForever/WoWChatForever.toc") do
        if file:match("%.lua$") then
            local chunk = assert(loadfile("WoWChatForever/" .. file))
            setfenv(chunk, env)("WoWChatForever", c.addon)
        end
    end
    return c
end
