-- ForeverUnitFrames: Einstellungen unter Optionen → AddOns
-- Hauptseite "ForeverUnitFrames" (Optik) mit Unterseiten Spieler, Ziel, Profile
local _, ns = ...
local L = ns.L

local refreshers = {}

local function Refresh()
    for _, fn in ipairs(refreshers) do fn() end
end
ns.RefreshOptions = Refresh

local function Get(path)
    local t = ns.profile
    for i = 1, #path - 1 do t = t[path[i]] end
    return t[path[#path]]
end

local function Set(path, v)
    local t = ns.profile
    for i = 1, #path - 1 do t = t[path[i]] end
    t[path[#path]] = v
end

---------------------------------------------------------------------------
-- Bausteine
---------------------------------------------------------------------------
local GOLD = { 0.95, 0.85, 0.6 }

local function Label(parent, text, x, y, size, color)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    ns.SetFont(fs, size or 11, "")
    fs:SetPoint("TOPLEFT", x, y)
    fs:SetJustifyH("LEFT")
    fs:SetText(text)
    local c = color or { 0.65, 0.67, 0.72 }
    fs:SetTextColor(c[1], c[2], c[3])
    return fs
end

local function Checkbox(parent, text, path, x, y)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(24, 24)
    cb:SetPoint("TOPLEFT", x, y)
    local fs = cb:CreateFontString(nil, "OVERLAY")
    ns.SetFont(fs, 12, "")
    fs:SetPoint("LEFT", cb, "RIGHT", 4, 0)
    fs:SetText(text)
    cb:SetScript("OnClick", function(self)
        Set(path, self:GetChecked() and true or false)
        ns:ApplyAll()
        Refresh()
    end)
    refreshers[#refreshers + 1] = function() cb:SetChecked(Get(path)) end
    return cb
end

-- onSet (optional): eigene Behandlung statt einfach den Wert zu speichern
local function Slider(parent, text, path, minV, maxV, step, x, y, fmt, onSet)
    fmt = fmt or "%.2f×"
    Label(parent, text, x, y)
    local s = CreateFrame("Slider", nil, parent)
    s:SetOrientation("HORIZONTAL")
    s:SetSize(220, 16)
    s:SetPoint("TOPLEFT", x, y - 18)
    s:SetMinMaxValues(minV, maxV)
    s:SetValueStep(step)
    s:SetObeyStepOnDrag(true)
    s:EnableMouse(true)
    s:EnableMouseWheel(true)
    local track = s:CreateTexture(nil, "BACKGROUND")
    track:SetPoint("LEFT"); track:SetPoint("RIGHT"); track:SetHeight(4)
    track:SetColorTexture(0.25, 0.27, 0.32, 1)
    s:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    local val = s:CreateFontString(nil, "OVERLAY")
    ns.SetFont(val, 12, "")
    val:SetPoint("LEFT", s, "RIGHT", 10, 0)
    s:SetScript("OnValueChanged", function(self, v)
        v = math.floor(v / step + 0.5) * step
        val:SetText(format(fmt, v))
        if self.updating then return end
        if onSet then
            onSet(v)
            ns:ApplyAll()
            Refresh()
        else
            Set(path, v)
            ns:ApplyAll()
        end
    end)
    s:SetScript("OnMouseWheel", function(self, delta)
        self:SetValue(self:GetValue() + delta * step)
    end)
    refreshers[#refreshers + 1] = function()
        s.updating = true
        s:SetValue(Get(path))
        val:SetText(format(fmt, Get(path)))
        s.updating = false
    end
    return s
end

-- Dropdown: neues Menüsystem, falls vorhanden, sonst das alte UIDropDownMenu
-- getOptions() liefert { {wert, anzeigetext}, ... }
local function Dropdown(parent, text, x, y, width, getOptions, getValue, setValue)
    Label(parent, text, x, y)
    local function onSelect(v)
        setValue(v)
        Refresh()
    end

    if MenuUtil and CreateFrame then
        local ok, dd = pcall(CreateFrame, "DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
        if ok and dd then
            dd:SetWidth(width)
            dd:SetPoint("TOPLEFT", x, y - 16)
            dd:SetupMenu(function(_, root)
                local opts = getOptions()
                if #opts > 20 and root.SetScrollMode then root:SetScrollMode(400) end
                for _, o in ipairs(opts) do
                    root:CreateRadio(o[2],
                        function() return getValue() == o[1] end,
                        function() onSelect(o[1]) end)
                end
            end)
            refreshers[#refreshers + 1] = function() dd:GenerateMenu() end
            return dd
        end
    end

    -- älterer Client
    local dd = CreateFrame("Frame", nil, parent, "UIDropDownMenuTemplate")
    dd:SetPoint("TOPLEFT", x - 16, y - 12)
    UIDropDownMenu_SetWidth(dd, width - 20)
    UIDropDownMenu_Initialize(dd, function()
        for _, o in ipairs(getOptions()) do
            local info = UIDropDownMenu_CreateInfo()
            info.text = o[2]
            info.checked = (getValue() == o[1])
            info.func = function() onSelect(o[1]) end
            UIDropDownMenu_AddButton(info)
        end
    end)
    refreshers[#refreshers + 1] = function()
        local cur = getValue()
        for _, o in ipairs(getOptions()) do
            if o[1] == cur then UIDropDownMenu_SetText(dd, o[2]) return end
        end
        UIDropDownMenu_SetText(dd, "–")
    end
    return dd
end

local function OptionDropdown(parent, text, path, options, x, y)
    return Dropdown(parent, text, x, y, 220,
        function() return options end,
        function() return Get(path) end,
        function(v) Set(path, v); ns:ApplyAll() end)
end

-- Aktionsknopf mit Sicherheitsabfrage: erster Klick fragt, zweiter Klick führt aus
local function ConfirmButton(parent, text, width, x, y, action)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 22)
    b:SetPoint("TOPLEFT", x, y)
    b:SetText(text)
    b:SetScript("OnClick", function(self)
        if self.armed and GetTime() - self.armed < 4 then
            self.armed = nil
            self:SetText(text)
            action()
            Refresh()
        else
            self.armed = GetTime()
            self:SetText(L["Sure? Click again"])
            C_Timer.After(4, function()
                if self.armed and GetTime() - self.armed >= 4 then
                    self.armed = nil; self:SetText(text)
                end
            end)
        end
    end)
    return b
end

local function OpenColorPicker(c, onChange)
    local prev = { r = c.r, g = c.g, b = c.b }
    local function apply()
        local r, g, b = ColorPickerFrame:GetColorRGB()
        c.r, c.g, c.b = r, g, b
        onChange()
    end
    local function cancel()
        c.r, c.g, c.b = prev.r, prev.g, prev.b
        onChange()
    end
    if ColorPickerFrame.SetupColorPickerAndShow then
        ColorPickerFrame:SetupColorPickerAndShow({
            r = c.r, g = c.g, b = c.b, hasOpacity = false,
            swatchFunc = apply, cancelFunc = cancel,
        })
    else
        ColorPickerFrame.hasOpacity = false
        ColorPickerFrame.func = apply
        ColorPickerFrame.cancelFunc = cancel
        ColorPickerFrame.previousValues = prev
        ColorPickerFrame:SetColorRGB(c.r, c.g, c.b)
        ColorPickerFrame:Hide()
        ColorPickerFrame:Show()
    end
end

-- Scrollbarer Inhaltsbereich, damit lange Seiten nicht über den Fensterrand laufen
local function MakeScroll(page, top, height)
    local ok, sf = pcall(CreateFrame, "ScrollFrame", nil, page, "ScrollFrameTemplate")
    if not ok or not sf then
        sf = CreateFrame("ScrollFrame", nil, page, "UIPanelScrollFrameTemplate")
    end
    sf:SetPoint("TOPLEFT", 0, top)
    sf:SetPoint("BOTTOMRIGHT", -26, 6)
    local child = CreateFrame("Frame", nil, sf)
    child:SetSize(600, height)
    sf:SetScrollChild(child)
    sf:SetScript("OnSizeChanged", function(_, w) if w and w > 0 then child:SetWidth(w) end end)
    return child
end

-- Eine Seite im Optionsfenster
-- top (optional): Oberkante des Scrollbereichs, falls darüber noch etwas fest stehen soll
local function NewPage(title, height, top)
    local page = CreateFrame("Frame")
    page:Hide()
    page:SetScript("OnShow", Refresh)
    Label(page, title, 14, -12, 16, GOLD)
    return page, MakeScroll(page, top or -40, height or 600)
end

local function Section(parent, text, x, y)
    local fs = Label(parent, text, x, y, 13, GOLD)
    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(0.85, 0.65, 0.29, 0.35)
    line:SetSize(260, 1)
    line:SetPoint("TOPLEFT", x, y - 18)
    return fs
end

---------------------------------------------------------------------------
-- Startseite: Logo, Anleitung, Befehle
---------------------------------------------------------------------------
local ADDON = ...
local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"

local function BuildMain(page)
    -- Kopf mit Logo
    local logo = page:CreateTexture(nil, "ARTWORK")
    logo:SetTexture(MEDIA .. "logo")
    logo:SetSize(96, 96)
    logo:SetPoint("TOPLEFT", 10, -8)

    local title = page:CreateFontString(nil, "OVERLAY")
    ns.SetFont(title, 26, "")
    title:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    title:SetPoint("TOPLEFT", logo, "TOPRIGHT", 12, -18)
    title:SetText("ForeverUnitFrames")

    local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    local version = meta and meta(ADDON, "Version") or ""
    local sub = Label(page, "", 0, 0, 12)
    sub:ClearAllPoints()
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    sub:SetText(L["Flat player and target frames with debuffs"] .. "   ·   " .. L["Version"] .. " " .. version)

    -- Anleitung
    local H = "|cffd8a64a"
    local guide = page:CreateFontString(nil, "OVERLAY")
    ns.SetFont(guide, 12, "")
    guide:SetTextColor(0.85, 0.86, 0.9)
    guide:SetJustifyH("LEFT")
    guide:SetJustifyV("TOP")
    guide:SetSpacing(3)
    -- Breite folgt der Seite, WoW bricht die Absätze selbst um
    guide:SetPoint("TOPLEFT", 16, -120)
    guide:SetPoint("RIGHT", page, "RIGHT", -24, 0)
    guide:SetWordWrap(true)
    guide:SetText(table.concat({
        H .. L["Settings"] .. "|r",
        L["On the left under ForeverUnitFrames you will find the pages Player, Target, Target of Target, Focus, a cast bar page for each of them and Profiles. Each frame has its own size, color, texture and portrait there."],
        "",
        H .. L["Moving"] .. "|r",
        L["Open Edit Mode via Esc and drag the frames highlighted in blue. When released they snap to the other frame (same height, stacked or mirrored) and, if enabled, to the grid."],
        "",
        H .. L["Buffs"] .. "|r",
        L["Shown above the frame by default. Gold border: cast by you. Glowing blue: on an enemy and removable by you."],
        "",
        H .. L["Debuffs"] .. "|r",
        format(L["Large icons: cast by you. Small, faded icons: cast by others. The border color shows the type: %s, %s, %s, %s. Anything you can remove yourself glows on your frame."],
            "|cff3399ff" .. L["Magic"] .. "|r", "|cff9900ff" .. L["Curse"] .. "|r",
            "|cff996600" .. L["Disease"] .. "|r", "|cff009900" .. L["Poison"] .. "|r"),
        "",
        H .. L["Controls"] .. "|r",
        L["Left-click a frame to target the unit, right-click opens its menu. Shift + left-click sets the focus, on the focus frame it clears it."],
        "",
        H .. L["Commands"] .. "|r",
        "|cffffffff/ff|r  –  " .. L["opens these settings"],
        "|cffffffff/ff unlock|r  –  " .. L["opens Edit Mode for moving frames"],
        "|cffffffff/foreverframes|r  –  " .. L["same as /ff"],
    }, "\n"))

    -- Optionen direkt unter dem Textende, egal wie lang er umbricht
    local cb = Checkbox(page, L["Hide Blizzard player, target and focus frames"], { "hideBlizzard" }, 14, 0)
    cb:ClearAllPoints()
    cb:SetPoint("TOPLEFT", guide, "BOTTOMLEFT", -2, -18)
    local hint = Label(page, L["Showing them again only takes effect after /reload."], 0, 0, 10)
    hint:ClearAllPoints()
    hint:SetPoint("TOPLEFT", cb, "BOTTOMLEFT", 30, -2)
    local cbFocus = Checkbox(page, L["Shift + left-click sets the focus"], { "shiftFocus" }, 14, 0)
    cbFocus:ClearAllPoints()
    cbFocus:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", -30, -10)
    local cbBuffs = Checkbox(page, L["Hide Blizzard's buff bar (top right)"], { "hideBlizzBuffs" }, 14, 0)
    cbBuffs:ClearAllPoints()
    cbBuffs:SetPoint("TOPLEFT", cbFocus, "BOTTOMLEFT", 0, -4)
    local cbDebuffs = Checkbox(page, L["Hide Blizzard's debuff bar (top right)"], { "hideBlizzDebuffs" }, 14, 0)
    cbDebuffs:ClearAllPoints()
    cbDebuffs:SetPoint("TOPLEFT", cbBuffs, "BOTTOMLEFT", 0, -4)
    if not ns.hasEditMode then
        local lock = Checkbox(page, L["Frames locked (uncheck to move them)"], { "locked" }, 14, 0)
        lock:ClearAllPoints()
        lock:SetPoint("TOPLEFT", cbDebuffs, "BOTTOMLEFT", 0, -8)
    end
end

---------------------------------------------------------------------------
-- Spieler / Ziel: links Balken und Debuffs, rechts Portrait
---------------------------------------------------------------------------
local PREVIEW_H = 230   -- Höhe des Vorschaubereichs oben auf der Seite (scrollt nicht mit)
local BAR_PCT = { -50, 50 }   -- Abweichung der Balkengröße in Prozent (0 = normale Größe)

-- Vorschau fest oben auf der Seite, über dem Scrollbereich
local function BuildPreview(page, key)
    local stage = CreateFrame("Frame", nil, page)
    stage:SetPoint("TOPLEFT", 8, -36)
    stage:SetPoint("TOPRIGHT", -8, -36)
    stage:SetHeight(PREVIEW_H - 16)
    -- große Buff-/Debuff-Reihen nicht über die Einstellungen ragen lassen
    stage:SetClipsChildren(true)
    local bg = stage:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0, 0, 0, 0.35)
    local edge = stage:CreateTexture(nil, "BORDER")
    edge:SetPoint("BOTTOMLEFT"); edge:SetPoint("BOTTOMRIGHT"); edge:SetHeight(1)
    edge:SetColorTexture(0.85, 0.65, 0.29, 0.35)
    local cap = Label(stage, L["Preview (sample data)"], 8, -6, 10)

    local pv = ns:CreatePreview(key, stage)
    -- Kastenoberkante etwa im oberen Drittel, damit Buffs darüber Platz haben
    pv:SetPoint("TOP", stage, "TOP", 0, -78)
    stage:SetScript("OnShow", function() ns.Try(pv.ApplySettings, pv) end)
    refreshers[#refreshers + 1] = function() ns.Try(pv.ApplySettings, pv) end
end

local function BuildUnit(page, content, key)
    BuildPreview(page, key)
    -- Einstellungen im Scrollbereich unter der Vorschau
    local p = CreateFrame("Frame", nil, content)
    p:SetPoint("TOPLEFT", 0, 0)
    p:SetPoint("BOTTOMRIGHT")
    local LX, R = 16, 320

    -- linke Spalte
    Section(p, L["General"], LX, -4)
    local y = -28
    Slider(p, L["Scale"], { key, "scale" }, 0.5, 2.0, 0.05, LX, y)
    -- Hinweis auf die Spaltenbreite begrenzen, damit er nicht in die rechte Spalte läuft
    local hint = Label(p, L["Scale enlarges the whole frame. Bar sizes are added to it: 1.2 and -20% = 1.0."], LX, y - 38, 10)
    hint:SetWidth(R - LX - 24)
    hint:SetWordWrap(true)
    y = y - 38 - math.max(14, hint:GetStringHeight()) - 14

    -- Balkengröße als Abweichung in Prozent, je Balken; gekoppelt bleibt das Seitenverhältnis erhalten.
    -- Gerechnet wird mit dem Faktor (1 + Wert/100), gespeichert die Abweichung.
    local function Clamp(v) return math.max(BAR_PCT[1], math.min(BAR_PCT[2], math.floor(v + 0.5))) end
    -- Wirksame Größe eines Balkens = Skalierung + Prozent/100
    local function Factor(s, v) return (s.scale or 1) + v / 100 end
    local function FromFactor(s, f) return Clamp((f - (s.scale or 1)) * 100) end
    local function BarSize(title, prefix)
        local wKey, hKey, linkKey = prefix .. "Width", prefix .. "Height", prefix .. "Linked"
        local aspectKey = prefix .. "Aspect"
        local function Aspect(s)
            if not s[aspectKey] then s[aspectKey] = Factor(s, s[hKey]) / Factor(s, s[wKey]) end
            return s[aspectKey]
        end
        Label(p, title, LX, y, 12, { 1, 1, 1 })
        y = y - 20
        Slider(p, L["Width"], { key, wKey }, BAR_PCT[1], BAR_PCT[2], 1, LX, y, "%+d%%", function(v)
            local s = ns.profile[key]
            if s[linkKey] then s[hKey] = FromFactor(s, Factor(s, v) * Aspect(s)) end
            s[wKey] = v
        end)
        Slider(p, L["Height"], { key, hKey }, BAR_PCT[1], BAR_PCT[2], 1, LX, y - 46, "%+d%%", function(v)
            local s = ns.profile[key]
            if s[linkKey] then s[wKey] = FromFactor(s, Factor(s, v) / Aspect(s)) end
            s[hKey] = v
        end)
        local link = Checkbox(p, L["Keep proportions"], { key, linkKey }, LX - 2, y - 92)
        -- beim Koppeln das aktuelle Verhältnis merken, damit es beim Ziehen nicht wegdriftet
        link:HookScript("OnClick", function()
            local s = ns.profile[key]
            s[aspectKey] = Factor(s, s[hKey]) / Factor(s, s[wKey])
        end)
        y = y - 128
    end
    BarSize(L["Health bar"], "hp")
    BarSize(L["Power bar"], "pw")

    Checkbox(p, key == "player" and L["Show your debuffs"] or L["Show debuffs"], { key, "showDebuffs" }, LX - 2, y)
    y = y - 28
    if key ~= "player" then
        Checkbox(p, L["Show only own debuffs"], { key, "onlyOwnDebuffs" }, LX - 2, y)
        y = y - 28
    end
    Checkbox(p, L["Show PvP icon"], { key, "showPvP" }, LX - 2, y)
    y = y - 34
    OptionDropdown(p, L["Hide frame"], { key, "hideIn" }, {
        { "never", L["Never (default)"] },
        { "combat", L["In combat"] },
        { "nocombat", L["Out of combat"] },
        { "always", L["Always"] },
    }, LX, y)
    y = y - 54
    OptionDropdown(p, L["In group / raid"], { key, "groupMode" }, {
        { "normal", L["Normal rule (default)"] },
        { "show", L["Always show"] },
        { "hide", L["Never show"] },
    }, LX, y)
    y = y - 52
    Checkbox(p, L["Show on mouseover"], { key, "hideMouseover" }, LX - 2, y)
    y = y - 32
    Slider(p, L["Opacity when hidden"], { key, "hideAlpha" }, 0, 1, 0.05, LX, y, "%.2f")
    y = y - 50
    local visHint = Label(p, L["Hidden frames stay clickable while mouseover or opacity is used."], LX, y, 10)
    visHint:SetWidth(R - LX - 24)
    visHint:SetWordWrap(true)
    y = y - math.max(14, visHint:GetStringHeight()) - 10

    Section(p, L["Bars"], LX, y - 10)
    y = y - 36
    OptionDropdown(p, L["Color"], { key, "healthColor" }, {
        { "class", L["Class color (default)"] },
        { "health", L["By health"] },
        { "custom", L["Custom color"] },
    }, LX, y)
    local swatch = CreateFrame("Button", nil, p)
    swatch:SetSize(22, 22)
    swatch:SetPoint("TOPLEFT", LX + 230, y - 18)
    local swEdge = swatch:CreateTexture(nil, "BACKGROUND")
    swEdge:SetAllPoints(); swEdge:SetColorTexture(0, 0, 0, 1)
    local swTex = swatch:CreateTexture(nil, "ARTWORK")
    swTex:SetPoint("TOPLEFT", 2, -2); swTex:SetPoint("BOTTOMRIGHT", -2, 2)
    swatch:SetScript("OnClick", function()
        OpenColorPicker(ns.profile[key].customColor, function() ns:ApplyAll(); Refresh() end)
    end)
    refreshers[#refreshers + 1] = function()
        local c = ns.profile[key].customColor
        swTex:SetColorTexture(c.r, c.g, c.b, 1)
        swatch:SetShown(ns.profile[key].healthColor == "custom")
    end
    if key ~= "player" then
        Label(p, L["NPCs always use the reaction color."], LX, y - 46, 10)
    end

    y = y - 62
    OptionDropdown(p, L["Health bar text"], { key, "textMode" }, {
        { "both", L["Value + percent"] }, { "pct", L["Percent only"] },
        { "val", L["Value / maximum"] }, { "none", L["No text"] },
    }, LX, y)

    y = y - 54
    OptionDropdown(p, L["Power bar text"], { key, "pwTextMode" }, {
        { "both", L["Value + percent"] }, { "pct", L["Percent only"] },
        { "val", L["Value / maximum"] }, { "none", L["No text"] },
    }, LX, y)

    y = y - 54
    Dropdown(p, L["Texture"], LX, y, 220,
        function()
            -- Wert = Name, Anzeige = übersetzter Name bzw. Name ohne Pfad (nur der letzte Teil)
            local o = {}
            for _, t in ipairs(ns:GetBarTextures()) do
                o[#o + 1] = { t[1], t[3] or t[1]:match("([^\\/]+)$") or t[1] }
            end
            return o
        end,
        function() return ns.profile[key].barTexture end,
        function(v) ns.profile[key].barTexture = v; ns:ApplyAll() end)
    Checkbox(p, L["Shading (dark lower half)"], { key, "barShade" }, LX - 2, y - 50)
    Checkbox(p, L["Show incoming heals"], { key, "showHealPrediction" }, LX - 2, y - 76)
    if key == "player" and ns.HAS_FIVE_SECOND_RULE then
        Checkbox(p, L["Show 5-second rule and mana ticks"], { key, "showFiveSecondRule" }, LX - 2, y - 102)
        y = y - 26
    end

    -- Drachen-Ornament (linke Spalte unten)
    y = y - 118
    Section(p, L["Ornament (Blizzard dragon)"], LX, y)
    local ornOpts = {}
    if key ~= "player" then ornOpts[#ornOpts + 1] = { "auto", L["Automatic (by enemy)"] } end
    for _, o in ipairs({
        { "none", L["None"] }, { "elite", L["Elite (gold)"] },
        { "rareelite", L["Rare Elite (silver)"] }, { "worldboss", L["Boss"] },
    }) do ornOpts[#ornOpts + 1] = o end
    OptionDropdown(p, key == "player" and L["Style (looks only)"] or L["Display"], { key, "ornament" }, ornOpts, LX, y - 26)
    Label(p, L["The size follows the portrait size automatically."], LX, y - 76, 10)
    Slider(p, L["Offset X (+ = outward)"], { key, "ornX" }, -60, 60, 1, LX, y - 96, "%d")
    Slider(p, L["Offset Y (+ = upward)"], { key, "ornY" }, -60, 60, 1, LX, y - 144, "%d")

    -- Combo-Punkte (nur Ziel, linke Spalte unter dem Ornament)
    if key == "target" then
        y = y - 210
        Section(p, L["Combo points"], LX, y)
        Checkbox(p, L["Show combo points"], { key, "comboShow" }, LX - 2, y - 24)
        Checkbox(p, L["Show empty slots"], { key, "comboEmpty" }, LX - 2, y - 50)
        OptionDropdown(p, L["Style"], { key, "comboStyle" }, {
            { "dots", L["Dots"] }, { "diamonds", L["Diamonds"] }, { "squares", L["Squares"] },
            { "bar", L["Segmented bar"] }, { "number", L["Number"] },
        }, LX, y - 82)
        OptionDropdown(p, L["Position"], { key, "comboPos" }, {
            { "above", L["Above the frame (default)"] },
            { "below", L["Below the frame"] },
            { "side", L["Beside the frame (inside)"] },
        }, LX, y - 136)
        Slider(p, L["Size"], { key, "comboSize" }, 8, 32, 1, LX, y - 190, "%d px")
        Slider(p, L["Offset X (+ = right)"], { key, "comboX" }, -150, 150, 1, LX, y - 238, "%d")
        Slider(p, L["Offset Y (+ = upward)"], { key, "comboY" }, -100, 100, 1, LX, y - 286, "%d")
        local cHint = Label(p, L["Only for rogues and druids in cat form. Empty slots appear on attackable targets."], LX, y - 334, 10)
        cHint:SetWidth(R - LX - 24)
        cHint:SetWordWrap(true)
    end

    -- rechte Spalte
    Section(p, L["Portrait"], R, -4)
    Checkbox(p, L["Show portrait"], { key, "portrait" }, R - 2, -28)
    Checkbox(p, L["3D model (square)"], { key, "portrait3D" }, R - 2, -54)
    local shapes = {}
    for _, s in ipairs(ns.PORTRAIT_SHAPES) do shapes[#shapes + 1] = s end
    OptionDropdown(p, L["Shape"], { key, "portraitShape" }, shapes, R, -86)
    Slider(p, L["Size"], { key, "portraitSize" }, 40, 110, 1, R, -140, "%d px")
    Slider(p, L["Offset X (+ = outward)"], { key, "portraitX" }, -40, 40, 1, R, -188, "%d")
    Slider(p, L["Offset Y (+ = upward)"], { key, "portraitY" }, -40, 40, 1, R, -236, "%d")

    -- Buffs (rechte Spalte unter dem Portrait)
    Section(p, L["Buffs"], R, -284)
    Checkbox(p, L["Show buffs"], { key, "showBuffs" }, R - 2, -308)
    OptionDropdown(p, L["Position"], { key, "buffPos" }, {
        { "top", L["Above the frame (default)"] },
        { "bottom", L["Below the debuffs"] },
        { "side", L["Beside the frame (inside)"] },
    }, R, -338)
    OptionDropdown(p, L["Filter"], { key, "buffFilter" }, {
        { "all", L["All"] },
        { "own", L["Own only"] },
        { "short", L["Short only (under 1 minute)"] },
        { "steal", L["Dispellable / stealable only"] },
    }, R, -390)
    Slider(p, L["Icon size"], { key, "buffSize" }, 16, 32, 1, R, -444, "%d px")
    Slider(p, L["Maximum count"], { key, "buffMax" }, 4, 24, 1, R, -490, "%d")

    -- Schrift (rechte Spalte unter den Buffs)
    Section(p, L["Font"], R, -546)
    Dropdown(p, L["Font"], R, -572, 220,
        function()
            local o = {}
            for _, t in ipairs(ns:GetFonts()) do o[#o + 1] = { t[1], t[3] or t[1] } end
            return o
        end,
        function() return ns.profile[key].font end,
        function(v) ns.profile[key].font = v; ns:ApplyAll() end)
    OptionDropdown(p, L["Outline"], { key, "fontOutline" }, {
        { "", L["None (shadow only)"] },
        { "OUTLINE", L["Thin"] },
        { "THICKOUTLINE", L["Thick"] },
    }, R, -624)

    -- Level
    local ry = -684
    Section(p, L["Level"], R, ry)
    OptionDropdown(p, L["Display"], { key, "levelPos" }, {
        { "badge", L["On the portrait (default)"] },
        { "line", L["In the info line"] },
        { "none", L["Hidden"] },
    }, R, ry - 26)
    Label(p, L["Without a portrait the level is shown in the info line."], R, ry - 76, 10)
    Slider(p, L["Badge offset X (+ = outward)"], { key, "levelX" }, -60, 60, 1, R, ry - 96, "%d")
    Slider(p, L["Badge offset Y (+ = upward)"], { key, "levelY" }, -60, 60, 1, R, ry - 144, "%d")

    -- Infozeile mit Klasse usw.
    ry = ry - 200
    Section(p, L["Info line"], R, ry)
    ry = ry - 24
    Checkbox(p, L["Show info line"], { key, "showInfo" }, R - 2, ry)
    ry = ry - 26
    Checkbox(p, L["Show class / creature type"], { key, "infoClass" }, R - 2, ry)
    ry = ry - 26
    -- Elite/Rar gibt es nur bei NPCs: beim Spieler sinnlos
    if key ~= "player" then
        Checkbox(p, L["Show Elite / Rare"], { key, "infoClassif" }, R - 2, ry)
        ry = ry - 26
    end
    Checkbox(p, key == "player" and L["Show combat status"] or L["Show reaction (hostile, friendly)"],
        { key, "infoRight" }, R - 2, ry)
    ry = ry - 32
    OptionDropdown(p, L["Position"], { key, "infoPos" }, {
        { "below", L["Below the frame (default)"] },
        { "above", L["Above the frame"] },
    }, R, ry)
    Slider(p, L["Offset X (+ = right)"], { key, "infoX" }, -100, 100, 1, R, ry - 54, "%d")
    Slider(p, L["Offset Y (+ = upward)"], { key, "infoY" }, -40, 40, 1, R, ry - 102, "%d")
    Slider(p, L["Text size"], { key, "infoSize" }, 8, 18, 1, R, ry - 150, "%d px")
end

---------------------------------------------------------------------------
-- Zauberleiste des Ziels
---------------------------------------------------------------------------
-- Farbfeld mit Beschriftung; öffnet den Farbwähler
local function ColorRow(parent, text, path, x, y)
    local sw = CreateFrame("Button", nil, parent)
    sw:SetSize(22, 22)
    sw:SetPoint("TOPLEFT", x, y)
    local e = sw:CreateTexture(nil, "BACKGROUND")
    e:SetAllPoints(); e:SetColorTexture(0, 0, 0, 1)
    local t = sw:CreateTexture(nil, "ARTWORK")
    t:SetPoint("TOPLEFT", 2, -2); t:SetPoint("BOTTOMRIGHT", -2, 2)
    local fs = sw:CreateFontString(nil, "OVERLAY")
    ns.SetFont(fs, 12, "")
    fs:SetPoint("LEFT", sw, "RIGHT", 8, 0)
    fs:SetText(text)
    sw:SetScript("OnClick", function()
        OpenColorPicker(Get(path), function() ns:ApplyAll(); Refresh() end)
    end)
    refreshers[#refreshers + 1] = function()
        local c = Get(path)
        t:SetColorTexture(c.r, c.g, c.b, 1)
    end
    return sw
end

local CAST_SHOW = {
    player = "Show player cast bar",
    target = "Show target cast bar",
    targettarget = "Show target of target cast bar",
    focus = "Show focus cast bar",
}

-- hostKey: Frame, zu dem die Leiste gehört (player | target | targettarget | focus)
local function BuildCastBar(page, content, hostKey)
    BuildPreview(page, hostKey)
    local p = CreateFrame("Frame", nil, content)
    p:SetPoint("TOPLEFT", 0, 0)
    p:SetPoint("BOTTOMRIGHT")
    local LX, R, K = 16, 320, ns.CAST_KEYS[hostKey]

    -- linke Spalte: Lage und Größe
    Section(p, L["General"], LX, -4)
    Checkbox(p, L[CAST_SHOW[hostKey]], { K, "enabled" }, LX - 2, -28)
    OptionDropdown(p, L["Position"], { K, "anchor" }, {
        { "below", L["Below the frame (default)"] },
        { "above", L["Above the frame"] },
        { "free",  L["Free (move in Edit Mode)"] },
    }, LX, -60)
    local hint = Label(p, L["Drag the bar in Edit Mode to place it freely. Attached, the frame makes room for it."], LX, -110, 10)
    hint:SetWidth(R - LX - 24)
    hint:SetWordWrap(true)

    Checkbox(p, L["Same width as the frame"], { K, "matchWidth" }, LX - 2, -150)
    Slider(p, L["Width"], { K, "width" }, 80, 500, 5, LX, -182, "%d px")
    Slider(p, L["Height"], { K, "height" }, 8, 40, 1, LX, -228, "%d px")
    Slider(p, L["Scale (free only)"], { K, "scale" }, 0.5, 2.0, 0.05, LX, -274)
    Slider(p, L["Offset X (+ = right)"], { K, "offX" }, -150, 150, 1, LX, -320, "%d")
    Slider(p, L["Offset Y (+ = upward)"], { K, "offY" }, -100, 100, 1, LX, -366, "%d")
    local hint2 = Label(p, L["Offsets apply while the bar is attached. Width applies when it is free or not matched."], LX, -412, 10)
    hint2:SetWidth(R - LX - 24)
    hint2:SetWordWrap(true)
    if hostKey == "player" then
        Checkbox(p, L["Hide Blizzard's cast bar"], { K, "hideBlizzard" }, LX - 2, -450)
        Label(p, L["Showing it again only takes effect after /reload."], LX + 30, -474, 10)
    elseif hostKey == "targettarget" then
        local h = Label(p, L["The game sends no cast events for the target of target: the bar checks a few times per second."], LX, -450, 10)
        h:SetWidth(R - LX - 24)
        h:SetWordWrap(true)
    end

    -- rechte Spalte: Anzeige und Farben
    Section(p, L["Display"], R, -4)
    Checkbox(p, L["Show spell icon"], { K, "showIcon" }, R - 2, -28)
    OptionDropdown(p, L["Icon side"], { K, "iconSide" }, {
        { "left", L["Left"] }, { "right", L["Right"] },
    }, R, -60)
    Checkbox(p, L["Show spell name"], { K, "showName" }, R - 2, -110)
    OptionDropdown(p, L["Time"], { K, "timeMode" }, {
        { "remain", L["Remaining (1.2)"] },
        { "both", L["Remaining / total (1.2 / 2.5)"] },
        { "none", L["No time"] },
    }, R, -142)
    Slider(p, L["Text size"], { K, "fontSize" }, 8, 20, 1, R, -196, "%d px")
    Dropdown(p, L["Texture"], R, -242, 220,
        function()
            local o = {}
            for _, t in ipairs(ns:GetBarTextures()) do
                o[#o + 1] = { t[1], t[3] or t[1]:match("([^\\/]+)$") or t[1] }
            end
            return o
        end,
        function() return ns.profile[K].barTexture end,
        function(v) ns.profile[K].barTexture = v; ns:ApplyAll() end)
    Checkbox(p, L["Shading (dark lower half)"], { K, "barShade" }, R - 2, -292)

    Section(p, L["Colors"], R, -336)
    ColorRow(p, L["Cast"], { K, "castColor" }, R, -362)
    ColorRow(p, L["Channeled"], { K, "channelColor" }, R, -390)
    ColorRow(p, L["Not interruptible"], { K, "shieldColor" }, R, -418)
    Checkbox(p, L["Color uninterruptible casts"], { K, "showShield" }, R - 2, -446)
    local hint3 = Label(p, L["The font follows the frame. Interrupted casts briefly turn red."], R, -478, 10)
    hint3:SetWidth(260)
    hint3:SetWordWrap(true)
end

---------------------------------------------------------------------------
-- Profile
---------------------------------------------------------------------------
local function BuildProfiles(p)
    Label(p, L["Character"], 16, -6)
    local charLbl = Label(p, "", 16, -22, 12, { 1, 1, 1 })
    refreshers[#refreshers + 1] = function() charLbl:SetText(ns.charKey) end

    -- Das Standardprofil heißt intern immer "Standard", angezeigt wird es übersetzt
    local function ProfileLabel(n) return (n == "Standard") and L["Default"] or n end
    local function AllProfiles()
        local o = {}
        for _, n in ipairs(ns:GetProfileNames()) do o[#o + 1] = { n, ProfileLabel(n) } end
        return o
    end
    Dropdown(p, L["Active profile"], 16, -46, 220, AllProfiles,
        function() return ns:GetProfileName() end,
        function(v) ns:SetProfile(v) end)

    Label(p, L["New profile"], 16, -100)
    local eb = CreateFrame("EditBox", nil, p, "InputBoxTemplate")
    eb:SetSize(150, 20)
    eb:SetPoint("TOPLEFT", 22, -116)
    eb:SetAutoFocus(false)
    eb:SetMaxLetters(32)
    local newBtn = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
    newBtn:SetSize(80, 22)
    newBtn:SetPoint("LEFT", eb, "RIGHT", 8, 0)
    newBtn:SetText(L["Create"])
    local function CreateNew()
        if ns:NewProfile(eb:GetText()) then
            eb:SetText(""); eb:ClearFocus(); Refresh()
        else
            print("|cffd8a64aForeverUnitFrames:|r " .. L["Name missing or already taken."])
        end
    end
    newBtn:SetScript("OnClick", CreateNew)
    eb:SetScript("OnEnterPressed", CreateNew)
    eb:SetScript("OnEscapePressed", eb.ClearFocus)

    local copySource
    local function OtherProfiles()
        local o = {}
        for _, n in ipairs(ns:GetProfileNames()) do
            if n ~= ns:GetProfileName() then o[#o + 1] = { n, ProfileLabel(n) } end
        end
        return o
    end
    Dropdown(p, L["Copy settings from"], 16, -150, 220, OtherProfiles,
        function()
            if copySource == ns:GetProfileName() or (copySource and not ns.db.profiles[copySource]) then
                copySource = nil
            end
            return copySource
        end,
        function(v) copySource = v end)
    ConfirmButton(p, L["Copy"], 120, 248, -166, function()
        if copySource then ns:CopyProfileFrom(copySource) end
    end)

    ConfirmButton(p, L["Reset profile"], 170, 16, -214, function() ns:ResetProfile() end)
    local del = ConfirmButton(p, L["Delete profile"], 150, 192, -214, function() ns:DeleteProfile() end)
    refreshers[#refreshers + 1] = function() del:SetEnabled(ns:GetProfileName() ~= "Standard") end
    Label(p, L["Position, size and colors belong to the profile.\nEach character remembers its own profile."], 16, -248, 10)
end

---------------------------------------------------------------------------
function ns:CreateOptions()
    local main = CreateFrame("Frame")
    main:Hide()
    main:SetScript("OnShow", Refresh)
    BuildMain(MakeScroll(main, 0, 820))
    local player, playerC = NewPage(L["Player"], 1510, -36 - PREVIEW_H)
    BuildUnit(player, playerC, "player")
    local target, targetC = NewPage(L["Target"], 1670, -36 - PREVIEW_H)
    BuildUnit(target, targetC, "target")
    local tot, totC = NewPage(L["Target of Target"], 1510, -36 - PREVIEW_H)
    BuildUnit(tot, totC, "targettarget")
    local focus, focusC = NewPage(L["Focus"], 1510, -36 - PREVIEW_H)
    BuildUnit(focus, focusC, "focus")
    local pcast, pcastC = NewPage(L["Player cast bar"], 560, -36 - PREVIEW_H)
    BuildCastBar(pcast, pcastC, "player")
    local cast, castC = NewPage(L["Target cast bar"], 560, -36 - PREVIEW_H)
    BuildCastBar(cast, castC, "target")
    local tcast, tcastC = NewPage(L["Target of Target cast bar"], 560, -36 - PREVIEW_H)
    BuildCastBar(tcast, tcastC, "targettarget")
    local fcast, fcastC = NewPage(L["Focus cast bar"], 560, -36 - PREVIEW_H)
    BuildCastBar(fcast, fcastC, "focus")
    local prof, profC = NewPage(L["Profiles"])
    BuildProfiles(profC)

    if Settings and Settings.RegisterCanvasLayoutCategory then
        local cat = Settings.RegisterCanvasLayoutCategory(main, "ForeverUnitFrames")
        Settings.RegisterCanvasLayoutSubcategory(cat, player, L["Player"])
        Settings.RegisterCanvasLayoutSubcategory(cat, target, L["Target"])
        Settings.RegisterCanvasLayoutSubcategory(cat, tot, L["Target of Target"])
        Settings.RegisterCanvasLayoutSubcategory(cat, focus, L["Focus"])
        Settings.RegisterCanvasLayoutSubcategory(cat, pcast, L["Player cast bar"])
        Settings.RegisterCanvasLayoutSubcategory(cat, cast, L["Target cast bar"])
        Settings.RegisterCanvasLayoutSubcategory(cat, tcast, L["Target of Target cast bar"])
        Settings.RegisterCanvasLayoutSubcategory(cat, fcast, L["Focus cast bar"])
        Settings.RegisterCanvasLayoutSubcategory(cat, prof, L["Profiles"])
        Settings.RegisterAddOnCategory(cat)
        ns.settingsCategory = cat
    elseif InterfaceOptions_AddCategory then
        main.name = "ForeverUnitFrames"
        player.name, player.parent = L["Player"], "ForeverUnitFrames"
        target.name, target.parent = L["Target"], "ForeverUnitFrames"
        tot.name, tot.parent = L["Target of Target"], "ForeverUnitFrames"
        focus.name, focus.parent = L["Focus"], "ForeverUnitFrames"
        pcast.name, pcast.parent = L["Player cast bar"], "ForeverUnitFrames"
        cast.name, cast.parent = L["Target cast bar"], "ForeverUnitFrames"
        tcast.name, tcast.parent = L["Target of Target cast bar"], "ForeverUnitFrames"
        fcast.name, fcast.parent = L["Focus cast bar"], "ForeverUnitFrames"
        prof.name, prof.parent = L["Profiles"], "ForeverUnitFrames"
        for _, pg in ipairs({ main, player, target, tot, focus, pcast, cast, tcast, fcast, prof }) do InterfaceOptions_AddCategory(pg) end
        ns.legacyPanel = main
    end
end

-- /ff öffnet die Einstellungen
function ns:ToggleOptions()
    if ns.settingsCategory and Settings.OpenToCategory then
        local cat = ns.settingsCategory
        Settings.OpenToCategory(cat.GetID and cat:GetID() or cat.ID)
    elseif ns.legacyPanel and InterfaceOptionsFrame_OpenToCategory then
        InterfaceOptionsFrame_OpenToCategory(ns.legacyPanel)
        InterfaceOptionsFrame_OpenToCategory(ns.legacyPanel)
    end
end
