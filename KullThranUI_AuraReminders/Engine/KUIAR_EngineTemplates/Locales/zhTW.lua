-- Embedded adaptation of ForeverAuras 1.4.31; GPL-2.0. See Engine/UPSTREAM.md.
local _, host = ...
host.EmbeddedAuraEngine.Register("KUIAR_EngineTemplates", function(...)
-- Modified for ForeverAuras, 2026-09-18.
if not KUIAR_Runtime.IsLibsOK() then return end

if (GAME_LOCALE or GetLocale()) ~= "zhTW" then
  return
end

local L = KUIAR_Runtime.L

-- Upstream CurseForge localization directive, not used here: localization(locale="zhTW", format="lua_additive_table", namespace="ForeverAuras / Templates")@

end)
