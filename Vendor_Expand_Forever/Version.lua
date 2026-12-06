-- Vendor Expand (Forever) : alerte de nouvelle version
-- Les addons n'ont pas acces a internet (CurseForge) : la version est comparee a celle des autres
-- joueurs qui ont l'addon. "V:<version>" part a la guilde a la connexion et au groupe / raid quand il
-- change. Une version plus recente entendue affiche une ligne dans le chat, puis un rappel a chaque
-- connexion jusqu'a la mise a jour. Un joueur en retard recoit la notre en chuchotement d'addon.
local ADDON, ns = ...

local PREFIX = "VendorExpandFEV"
local getMeta = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
local VERSION = getMeta(ADDON, "Version") or "?"
ns.VERSION = VERSION

local function numbers(v)
    local t = {}
    for n in tostring(v or ""):gmatch("%d+") do t[#t + 1] = tonumber(n) end
    return t
end

-- vrai si la version a est plus recente que b
local function IsNewer(a, b)
    local x, y = numbers(a), numbers(b)
    if #x == 0 or #y == 0 then return false end
    for i = 1, math.max(#x, #y) do
        local p, q = x[i] or 0, y[i] or 0
        if p ~= q then return p > q end
    end
    return false
end

local function Enabled() return ns.db and not ns.db.noVersionCheck end

local warned = false
local function Warn(v)
    if warned then return end
    warned = true
    print(ns.PREFIX .. ns.L.newVersion:format(v, VERSION))
end

local lastSent, replied = {}, {}
local function Send(channel, target)
    if not (Enabled() and C_ChatInfo and C_ChatInfo.SendAddonMessage) then return end
    local key, now = channel .. (target or ""), GetTime()
    if lastSent[key] and now - lastSent[key] < 10 then return end
    lastSent[key] = now
    pcall(C_ChatInfo.SendAddonMessage, PREFIX, "V:" .. VERSION, channel, target)
end

local function Broadcast()
    if IsInGuild() then Send("GUILD") end
    if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then Send("INSTANCE_CHAT")
    elseif IsInRaid() then Send("RAID")
    elseif IsInGroup() then Send("PARTY") end
end

local function OnPeerVersion(v, sender)
    if not Enabled() or not v or v == "" or v == "?" then return end
    if IsNewer(v, VERSION) then
        if not ns.db.newestVersion or IsNewer(v, ns.db.newestVersion) then ns.db.newestVersion = v end
        Warn(v)
    elseif sender and IsNewer(VERSION, v) and not replied[sender] then
        replied[sender] = true
        C_Timer.After(1 + math.random() * 4, function() Send("WHISPER", sender) end)
    end
end

-- /vef version [on|off]
function ns.VersionCommand(arg)
    if arg == "on" or arg == "off" then
        ns.db.noVersionCheck = arg == "off" or nil
        if arg == "on" then Broadcast() end
    end
    print(ns.PREFIX .. ns.L.versionState:format(VERSION, Enabled() and ns.L.on or ns.L.off))
end

function ns.InitVersion()
    -- mis a jour depuis la derniere alerte : on l'oublie ; sinon rappel
    local newest = ns.db.newestVersion
    if newest and not IsNewer(newest, VERSION) then
        ns.db.newestVersion = nil
    elseif newest and Enabled() then
        C_Timer.After(8, function() Warn(newest) end)
    end

    if not (C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix) then return end
    C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
    local me = UnitName("player")
    local f = CreateFrame("Frame")
    f:RegisterEvent("CHAT_MSG_ADDON")
    f:RegisterEvent("GROUP_ROSTER_UPDATE")
    f:SetScript("OnEvent", function(_, event, prefix, msg, _, sender)
        if event == "GROUP_ROSTER_UPDATE" then
            C_Timer.After(2, Broadcast)
        elseif prefix == PREFIX and msg and sender then
            local v = msg:match("^V:(.+)$")
            if v and sender:gsub("%-.*$", "") ~= me then OnPeerVersion(v, sender) end
        end
    end)
    C_Timer.After(10, Broadcast)   -- la liste de guilde n'est pas prete des la connexion
end
