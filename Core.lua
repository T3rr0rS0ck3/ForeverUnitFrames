-- ForeverUnitFrames: Kern (Datenbank, Profile, Events, Slash-Befehl)
local ADDON, ns = ...
local L = ns.L

ns.frames = {}

---------------------------------------------------------------------------
-- Schrift mit Fallback für alle Schriftsysteme
-- SetFont(Datei) kennt nur die eine Schriftdatei: Namen in Kyrillisch,
-- Koreanisch oder Chinesisch würden als Kästchen erscheinen. Eine Font-Familie
-- wählt je nach Zeichen automatisch die passende Datei (wie Blizzards Frames).
---------------------------------------------------------------------------
local ALPHABETS = { "roman", "korean", "simplifiedchinese", "traditionalchinese", "russian" }
local FALLBACK_FILES = {
    roman              = STANDARD_TEXT_FONT,
    korean             = "Fonts\\2002.TTF",
    simplifiedchinese  = "Fonts\\ARKai_T.ttf",
    traditionalchinese = "Fonts\\blei00d.TTF",
    russian            = "Fonts\\FRIZQT___CYR.TTF",
}
local fontCache = {}

local function AlphabetFile(alphabet)
    local base = GameFontNormal
    if base and base.GetFontObjectForAlphabet then
        local obj = base:GetFontObjectForAlphabet(alphabet)
        local file = obj and obj:GetFont()
        if file then return file end
    end
    return FALLBACK_FILES[alphabet]
end

-- file (optional): eigene Schrift für lateinische Zeichen; die anderen Schriftsysteme
-- behalten ihre Blizzard-Schrift, damit z. B. kyrillische Namen lesbar bleiben
local fontCount = 0
local function FontFamily(size, flags, file)
    if not CreateFontFamily then return nil end
    local key = (file or "") .. "|" .. size .. "|" .. flags
    if fontCache[key] == nil then
        local members = {}
        for i, alphabet in ipairs(ALPHABETS) do
            local f = (alphabet == "roman" and file) or AlphabetFile(alphabet)
            members[i] = { alphabet = alphabet, file = f, height = size, flags = flags }
        end
        fontCount = fontCount + 1
        local name = ADDON .. "Font" .. fontCount
        local ok, font = pcall(CreateFontFamily, name, members)
        fontCache[key] = ok and font or false
    end
    return fontCache[key] or nil
end

-- Ersatz für fs:SetFont(STANDARD_TEXT_FONT, size, flags); Schatten bleibt erhalten.
-- file (optional): Schriftdatei statt der Standardschrift
function ns.SetFont(fs, size, flags, file)
    flags = flags or ""
    local font = FontFamily(size, flags, file)
    if not font then
        fs:SetFont(file or STANDARD_TEXT_FONT, size, flags)
        return
    end
    local sr, sg, sb, sa = fs:GetShadowColor()
    local sx, sy = fs:GetShadowOffset()
    fs:SetFontObject(font)
    if sx and sy then fs:SetShadowOffset(sx, sy) end
    if sr then fs:SetShadowColor(sr, sg, sb, sa) end
end

---------------------------------------------------------------------------
-- Standardwerte eines Profils
---------------------------------------------------------------------------
-- Optik-Einstellungen, die Spieler und Ziel jeweils einzeln haben
local function UnitDefaults(x, ornament)
    return {
        scale = 1.0,
        -- Balkengröße in Prozent relativ zur Skalierung: 0 = normal, -30 = 30 % kleiner, +20 = 20 % größer
        hpWidth = 0, hpHeight = 0, hpLinked = true,   -- Lebensbalken
        pwWidth = 0, pwHeight = 0, pwLinked = true,   -- Ressourcenbalken
        healthColor = "class",               -- class | health | custom
        customColor = { r = 0.25, g = 0.70, b = 0.35 },
        textMode = "both",                   -- both | pct | val | none
        pwTextMode = "none",                 -- Text im Ressourcenbalken, gleiche Werte
        barTexture = "Flach",
        barShade = true,                     -- dunkle untere Hälfte für etwas Tiefe
        showHealPrediction = true,           -- eingehende Heilung als heller Balken hinter dem Leben
        showFiveSecondRule = true,           -- nur Spieler (Classic): Funke für 5-Sekunden-Regel und Mana-Ticks
        portrait = false, portraitShape = "round",
        portrait3D = false,                          -- animiertes 3D-Modell statt Bild (immer eckig)
        portraitSize = 70, portraitX = 0, portraitY = 0,
        showDebuffs = true, onlyOwnDebuffs = false,
        showPvP = true,                              -- PvP-Symbol bei PvP-Markierung
        hideIn = "never",                            -- ausblenden: never | combat | nocombat | always
        groupMode = "normal",                        -- in Gruppe/Schlachtzug: normal | show | hide
        hideMouseover = false,                       -- ausgeblendet: bei Mouseover wieder zeigen
        hideAlpha = 0,                               -- Deckkraft im ausgeblendeten Zustand (0 = unsichtbar)
        showBuffs = true, buffPos = "top",          -- top | bottom | side
        buffFilter = "all",                          -- all | own | short | steal
        buffSize = 22, buffMax = 12, buffSteal = true,
        ornament = ornament,                         -- none | auto | elite | rare | rareelite | worldboss
        ornX = 0, ornY = 0,                          -- Versatz, wächst mit der Portraitgröße mit
        font = "Standard", fontOutline = "",         -- Schrift der Frame-Texte; "" | OUTLINE | THICKOUTLINE
        -- Zeile mit Level, Klasse usw.
        showInfo = true,
        levelPos = "badge",                          -- badge (am Portrait, sonst in der Zeile) | line | none
        levelX = 0, levelY = 0,                      -- Versatz der Level-Plakette am Portrait
        infoClassif = true, infoClass = true,        -- Elite/Rar, Klasse bzw. Kreaturtyp
        infoRight = true,                            -- rechts: Reaktion (Ziel) bzw. Kampf (Spieler)
        infoPos = "below",                           -- below | above
        infoX = 0, infoY = 0, infoSize = 11,
        point = "CENTER", x = x, y = -180,
    }
end

-- Zauberleiste eines Frames
local function CastDefaults(x, y)
    return {
        enabled = true,
        anchor = "below",                    -- below | above (am Frame) | free
        matchWidth = true,                   -- angehängt: so breit wie der Frame
        width = 240, height = 16,
        scale = 1.0,                         -- nur frei stehend; angehängt wie der Frame
        offX = 0, offY = 0,                  -- Versatz, wenn angehängt
        point = "CENTER", x = x, y = y,      -- Lage, wenn frei stehend
        showIcon = true, iconSide = "left",  -- left | right
        showName = true,
        timeMode = "remain",                 -- remain | both | none
        fontSize = 11,
        barTexture = "Flach", barShade = true,
        showShield = true,                   -- nicht unterbrechbare Zauber eigens färben
        castColor    = { r = 1.00, g = 0.70, b = 0.00 },
        channelColor = { r = 0.30, g = 0.65, b = 1.00 },
        shieldColor  = { r = 0.55, g = 0.55, b = 0.60 },
    }
end

ns.defaults = {
    hideBlizzard = true,
    shiftFocus   = true,    -- Shift + Linksklick auf einen Frame setzt den Fokus
    hideBlizzBuffs   = false,   -- Blizzards Buffleiste oben rechts
    hideBlizzDebuffs = false,   -- Blizzards Debuffleiste oben rechts
    locked       = true,    -- nur ohne Blizzard-Bearbeitungsmodus genutzt
    player = UnitDefaults(-280, "none"),
    target = (function()
        local t = UnitDefaults(280, "auto")
        -- Combo-Punkte gibt es nur am Ziel
        t.comboShow = true
        t.comboEmpty = true                  -- leere Plätze zeigen (Schurke/Druide in Katzengestalt)
        t.comboStyle = "dots"                -- dots | diamonds | squares | bar | number
        t.comboPos = "above"                 -- above | below | side
        t.comboSize = 14
        t.comboX, t.comboY = 0, 0
        return t
    end)(),
    -- Ziel des Ziels: dieselben Einstellungen wie das Ziel. Skalierung 1 ist bei ihm schon
    -- kleiner (Grundgröße in Frames.lua). Position in Frame-Einheiten, also durch die
    -- Grundgröße geteilt: ≈ 560 / -180 auf dem Bildschirm
    targettarget = (function()
        local t = UnitDefaults(800, "auto")
        t.y = -257
        t.portrait = true
        return t
    end)(),
    -- Fokus: wie das Ziel, etwas kleiner (Grundgröße in Frames.lua), über dem Ziel.
    -- Position in Frame-Einheiten: ≈ 280 / 70 auf dem Bildschirm
    focus = (function()
        local t = UnitDefaults(330, "auto")
        t.y = 80
        return t
    end)(),
    -- Zauberleisten (CastBar.lua): Spieler, Ziel, Ziel des Ziels, Fokus
    playercast = (function()
        local c = CastDefaults(-280, -300)
        c.hideBlizzard = true                -- Blizzards eigene Zauberleiste ausblenden
        return c
    end)(),
    targetcast = CastDefaults(280, -300),
    totcast = (function()
        local c = CastDefaults(560, -320)
        c.enabled = false
        return c
    end)(),
    focuscast = CastDefaults(280, 20),
}

-- Ältere Profile hatten Farbe/Text/Textur für beide Frames gemeinsam: auf beide verteilen
local MOVED_KEYS = { "healthColor", "customColor", "textMode", "barTexture", "barShade" }
local function Migrate(p)
    for _, k in ipairs(MOVED_KEYS) do
        if p[k] ~= nil then
            for _, unit in ipairs({ "player", "target" }) do
                p[unit] = p[unit] or {}
                if p[unit][k] == nil then
                    p[unit][k] = (type(p[k]) == "table") and ns.CopyTable(p[k]) or p[k]
                end
            end
            p[k] = nil
        end
    end
end

local function CopyTable(src)
    local t = {}
    for k, v in pairs(src) do
        t[k] = (type(v) == "table") and CopyTable(v) or v
    end
    return t
end
ns.CopyTable = CopyTable

-- Fehlende Schlüssel aus den Standardwerten ergänzen (für neue Optionen in späteren Versionen)
local function FillDefaults(dst, src)
    for k, v in pairs(src) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then dst[k] = {} end
            FillDefaults(dst[k], v)
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
end

---------------------------------------------------------------------------
-- Profile
---------------------------------------------------------------------------
local function CharKey()
    return UnitName("player") .. " - " .. GetRealmName()
end

function ns:InitDB()
    ForeverUnitFramesDB = ForeverUnitFramesDB or {}
    local db = ForeverUnitFramesDB
    db.profiles = db.profiles or {}
    db.chars = db.chars or {}
    if not db.profiles["Standard"] then
        db.profiles["Standard"] = CopyTable(ns.defaults)
    end
    for _, p in pairs(db.profiles) do
        Migrate(p)
        FillDefaults(p, ns.defaults)
    end

    local key = CharKey()
    if not db.chars[key] or not db.profiles[db.chars[key]] then
        db.chars[key] = "Standard"
    end
    ns.db = db
    ns.charKey = key
    ns.profile = db.profiles[db.chars[key]]
end

function ns:GetProfileName()
    return ns.db.chars[ns.charKey]
end

function ns:GetProfileNames()
    local names = {}
    for name in pairs(ns.db.profiles) do names[#names + 1] = name end
    table.sort(names, function(a, b)
        if a == "Standard" then return true elseif b == "Standard" then return false end
        return a < b
    end)
    return names
end

function ns:SetProfile(name)
    if not ns.db.profiles[name] then return end
    ns.db.chars[ns.charKey] = name
    ns.profile = ns.db.profiles[name]
    ns:ApplyAll()
end

function ns:NewProfile(name)
    name = name and strtrim(name) or ""
    if name == "" or ns.db.profiles[name] then return false end
    ns.db.profiles[name] = CopyTable(ns.defaults)
    ns:SetProfile(name)
    return true
end

function ns:CopyProfileFrom(source)
    local src = ns.db.profiles[source]
    if not src or src == ns.profile then return end
    local name = ns:GetProfileName()
    ns.db.profiles[name] = CopyTable(src)
    ns:SetProfile(name)
end

function ns:ResetProfile()
    local name = ns:GetProfileName()
    ns.db.profiles[name] = CopyTable(ns.defaults)
    ns:SetProfile(name)
end

function ns:DeleteProfile()
    local name = ns:GetProfileName()
    if name == "Standard" then return end
    ns.db.profiles[name] = nil
    -- Alle Charaktere, die dieses Profil nutzten, fallen auf Standard zurück
    for char, prof in pairs(ns.db.chars) do
        if prof == name then ns.db.chars[char] = "Standard" end
    end
    ns:SetProfile("Standard")
end

---------------------------------------------------------------------------
-- Änderungen, die im Kampf gesperrt sind, bis nach dem Kampf aufschieben
---------------------------------------------------------------------------
local pendingApply = false

-- Funktion aufrufen; Fehler melden statt abzubrechen
local reported = {}
function ns.Try(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok and not reported[err] then
        reported[err] = true
        geterrorhandler()(err)
    end
    return ok
end

function ns:ApplyAll()
    -- Vorschau in den Einstellungen ist kein geschützter Frame: geht immer, auch im Kampf
    for _, pv in pairs(ns.previews or {}) do
        if pv:IsVisible() then ns.Try(pv.ApplySettings, pv) end
    end
    if InCombatLockdown() then
        if not pendingApply then
            pendingApply = true
            print("|cffd8a64aForeverUnitFrames:|r " .. L["Change will be applied after combat."])
        end
        -- Farben und Texte gehen auch im Kampf
        for _, f in pairs(ns.frames) do ns.Try(f.UpdateAll, f) end
        return
    end
    pendingApply = false
    ns.Try(ns.HideBlizzardFrames, ns)
    ns.Try(ns.HideBlizzardCastBar, ns)
    ns.Try(ns.UpdateBlizzardAuras, ns)
    for _, f in pairs(ns.frames) do ns.Try(f.ApplySettings, f) end
end

---------------------------------------------------------------------------
-- Blizzard-Frames ausblenden
---------------------------------------------------------------------------
local hiddenParent = CreateFrame("Frame")
hiddenParent:Hide()
local blizzHidden = false

function ns:HideBlizzardFrames()
    if blizzHidden or not ns.profile.hideBlizzard then return end
    -- FocusFrame gibt es nicht in jedem Client
    for _, frame in ipairs({ PlayerFrame, TargetFrame, FocusFrame or false }) do
        if frame then
            frame:UnregisterAllEvents()
            frame:Hide()
            frame:SetParent(hiddenParent)
        end
    end
    blizzHidden = true
end

-- Blizzards Zauberleiste des Spielers, wenn die eigene sie ersetzt.
-- Wieder einblenden erst nach /reload (wie bei den Frames).
local castHidden = false
function ns:HideBlizzardCastBar()
    local s = ns.profile.playercast
    if castHidden or not (s and s.enabled and s.hideBlizzard) then return end
    local bar = PlayerCastingBarFrame or CastingBarFrame
    if not bar then return end
    bar:UnregisterAllEvents()
    bar:Hide()
    bar:HookScript("OnShow", function(self) self:Hide() end)
    castHidden = true
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == ADDON then
        ns:InitDB()
    elseif event == "PLAYER_LOGIN" then
        -- Jeder Schritt einzeln abgesichert: ein Fehler soll nicht alles Weitere blockieren
        ns.Try(ns.CreateOptions, ns)
        ns.Try(ns.CreateFrames, ns)
        ns.Try(ns.ApplyAll, ns)
    elseif event == "PLAYER_REGEN_ENABLED" then
        if pendingApply then ns:ApplyAll() end
    end
end)

---------------------------------------------------------------------------
-- Bearbeitungsmodus von Blizzard: solange er offen ist, lassen sich die Frames ziehen
---------------------------------------------------------------------------
ns.editMode = false
ns.hasEditMode = (EventRegistry ~= nil and EditModeManagerFrame ~= nil)

function ns:IsUnlocked()
    if ns.hasEditMode then return ns.editMode end
    return not ns.profile.locked
end

local function SetEditMode(on)
    ns.editMode = on
    if InCombatLockdown() then return end
    for _, f in pairs(ns.frames) do ns.Try(f.ApplySettings, f) end
end

if ns.hasEditMode then
    EventRegistry:RegisterCallback("EditMode.Enter", function() SetEditMode(true) end, ns)
    EventRegistry:RegisterCallback("EditMode.Exit", function() SetEditMode(false) end, ns)
end

---------------------------------------------------------------------------
-- Slash-Befehl
---------------------------------------------------------------------------
SLASH_FOREVERFRAMES1 = "/ff"
SLASH_FOREVERFRAMES2 = "/foreverframes"
SlashCmdList.FOREVERFRAMES = function(msg)
    msg = strlower(strtrim(msg or ""))
    if (msg == "unlock" or msg == "lock") and ns.hasEditMode then
        if not InCombatLockdown() then ShowUIPanel(EditModeManagerFrame) end
    elseif msg == "unlock" or msg == "lock" then
        if InCombatLockdown() then
            print("|cffd8a64aForeverUnitFrames:|r " .. L["Not possible in combat."])
            return
        end
        ns.profile.locked = (msg == "lock")
        ns:ApplyAll()
        print("|cffd8a64aForeverUnitFrames:|r " .. (ns.profile.locked and L["Frames locked."] or L["Frames unlocked. Drag them with the mouse, then /ff lock."]))
    elseif msg == "auras" then
        ns:DebugAuras()

    else
        ns:ToggleOptions()
    end
end
