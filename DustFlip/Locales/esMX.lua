-- DustFlip: Latin American Spanish (esMX): esES with these differences.
-- Only the official client terms differ (WoW Forever GlobalStrings): Uncommon = "Inusual" (esES "No común"),
-- Options → "Atajos" → "AddOns" (esES "Atajos de teclado" → "Addons"), Reload UI = "Recargar" (esES "Reiniciar IU").
local _, ns = ...
ns.LOCALES = ns.LOCALES or {}
local t = {}
for k, v in pairs(ns.LOCALES.esES or {}) do t[k] = v end

-- game item names in the esMX client (Wowhead forever/mx, ForeverFishing JournalNames)
t.SALV_NAME = "Recuperador arcano"
t.NEXUS_NAME = "Cristal nexo"

-- item quality: the esMX client's ITEM_QUALITY2_DESC
t.QUALITY_2 = "Inusual"
t.HEAD_SALV_TIP = "Ganancia con el beneficio del recuperador (bonificación solo en calidad Inusual)"
t.DEAL_SALV_GREEN_ONLY = "Bonificación del recuperador: solo calidad Inusual"
t.WHY_QUALITY = "solo objetos de calidad Inusual, Raro o Épico"
t.OPT_SALVAGER_TIP = "Beneficio del recuperador: los objetos de calidad Inusual dan hasta 1 polvo o esencia más (1~2 → 1~3)\nActivado: valores, orden y topes la incluyen"
t.CAPS_HEADER = "Topes de compra por nivel de objeto (armadura / arma), Inusual"
t.GUIDE_AH_SALV = "Activado: los valores incluyen el polvo y la esencia extra del beneficio del recuperador (equipo Inusual)\n¿Sin recuperador? Desactívalo"

-- key binding path in the settings: Opciones → Atajos → AddOns
t.DE_BTN_TIP = "Cada clic: desencantar el primer objeto de la cola\nTecla: Opciones → Atajos → AddOns → DustFlip\nO arrastrar el icono de la izquierda a una barra de acción"

-- the esMX client's Reload UI button
t.BTN_RELOAD = "Recargar"
t.LANG_APPLY_FMT = "Idioma: %s\n¿Recargar la IU para aplicarlo?"

-- /df help: the esES lines with the two terms above (a new table, so esES keeps its own)
local help = {}
for i, line in ipairs(t.HELP or {}) do
    help[i] = (line:gsub("No común", "Inusual"):gsub("Atajos de teclado → Addons", "Atajos → AddOns"))
end
t.HELP = help

ns.LOCALES.esMX = t
