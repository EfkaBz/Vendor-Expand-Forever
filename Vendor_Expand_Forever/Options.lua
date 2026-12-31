-- Vendor Expand (Forever) : page dans Echap > Options > AddOns et entree du menu des addons du jeu
-- L'addon n'a pas de fenetre a lui : ses reglages sont sur la fenetre du marchand. Interface Blizzard
-- (comme le reste de l'addon).
local ADDON, ns = ...

local NAME = "Vendor Expand (Forever)"
local category, panel

local function CloseGameSettings()
    if SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
    if InterfaceOptionsFrame and InterfaceOptionsFrame:IsShown() then HideUIPanel(InterfaceOptionsFrame) end
    if GameMenuFrame and GameMenuFrame:IsShown() then HideUIPanel(GameMenuFrame) end
end

-- la fenetre du marchand ne s'ouvre qu'en parlant a un marchand
local function OpenMerchant()
    CloseGameSettings()
    if MerchantFrame and MerchantFrame:IsShown() then return end
    if MerchantFrame and GetMerchantNumItems and (GetMerchantNumItems() or 0) > 0 then
        ShowUIPanel(MerchantFrame)
        if MerchantFrame:IsShown() then return end
    end
    print(ns.PREFIX .. ns.L.optNoMerchant)
end

function ns.OpenSettings()
    if Settings and Settings.OpenToCategory and category then
        Settings.OpenToCategory(category.GetID and category:GetID() or category.ID)
    elseif InterfaceOptionsFrame_OpenToCategory and panel then
        InterfaceOptionsFrame_OpenToCategory(panel)
        InterfaceOptionsFrame_OpenToCategory(panel)   -- le premier appel ne descend pas toujours jusqu'a la page
    end
end

local function BuildPanel(p)
    local L = ns.L
    local icon = p:CreateTexture(nil, "ARTWORK")
    icon:SetSize(40, 40)
    icon:SetPoint("TOPLEFT", 16, -16)
    icon:SetTexture(ns.ICON)

    local title = p:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("LEFT", icon, "RIGHT", 12, 6)
    title:SetText(NAME)
    local version = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    version:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
    version:SetText("v" .. (ns.VERSION or "?"))

    local hint = p:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    hint:SetPoint("TOPLEFT", icon, "BOTTOMLEFT", 0, -18)
    hint:SetPoint("RIGHT", p, "RIGHT", -16, 0)
    hint:SetJustifyH("LEFT")
    hint:SetSpacing(3)
    hint:SetText(L.optHint)

    local open = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
    open:SetSize(220, 26)
    open:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", 0, -14)
    open:SetText(L.optOpen)
    open:SetScript("OnClick", OpenMerchant)
    ns.BugButton(p):SetPoint("LEFT", open, "RIGHT", 10, 0)
end

local function RegisterSettings()
    panel = CreateFrame("Frame")
    panel.name = NAME
    panel:SetScript("OnShow", function(self)
        if not self.built and ns.L then self.built = true; BuildPanel(self) end   -- construit au premier affichage
    end)
    if Settings and Settings.RegisterCanvasLayoutCategory then
        category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
        Settings.RegisterAddOnCategory(category)
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
    end
end
RegisterSettings()

-- menu des addons du jeu (bouton en haut a droite de la minicarte)
if AddonCompartmentFrame and AddonCompartmentFrame.RegisterAddon then
    AddonCompartmentFrame:RegisterAddon({
        text = NAME,
        icon = ns.ICON,
        notCheckable = true,
        func = function() ns.OpenSettings() end,
        funcOnEnter = function(button)
            GameTooltip:SetOwner(button, "ANCHOR_LEFT")
            GameTooltip:SetText(NAME .. " |cff999999v" .. (ns.VERSION or "?") .. "|r")
            GameTooltip:AddLine(ns.L.clickOptions, 1, 1, 1)
            GameTooltip:AddLine(ns.L.wheelTip, 0.75, 0.75, 0.75)
            GameTooltip:AddLine("/vef help", 0.75, 0.75, 0.75)
            GameTooltip:Show()
        end,
        funcOnLeave = function() GameTooltip:Hide() end,
    })
end
