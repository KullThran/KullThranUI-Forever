-- GearScore (Forever): tooltip line, Armory line, Inspect header and their
-- options. "GearScore" is a name and stays as it is in every language.
-- Existing translations win.
local _, ns = ...
local locales = ns and ns.Locales
if type(locales) ~= "table" then return end

local keys = {
    "GearScore",
    "GearScore:",
    "GS",
    "Show GearScore",
    "Show Label",
}

local values = {
    esES = { "GearScore", "GearScore:", "GS", "Mostrar GearScore", "Mostrar etiqueta" },
    deDE = { "GearScore", "GearScore:", "GS", "GearScore anzeigen", "Beschriftung anzeigen" },
    frFR = { "GearScore", "GearScore :", "GS", "Afficher le GearScore", "Afficher l'étiquette" },
    itIT = { "GearScore", "GearScore:", "GS", "Mostra GearScore", "Mostra etichetta" },
    ptBR = { "GearScore", "GearScore:", "GS", "Mostrar GearScore", "Mostrar rótulo" },
    ruRU = { "GearScore", "GearScore:", "GS", "Показывать GearScore", "Показывать подпись" },
    koKR = { "GearScore", "GearScore:", "GS", "GearScore 표시", "이름표 표시" },
    zhCN = { "GearScore", "GearScore：", "GS", "显示GearScore", "显示标签" },
    zhTW = { "GearScore", "GearScore：", "GS", "顯示GearScore", "顯示標籤" },
}

local function Apply(target, locale)
    if type(target) ~= "table" then return end
    local translated = values[locale]
    for index, key in ipairs(keys) do
        if target[key] == nil or target[key] == key then
            target[key] = translated and translated[index] or key
        end
    end
end

for _, locale in ipairs({ "enUS", "esES", "deDE", "frFR", "itIT", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
    Apply(locales[locale], locale)
end
if locales.esMX and locales.esMX ~= locales.esES then Apply(locales.esMX, "esES") end
if locales.ptPT and locales.ptPT ~= locales.ptBR then Apply(locales.ptPT, "ptBR") end
