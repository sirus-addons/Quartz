--[[
	Copyright (C) 2006-2007 Nymbia
	Copyright (C) 2010 Hendrik "Nevcairiel" Leppkes < h.leppkes@gmail.com >

	This program is free software; you can redistribute it and/or modify
	it under the terms of the GNU General Public License as published by
	the Free Software Foundation; either version 2 of the License, or
	(at your option) any later version.

	This program is distributed in the hope that it will be useful,
	but WITHOUT ANY WARRANTY; without even the implied warranty of
	MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
	GNU General Public License for more details.

	You should have received a copy of the GNU General Public License along
	with this program; if not, write to the Free Software Foundation, Inc.,
	51 Franklin Street, Fifth Floor, Boston, MA 02110-1301 USA.
]]
local Quartz3 = LibStub("AceAddon-3.0"):GetAddon("Quartz3")
local L = LibStub("AceLocale-3.0"):GetLocale("Quartz3")

local MODNAME = "Tradeskill"
local Tradeskill = Quartz3:NewModule(MODNAME, "AceEvent-3.0", "AceHook-3.0")
local Player = Quartz3:GetModule("Player")

local TimeFmt = Quartz3.Util.TimeFormat

----------------------------
-- Upvalues
local GetTime, UnitCastingInfo = GetTime, UnitCastingInfo
local unpack, tonumber, format = unpack, tonumber, format

local getOptions

local castBar, castBarText, castBarTimeText, castBarSpark, castBarParent

local repeattimes, castname, duration, totaltime, starttime, casting, line, completedLine
local completedcasts = 0
local restartdelay = 1

local function ClearMerge()
	castname, repeattimes, casting, line, completedLine = nil, nil, nil, nil, nil
	completedcasts = 0
	castBarParent:SetScript("OnUpdate", castBarParent.OnUpdate)
	castBar:SetMinMaxValues(0, 1)
end

local function tradeskillOnUpdate()
	local now = GetTime()
	if completedcasts >= repeattimes or now > starttime + duration + restartdelay then
		local complete = completedcasts >= repeattimes
		ClearMerge()
		castBarParent.casting, castBarParent.channeling = nil, nil
		castBarParent.fadeOut, castBarParent.stopTime = true, now
		castBar:SetValue(1)
		castBar:SetStatusBarColor(unpack(complete and Quartz3.db.profile.completecolor or Quartz3.db.profile.failcolor))
		castBarTimeText:SetText("")
		castBarSpark:Hide()
		return
	end
	local elapsed = completedcasts * duration
	if casting then elapsed = elapsed + math.min(duration, math.max(0, now - starttime)) end
	castBar:SetValue(elapsed)
	castBarSpark:ClearAllPoints()
	castBarSpark:SetPoint("CENTER", castBar, "LEFT", castBar:GetWidth() * elapsed / totaltime, 0)
	if Player.db.profile.hidecasttime then
		castBarTimeText:SetFormattedText(TimeFmt(totaltime - elapsed))
	else
		castBarTimeText:SetFormattedText("%s / %s", format(TimeFmt(totaltime - elapsed)), format(TimeFmt(totaltime)))
	end
end

function Tradeskill:OnInitialize()
	self:SetEnabledState(Quartz3:GetModuleEnabled(MODNAME))
	Quartz3:RegisterModuleOptions(MODNAME, getOptions, L["Tradeskill Merge"])
end


function Tradeskill:OnEnable()
	self:ApplySettings()
	self:RawHook(Player, "UNIT_SPELLCAST_START")
	self:RegisterEvent("UNIT_SPELLCAST_STOP")
	self:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
	self:RegisterEvent("UNIT_SPELLCAST_INTERRUPTED")
	self:RegisterEvent("UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED")
	if DoTradeSkill then self:SecureHook("DoTradeSkill") end
end

function Tradeskill:StopMerge()
	if castname then ClearMerge() end
	repeattimes = nil
end
Tradeskill.OnDisable = Tradeskill.StopMerge

function Tradeskill:UNIT_SPELLCAST_START(object, bar, unit)
	self.hooks[object].UNIT_SPELLCAST_START(object, bar, unit)
	if unit ~= "player" or not bar.isTradeSkill or not bar.casting or not repeattimes or repeattimes < 2 then
		if castname then ClearMerge() end
		repeattimes = nil
		return
	end
	if castname and castname ~= bar.spell then return ClearMerge() end
	castname, line, completedLine = bar.spell, bar.castID, nil
	starttime = bar.startTime
	duration = bar.endTime - starttime
	totaltime = duration * repeattimes
	casting = true
	castBar:SetMinMaxValues(0, totaltime)
	castBar:SetValue(duration * completedcasts)
	castBarParent:SetScript("OnUpdate", tradeskillOnUpdate)
	local numleft = repeattimes - completedcasts
	if numleft > 1 then castBarText:SetFormattedText("%s (%d)", castname, numleft) end
end

local function MatchesRecipe(unit, spell, castID)
	return castname and unit == "player" and (not spell or spell == castname)
		and (not line or not castID or line == 0 or castID == 0 or line == castID)
end

function Tradeskill:UNIT_SPELLCAST_STOP(event, unit, spell, _, castID)
	if MatchesRecipe(unit, spell, castID) then casting = false end
end

function Tradeskill:UNIT_SPELLCAST_SUCCEEDED(event, unit, spell, _, castID)
	if not completedLine and MatchesRecipe(unit, spell, castID) then
		completedcasts = completedcasts + 1
		completedLine, casting = true, false
	end
end

function Tradeskill:UNIT_SPELLCAST_INTERRUPTED(event, unit, spell, _, castID)
	if MatchesRecipe(unit, spell, castID) then ClearMerge() end
end

function Tradeskill:DoTradeSkill(index, num)
	if castname then ClearMerge() end
	completedcasts = 0
	repeattimes = tonumber(num) or 1
end

function Tradeskill:ApplySettings()
	castBarParent = Player.Bar
	castBar = Player.Bar.Bar
	castBarText = Player.Bar.Text
	castBarTimeText = Player.Bar.TimeText
	castBarSpark = Player.Bar.Spark
	if castname then castBar:SetMinMaxValues(0, totaltime) end
end

do
	local options
	function getOptions()
		if not options then
			options = {
				type = "group",
				name = L["Tradeskill Merge"],
				order = 600,
				args = {
					toggle = {
						type = "toggle",
						name = L["Enable"],
						desc = L["Enable"],
						get = function()
							return Quartz3:GetModuleEnabled(MODNAME)
						end,
						set = function(info, v)
							Quartz3:SetModuleEnabled(MODNAME, v)
						end,
					},
				},
			}
		end
		return options
	end
end
