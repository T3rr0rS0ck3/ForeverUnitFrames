-- ForeverUnitFrames: Zauberleisten für Spieler, Ziel und Ziel des Ziels
-- Jede hängt unter bzw. über ihrem Frame (der Frame macht dann Platz) oder steht frei
-- und lässt sich im Bearbeitungsmodus verschieben. Kein geschützter Frame: Zeigen,
-- Füllen und Ausblenden gehen auch im Kampf.
local _, ns = ...
local L = ns.L

local FLAT      = "Interface\\Buttons\\WHITE8X8"
local SPARK     = "Interface\\CastingBar\\UI-CastingBar-Spark"
local GAP       = 4      -- Abstand zum Ziel-Frame, wenn angehängt
local HOLD_TIME = 0.7    -- "Unterbrochen" so lange stehen lassen
local FADE_TIME = 0.35
local FAIL_COLOR = { 0.85, 0.20, 0.18 }
local SAMPLE_ICON = "Interface\\Icons\\Spell_Fire_Flamebolt"
local SAMPLE_TIME = 2.5

local IsSecret = issecretvalue or function() return false end
local function Clean(v)
    if IsSecret(v) then return nil end
    return v
end
local function SafeCall(fn, ...)
    if not fn then return nil end
    local ok, r = pcall(fn, ...)
    if ok then return r end
end

-- Frame → Schlüssel seiner Zauberleiste im Profil, globaler Name, Titel im Bearbeitungsmodus
ns.CAST_KEYS = { player = "playercast", target = "targetcast", targettarget = "totcast", focus = "focuscast" }
local CAST_INFO = {
    player       = { name = "ForeverUnitFramesPlayerCastBar",       title = "Player cast bar" },
    target       = { name = "ForeverUnitFramesTargetCastBar",       title = "Target cast bar" },
    targettarget = { name = "ForeverUnitFramesTargetTargetCastBar", title = "Target of Target cast bar" },
    focus        = { name = "ForeverUnitFramesFocusCastBar",        title = "Focus cast bar" },
}

-- Platz, den die angehängte Leiste am Frame braucht: Lage und Höhe in dessen Einheiten
function ns:CastBarSlot(hostKey)
    local s = ns.profile[ns.CAST_KEYS[hostKey] or ""]
    if not s or not s.enabled or s.anchor == "free" then return nil, 0 end
    return s.anchor, (s.height or 16) + GAP + 2
end

local CB = {}

---------------------------------------------------------------------------
-- Aussehen und Lage
---------------------------------------------------------------------------
function CB:Position()
    local s, host = ns.profile[self.key], self.host
    local attached = s.anchor ~= "free" and host and host.castY
    local width = s.width or 240
    self:ClearAllPoints()
    if attached then
        -- gleiche Größe wie der Frame (die Vorschau erbt sie als Kind des Frames)
        self:SetScale(self.preview and 1 or host:GetScale())
        if s.matchWidth and host.castW then width = host.castW end
        local x, y = (host.castX or 0) + (s.offX or 0), host.castY + (s.offY or 0)
        if s.anchor == "above" then
            self:SetPoint("BOTTOMLEFT", host.box, "TOPLEFT", x, y)
        else
            self:SetPoint("TOPLEFT", host.box, "BOTTOMLEFT", x, y)
        end
    elseif self.preview then
        -- Vorschau: frei stehende Leiste einfach unter den Frame setzen
        self:SetScale(math.max(0.5, s.scale or 1) / math.max(0.1, host:GetScale()))
        self:SetPoint("TOP", host.box, "BOTTOM", 0, -78)
    else
        self:SetScale(s.scale or 1)
        self:SetPoint(s.point or "CENTER", UIParent, s.point or "CENTER", s.x or 0, s.y or 0)
    end
    self:Layout(width)
end

function CB:Layout(width)
    local s = ns.profile[self.key]
    local h = math.max(6, s.height or 16)
    width = math.max(40, math.floor(width + 0.5))
    self:SetSize(width, h)

    local icon = s.showIcon
    local barW = icon and (width - h - 1) or width
    self.iconFrame:SetShown(icon)
    self.iconFrame:SetSize(h, h)
    self.iconFrame:ClearAllPoints()
    self.bar:ClearAllPoints()
    self.bar:SetSize(math.max(10, barW), h)
    if icon and s.iconSide == "right" then
        self.iconFrame:SetPoint("RIGHT")
        self.bar:SetPoint("LEFT")
    else
        self.iconFrame:SetPoint("LEFT")
        self.bar:SetPoint("RIGHT")
    end

    local tex = ns:GetBarTexturePath(s.barTexture)
    self.bar:SetStatusBarTexture(tex)
    local fill = self.bar:GetStatusBarTexture()
    fill:SetHorizTile(false); fill:SetVertTile(false)
    self.shade:ClearAllPoints()
    self.shade:SetPoint("BOTTOMLEFT", fill, "BOTTOMLEFT")
    self.shade:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT")
    self.shade:SetHeight(h / 2)
    self.shade:SetShown(s.barShade ~= false)
    self.spark:ClearAllPoints()
    self.spark:SetPoint("CENTER", fill, "RIGHT", 0, 0)
    self.spark:SetSize(16, h * 2.2)

    -- Schrift wie an ihrem Frame
    local t = ns.profile[self.host.key]
    local file, outline = ns:GetFontPath(t.font), t.fontOutline or ""
    local size = s.fontSize or 11
    ns.SetFont(self.text, size, outline, file)
    ns.SetFont(self.time, size, outline, file)
    self.text:SetShown(s.showName ~= false)
    self.time:SetShown(s.timeMode ~= "none")
end

function CB:SetColor(kind)
    local s = ns.profile[self.key]
    local c
    if kind == "fail" then
        self.bar:SetStatusBarColor(FAIL_COLOR[1], FAIL_COLOR[2], FAIL_COLOR[3])
        return
    elseif kind == "shield" and s.showShield ~= false then
        c = s.shieldColor
    elseif kind == "channel" then
        c = s.channelColor
    else
        c = s.castColor
    end
    self.bar:SetStatusBarColor(c.r, c.g, c.b)
end

-- Nur außerhalb des Kampfes (wie alle ApplySettings): Lage, Größe, Sichtbarkeit
function CB:ApplySettings()
    self:Position()
    local unlocked = not self.preview and ns:IsUnlocked()
    self.moveOverlay:SetShown(unlocked and ns.profile[self.key].enabled)
    self:EnableMouse(unlocked)
    self:UpdateAll()
end

function CB:UpdateAll()
    if self.preview then
        self:ShowSample(true)
        return
    end
    self:Refresh()
end

---------------------------------------------------------------------------
-- Beispiel (Vorschau und Bearbeitungsmodus)
---------------------------------------------------------------------------
function CB:ShowSample(animated)
    local s = ns.profile[self.key]
    if not s.enabled then
        self.sample = nil
        self:SetScript("OnUpdate", nil)
        self:Hide()
        return
    end
    self.state, self.secret = nil, nil
    self.sample = true
    self.icon:SetTexture(SAMPLE_ICON)
    self.text:SetText(self.preview and L["Fireball"] or L[CAST_INFO[self.host.key].title])
    self:SetColor("cast")
    self.bar:SetMinMaxValues(0, SAMPLE_TIME)
    self:SetAlpha(1)
    self:Show()
    if animated then
        self.sampleStart = self.sampleStart or GetTime()
        self:SetScript("OnUpdate", CB.OnUpdate)
    else
        self:SetScript("OnUpdate", nil)
        self.bar:SetValue(SAMPLE_TIME * 0.6)
        self:SetTime(SAMPLE_TIME * 0.4, SAMPLE_TIME)
        self.spark:Show()
    end
end

---------------------------------------------------------------------------
-- Echte Zauber
---------------------------------------------------------------------------
function CB:SetTime(remain, total)
    local mode = ns.profile[self.key].timeMode
    if mode == "both" and total then
        self.time:SetFormattedText("%.1f / %.1f", math.max(0, remain), total)
    else
        self.time:SetFormattedText("%.1f", math.max(0, remain))
    end
end

-- Liest den laufenden Zauber und richtet die Leiste darauf ein. false = kein Zauber
function CB:ReadCast()
    local unit = self.unit
    if not UnitExists(unit) then return false end
    local channel = false
    local ok, name, _, tex, startMS, endMS, _, _, notInt = pcall(UnitCastingInfo, unit)
    if not ok then name = nil end
    if not IsSecret(name) and not name then
        channel = true
        ok, name, _, tex, startMS, endMS, _, notInt = pcall(UnitChannelInfo or function() end, unit)
        if not ok then return false end
        if not IsSecret(name) and not name then return false end
    end

    -- Unterbrechbarkeit: in Classic kann an dieser Stelle auch etwas anderes stehen
    local shielded = false
    if IsSecret(notInt) then
        shielded = nil
    elseif type(notInt) == "boolean" then
        shielded = notInt
    end
    self:SetColor(shielded and "shield" or (channel and "channel" or "cast"))
    if shielded == nil and self.shieldTint and self.shieldTint.SetAlphaFromBoolean then
        SafeCall(self.shieldTint.SetAlphaFromBoolean, self.shieldTint, notInt, 1, 0)
        self.shieldTint:Show()
    else
        self.shieldTint:Hide()
    end

    SafeCall(self.text.SetText, self.text, name)
    if IsSecret(tex) or tex then
        if not pcall(self.icon.SetTexture, self.icon, tex) then tex = nil end
    end
    if not IsSecret(tex) and not tex then self.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark") end

    self.channel = channel
    local start, finish = Clean(startMS), Clean(endMS)
    if start and finish and finish > start then
        self.secret = nil
        self.start, self.finish = start / 1000, finish / 1000
        self.bar:SetMinMaxValues(0, self.finish - self.start)
        return true
    end

    -- Zeiten geheim: Blizzard füllt die Leiste selbst über ein Dauer-Objekt
    local durFn = channel and UnitChannelDuration or UnitCastingDuration
    local dur = durFn and SafeCall(durFn, unit)
    if dur and self.bar.SetTimerDuration then
        local dir = Enum and Enum.StatusBarTimerDirection
        local d = dir and (channel and dir.RemainingTime or dir.ElapsedTime)
        local ok = pcall(self.bar.SetTimerDuration, self.bar, dur, nil, d)
        if not ok then ok = pcall(self.bar.SetTimerDuration, self.bar, dur) end
        if ok then
            self.secret = dur
            return true
        end
    end
    return false
end

-- Zaubert die Einheit gerade? Geheime Namen zählen als ja
function CB:IsCasting()
    local unit = self.unit
    local ok, name = pcall(UnitCastingInfo, unit)
    if ok and (IsSecret(name) or name) then return true end
    ok, name = pcall(UnitChannelInfo or function() end, unit)
    return ok and (IsSecret(name) or name) and true or false
end

function CB:Refresh()
    local s = ns.profile[self.key]
    self.sample = nil
    -- Frame ausgeblendet (keine Einheit oder Sichtbarkeits-Einstellung): Leiste auch
    if not s.enabled or (self.host and (not self.host:IsShown() or self.host.faded)) then
        self.state = nil
        self:SetScript("OnUpdate", nil)
        self:Hide()
        return
    end
    if self:ReadCast() then
        self.state = self.channel and "channel" or "cast"
        self:SetAlpha(1)
        self.spark:Show()
        self:SetScript("OnUpdate", CB.OnUpdate)
        self:OnUpdate(0)
        self:Show()
    elseif self.state == "hold" or self.state == "fade" then
        -- "Unterbrochen" läuft noch aus
    elseif ns:IsUnlocked() then
        self.state = nil
        self:ShowSample(false)
    else
        self.state = nil
        self:SetScript("OnUpdate", nil)
        self:Hide()
    end
end

-- Zauber zu Ende: erfolgreich (kurz voll, dann ausblenden) oder abgebrochen (rot, Text)
function CB:Finish(failText)
    if self.state ~= "cast" and self.state ~= "channel" then return end
    local now = GetTime()
    self.spark:Hide()
    self.shieldTint:Hide()
    if failText then
        self.state = "hold"
        self.fadeAt = now + HOLD_TIME
        self:SetColor("fail")
        local _, hi = self.bar:GetMinMaxValues()
        SafeCall(self.bar.SetValue, self.bar, Clean(hi) or 1)
        self.text:SetText(failText)
        self.time:SetText("")
    else
        self.state = "fade"
        self.fadeAt = now
        if not self.channel and not self.secret then
            self.bar:SetValue(self.finish - self.start)
        end
    end
    self:SetScript("OnUpdate", CB.OnUpdate)
end

function CB:OnUpdate()
    local now = GetTime()
    if self.sample then
        local t = (now - (self.sampleStart or now)) % (SAMPLE_TIME + 0.6)
        local v = math.min(t, SAMPLE_TIME)
        self.bar:SetValue(v)
        self:SetTime(SAMPLE_TIME - v, SAMPLE_TIME)
        self.spark:SetShown(t < SAMPLE_TIME)
        return
    end
    local st = self.state
    if st == "cast" or st == "channel" then
        if self.secret then
            local d = self.secret
            local remain = d.GetRemainingDuration and SafeCall(d.GetRemainingDuration, d)
            -- geheime Werte nicht vergleichen, nur weiterreichen
            if IsSecret(remain) or remain then
                local total = d.GetTotalDuration and SafeCall(d.GetTotalDuration, d)
                if ns.profile[self.key].timeMode == "both" and (IsSecret(total) or total) then
                    SafeCall(self.time.SetFormattedText, self.time, "%.1f / %.1f", remain, total)
                else
                    SafeCall(self.time.SetFormattedText, self.time, "%.1f", remain)
                end
            end
            return
        end
        local total = self.finish - self.start
        local remain = self.finish - now
        if remain <= 0 then
            -- kein STOP-Event gekommen (z. B. außer Reichweite): sanft ausblenden
            self:Finish()
            return
        end
        self.bar:SetValue(st == "channel" and remain or (total - remain))
        self:SetTime(remain, total)
    elseif st == "hold" or st == "fade" then
        local t = now - self.fadeAt
        if t < 0 then return end
        if t >= FADE_TIME then
            self.state = nil
            self:SetScript("OnUpdate", nil)
            self:SetAlpha(1)
            self:Refresh()   -- versteckt die Leiste bzw. zeigt im Bearbeitungsmodus das Beispiel
            return
        end
        self:SetAlpha(1 - t / FADE_TIME)
    else
        self:SetScript("OnUpdate", nil)
    end
end

local function OnEvent(self, event)
    if event == "UNIT_SPELLCAST_STOP" or event == "UNIT_SPELLCAST_CHANNEL_STOP" then
        self:Finish()
    elseif event == "UNIT_SPELLCAST_INTERRUPTED" or event == "UNIT_SPELLCAST_FAILED" then
        -- Fehlschlag eines anderen Zaubers (z. B. Taste gedrückt, während man schon zaubert):
        -- der laufende Zauber geht weiter
        if self:IsCasting() then return end
        if event == "UNIT_SPELLCAST_INTERRUPTED" then
            self:Finish(INTERRUPTED or L["Interrupted"])
        elseif self.state == "cast" then
            self:Finish(FAILED or L["Failed"])
        end
    elseif event == "PLAYER_TARGET_CHANGED" or event == "PLAYER_FOCUS_CHANGED"
        or event == "PLAYER_ENTERING_WORLD" or event == "UNIT_TARGET" then
        -- andere Einheit: Reste des alten Zaubers sofort weg
        self.state = nil
        self:SetAlpha(1)
        self:Refresh()
    else -- START, CHANNEL_START, DELAYED, CHANNEL_UPDATE, (NOT_)INTERRUPTIBLE
        self:Refresh()
    end
end

---------------------------------------------------------------------------
-- Aufbau
---------------------------------------------------------------------------
-- Ziel des Ziels: der Client schickt dafür keine Zauber-Events, also regelmäßig nachfragen
local function PollOnUpdate(w, el)
    w.elapsed = w.elapsed + el
    if w.elapsed < 0.15 then return end
    w.elapsed = 0
    local f = w.bar
    if not ns.profile[f.key].enabled or not f.host:IsShown() then return end
    local casting = f:IsCasting()
    if f.state == "cast" or f.state == "channel" then
        if not casting then f:Finish() end
    elseif casting and f.state == nil then
        f:Refresh()
    end
end

-- host: Frame (bzw. dessen Vorschau), an dem die Leiste hängen kann
function ns:CreateCastBar(host, preview)
    local info = CAST_INFO[host.key]
    local f = CreateFrame("Frame", not preview and info.name or nil, preview and host or UIParent)
    for k, v in pairs(CB) do f[k] = v end
    f.key, f.unit, f.host, f.preview = ns.CAST_KEYS[host.key], host.unit, host, preview
    f:SetSize(240, 16)
    f:SetFrameStrata(preview and host:GetFrameStrata() or "MEDIUM")
    if preview then f:SetFrameLevel(host:GetFrameLevel() + 20) end
    f:Hide()

    -- Symbol mit 1px-Kante
    local iconFrame = CreateFrame("Frame", nil, f)
    local iEdge = iconFrame:CreateTexture(nil, "BACKGROUND", nil, -1)
    iEdge:SetPoint("TOPLEFT", -1, 1); iEdge:SetPoint("BOTTOMRIGHT", 1, -1)
    iEdge:SetColorTexture(0.23, 0.25, 0.30, 1)
    f.icon = iconFrame:CreateTexture(nil, "ARTWORK")
    f.icon:SetAllPoints()
    f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.iconFrame = iconFrame

    -- Balken mit Kante, Hintergrund und Schattierung wie die Balken am Frame
    local bar = CreateFrame("StatusBar", nil, f)
    bar:SetStatusBarTexture(FLAT)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    local edge = bar:CreateTexture(nil, "BACKGROUND", nil, -2)
    edge:SetPoint("TOPLEFT", -1, 1); edge:SetPoint("BOTTOMRIGHT", 1, -1)
    edge:SetColorTexture(0.23, 0.25, 0.30, 1)
    local bg = bar:CreateTexture(nil, "BACKGROUND", nil, -1)
    bg:SetAllPoints()
    bg:SetColorTexture(0, 0, 0, 0.75)
    f.shade = bar:CreateTexture(nil, "ARTWORK", nil, 2)
    f.shade:SetColorTexture(0, 0, 0, 0.22)
    f.bar = bar

    -- graue Tönung für nicht unterbrechbare Zauber, falls das nur geheim lesbar ist
    local tint = bar:CreateTexture(nil, "ARTWORK", nil, 3)
    tint:SetAllPoints(bar:GetStatusBarTexture())
    tint:SetColorTexture(0.5, 0.5, 0.55, 0.75)
    tint:Hide()
    f.shieldTint = tint

    local overlay = CreateFrame("Frame", nil, bar)
    overlay:SetAllPoints()
    overlay:SetFrameLevel(bar:GetFrameLevel() + 2)
    f.spark = overlay:CreateTexture(nil, "OVERLAY")
    f.spark:SetTexture(SPARK)
    f.spark:SetBlendMode("ADD")
    f.text = overlay:CreateFontString(nil, "OVERLAY")
    ns.SetFont(f.text, 11, "")
    f.text:SetShadowColor(0, 0, 0, 1); f.text:SetShadowOffset(1, -1)
    f.text:SetJustifyH("LEFT"); f.text:SetWordWrap(false)
    f.time = overlay:CreateFontString(nil, "OVERLAY")
    ns.SetFont(f.time, 11, "")
    f.time:SetShadowColor(0, 0, 0, 1); f.time:SetShadowOffset(1, -1)
    f.time:SetJustifyH("RIGHT")
    f.time:SetPoint("RIGHT", bar, "RIGHT", -5, 0)
    f.text:SetPoint("LEFT", bar, "LEFT", 5, 0)
    f.text:SetPoint("RIGHT", f.time, "LEFT", -6, 0)

    -- Markierung im Bearbeitungsmodus, wie bei den Frames
    local mo = CreateFrame("Frame", nil, f)
    mo:SetPoint("TOPLEFT", -2, 2); mo:SetPoint("BOTTOMRIGHT", 2, -2)
    mo:SetFrameLevel(overlay:GetFrameLevel() + 2)
    local hl = mo:CreateTexture(nil, "OVERLAY")
    hl:SetAllPoints()
    hl:SetColorTexture(0.25, 0.55, 1.0, 0.30)
    for _, side in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true },
                            { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
        local e = mo:CreateTexture(nil, "OVERLAY", nil, 1)
        e:SetColorTexture(0.35, 0.65, 1.0, 1)
        e:SetPoint(side[1]); e:SetPoint(side[2])
        if side[3] then e:SetHeight(2) else e:SetWidth(2) end
    end
    mo:Hide()
    f.moveOverlay = mo

    if preview then return f end

    -- Verschieben: zieht man eine angehängte Leiste, steht sie danach frei
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(false)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self)
        if ns:IsUnlocked() and not InCombatLockdown() then self:StartMoving() end
    end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        self:SetUserPlaced(false)
        local s = ns.profile[self.key]
        if s.anchor ~= "free" then
            s.anchor = "free"
            s.scale = self:GetScale()
            if s.matchWidth then s.width = math.floor(self:GetWidth() + 0.5) end
        end
        ns.Try(ns.SnapAndSave, ns, self)
        ns:ApplyAll()
        if ns.RefreshOptions then ns.RefreshOptions() end
    end)

    for _, ev in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED",
        "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_START",
        "UNIT_SPELLCAST_CHANNEL_UPDATE", "UNIT_SPELLCAST_CHANNEL_STOP",
        "UNIT_SPELLCAST_INTERRUPTIBLE", "UNIT_SPELLCAST_NOT_INTERRUPTIBLE" }) do
        pcall(f.RegisterUnitEvent, f, ev, f.unit)
    end
    if f.unit == "focus" then
        pcall(f.RegisterEvent, f, "PLAYER_FOCUS_CHANGED")
    elseif f.unit ~= "player" then
        f:RegisterEvent("PLAYER_TARGET_CHANGED")
    end
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:SetScript("OnEvent", OnEvent)
    if f.unit == "targettarget" then
        -- das Ziel wechselt sein Ziel; Zauber selbst werden abgefragt
        pcall(f.RegisterUnitEvent, f, "UNIT_TARGET", "target")
        local w = CreateFrame("Frame", nil, UIParent)
        w.bar, w.elapsed = f, 0
        w:SetScript("OnUpdate", PollOnUpdate)
    end

    -- Der Frame wird per State-Driver ein- und ausgeblendet (auch im Kampf):
    -- die Leiste folgt ihm, auch wenn sie frei steht
    if not preview and host then
        host:HookScript("OnShow", function() f:Refresh() end)
        host:HookScript("OnHide", function()
            f.state = nil
            f:SetScript("OnUpdate", nil)
            f:Hide()
        end)
    end
    return f
end
