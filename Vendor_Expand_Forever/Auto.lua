-- Vendor Expand (Forever) - automatisation a l'ouverture du marchand :
-- reparation (banque de guilde puis argent du joueur), vente des objets gris,
-- reapprovisionnement des objets choisis. Maj enfoncee a l'ouverture : rien d'automatique.

local _, ns = ...

local GetItemInfo = GetItemInfo or (C_Item and C_Item.GetItemInfo)
local GetItemCount = GetItemCount or (C_Item and C_Item.GetItemCount)
local C = C_Container
local POOR = (Enum and Enum.ItemQuality and Enum.ItemQuality.Poor) or 0

local function Say(fmt, ...) print(ns.PREFIX .. fmt:format(...)) end

-- file d'actions espacees dans le temps, arretee si le marchand se ferme
local function RunQueue(steps, interval, onDone)
    local i = 0
    local function nextStep()
        i = i + 1
        if not MerchantFrame:IsShown() or i > #steps then
            if onDone then onDone(i > #steps) end
            return
        end
        steps[i]()
        C_Timer.After(interval, nextStep)
    end
    nextStep()
end

-- ----------------------------------------------------------------------------
-- Reparation
-- ----------------------------------------------------------------------------
local function PaySelf(cost)
    if GetMoney() >= cost then
        RepairAllItems()
        Say(ns.L.repaired, ns.MoneyText(cost))
    else
        Say(ns.L.repairNoMoney, ns.MoneyText(cost))
    end
end

local function Repair()
    local db = ns.db
    if not db.autoRepair or not CanMerchantRepair or not CanMerchantRepair() then return end
    local cost, can = GetRepairAllCost()
    if not can or not cost or cost <= 0 then return end
    if db.guildRepair and IsInGuild() and CanGuildBankRepair and CanGuildBankRepair() then
        local limit = GetGuildBankWithdrawMoney and GetGuildBankWithdrawMoney() or -1
        if limit < 0 or limit >= cost then
            RepairAllItems(true)
            -- la banque de guilde peut refuser (fonds, limite du jour) : on verifie, sinon on paie soi-meme
            C_Timer.After(0.5, function()
                local left = GetRepairAllCost()
                if left and left > 0 then
                    if MerchantFrame:IsShown() then PaySelf(left) end
                else
                    Say(ns.L.repairedGuild, ns.MoneyText(cost))
                end
            end)
            return
        end
    end
    PaySelf(cost)
end

-- ----------------------------------------------------------------------------
-- Vente des objets gris
-- ----------------------------------------------------------------------------
local function NumSlots(bag)
    if C and C.GetContainerNumSlots then return C.GetContainerNumSlots(bag) or 0 end
    return GetContainerNumSlots and GetContainerNumSlots(bag) or 0
end

local function SlotInfo(bag, slot)
    if C and C.GetContainerItemInfo then
        local t = C.GetContainerItemInfo(bag, slot)
        if t then return t.quality, t.hasNoValue, t.hyperlink, t.stackCount, t.isLocked end
    elseif GetContainerItemInfo then
        local _, count, locked, quality, _, _, link, _, noValue = GetContainerItemInfo(bag, slot)
        return quality, noValue, link, count, locked
    end
end

local UseItem = (C and C.UseContainerItem) or UseContainerItem

local function SellJunk()
    if not ns.db.sellJunk or not UseItem then return end
    local lastBag = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
    local steps, total = {}, 0
    for bag = 0, lastBag do
        for slot = 1, NumSlots(bag) do
            local quality, noValue, link, count, locked = SlotInfo(bag, slot)
            if link and quality == POOR and not noValue and not locked then
                local price = select(11, GetItemInfo(link)) or 0
                if price > 0 then
                    total = total + price * (count or 1)
                    steps[#steps + 1] = function()
                        local _, _, l2 = SlotInfo(bag, slot)
                        if l2 == link then UseItem(bag, slot) end
                    end
                end
            end
        end
    end
    if #steps == 0 then return end
    RunQueue(steps, 0.15, function(complete)
        if complete then Say(ns.L.sold, #steps, ns.MoneyText(total)) end
    end)
end

-- ----------------------------------------------------------------------------
-- Reapprovisionnement (objets payes en or uniquement)
-- ----------------------------------------------------------------------------
local function Restock()
    local db = ns.db
    if not db.restockOn or not next(db.restock) then return end
    local steps, bought = {}, {}
    for index = 1, GetMerchantNumItems() do
        local id = ns.ItemID(index)
        local want = id and db.restock[id]
        local info = want and ns.ItemInfo(index)
        if info and not info.extendedCost and info.isPurchasable ~= false then
            local need = want - (GetItemCount(id) or 0)
            local step = info.stackCount
            local qty = math.min(math.ceil(need / step) * step, ns.MaxBuy(index, info))
            if need > 0 and qty >= step then
                local per = (GetMerchantItemMaxStack and GetMerchantItemMaxStack(index)) or step
                per = math.max(step, math.floor(per / step) * step)
                local link = GetMerchantItemLink(index) or info.name
                local left = qty
                while left > 0 do
                    local n = math.min(per, left)
                    left = left - n
                    steps[#steps + 1] = function()
                        -- l'argent a pu baisser entre-temps : on reverifie
                        local cur = ns.ItemInfo(index)
                        if cur and ns.MaxBuy(index, cur) >= n then
                            BuyMerchantItem(index, n)
                            bought[link] = (bought[link] or 0) + n
                        end
                    end
                end
            end
        end
    end
    if #steps == 0 then return end
    RunQueue(steps, 0.25, function()
        local parts = {}
        for link, n in pairs(bought) do parts[#parts + 1] = n .. " x " .. link end
        if #parts > 0 then Say(ns.L.restocked, table.concat(parts, ", ")) end
    end)
end

function ns.RunAuto()
    if not ns.db or IsShiftKeyDown() then return end
    Repair()
    SellJunk()
    C_Timer.After(0.3, function()
        if MerchantFrame:IsShown() then Restock() end
    end)
end
