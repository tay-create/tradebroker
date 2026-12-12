-- Known services. Cues are plain words or short phrases, matched against the
-- normalized chat line. A service is only offered when the character passes
-- the class/profession/level checks in Dynamic.lua.
local _, addon = ...

addon.professionNames = {
    ENCHANTING = { "enchanting", "encantamento", "encantamiento" },
    ALCHEMY = { "alchemy", "alquimia" },
    TAILORING = { "tailoring", "alfaiataria", "sastreria", "sastreria" },
    LEATHERWORKING = { "leatherworking", "couraria", "peleteria" },
    BLACKSMITHING = { "blacksmithing", "ferraria", "herreria" },
    ENGINEERING = { "engineering", "engenharia", "ingenieria" },
    FIRSTAID = { "first aid", "primeiros socorros", "primeros auxilios" },
}

addon.services = {
    {
        id = "mage_water",
        kind = "class",
        class = "MAGE",
        name = "conjured water",
        namePT = "água conjurada",
        nameES = "agua conjurada",
        cues = { "agua", "water", "bebida", "drink", "mana" },
    },
    {
        id = "mage_food",
        kind = "class",
        class = "MAGE",
        name = "conjured food",
        namePT = "comida conjurada",
        nameES = "comida conjurada",
        cues = { "comida", "food", "pao", "bread", "lanche" },
    },
    {
        id = "mage_intellect",
        kind = "class",
        class = "MAGE",
        name = "Arcane Intellect",
        namePT = "Intelecto Arcano",
        nameES = "Intelecto Arcano",
        cues = { "int", "intelecto", "intellect", "buff de int" },
    },
    {
        id = "mage_portal",
        kind = "class",
        class = "MAGE",
        minLevel = 40,
        name = "portal",
        namePT = "portal",
        nameES = "portal",
        cues = { "portal", "portais", "teleporte", "teleport", "tp" },
    },
    {
        id = "mage_table",
        kind = "class",
        class = "MAGE",
        minLevel = 60,
        name = "ritual table",
        namePT = "mesa de comida",
        nameES = "mesa de comida",
        cues = { "mesa", "table", "banquete", "feast" },
    },
    {
        id = "warlock_summon",
        kind = "class",
        class = "WARLOCK",
        name = "summon",
        namePT = "summon",
        nameES = "invocación",
        cues = { "summon", "sumonar", "invocar", "invocacao", "chamar" },
    },
    {
        id = "warlock_healthstone",
        kind = "class",
        class = "WARLOCK",
        name = "healthstone",
        namePT = "pedra de vida",
        nameES = "piedra de salud",
        cues = { "healthstone", "health stone", "pedra de vida", "pedra", "stone" },
    },
    {
        id = "warlock_soulwell",
        kind = "class",
        class = "WARLOCK",
        name = "soulwell",
        namePT = "poço de almas",
        nameES = "pozo de almas",
        cues = { "soulwell", "soul well", "poco de almas", "well" },
    },
    {
        id = "priest_fortitude",
        kind = "class",
        class = "PRIEST",
        name = "Power Word: Fortitude",
        namePT = "Palavra de Poder: Fortitude",
        nameES = "Palabra de Poder: Entereza",
        cues = { "fort", "fortitude", "stamina", "buff de stamina" },
    },
    {
        id = "priest_shadow_protection",
        kind = "class",
        class = "PRIEST",
        name = "Shadow Protection",
        namePT = "Proteção contra a Sombra",
        nameES = "Protección contra las Sombras",
        cues = { "shadow prot", "protecao sombria", "sombra", "shadow" },
    },
    {
        id = "paladin_blessing",
        kind = "class",
        class = "PALADIN",
        name = "blessing",
        namePT = "bênção",
        nameES = "bendición",
        cues = { "bencao", "blessing", "kings", "rei", "might", "sabedoria", "wisdom" },
    },
    {
        id = "druid_mark",
        kind = "class",
        class = "DRUID",
        name = "Mark of the Wild",
        namePT = "Marca do Selvagem",
        nameES = "Marca de lo Salvaje",
        cues = { "mark", "marca", "marca do selvagem", "motw" },
    },
    {
        id = "rogue_lockpick",
        kind = "class",
        class = "ROGUE",
        name = "lockpicking",
        namePT = "abrir fechadura",
        nameES = "abrir cerradura",
        cues = { "lockpick", "lock pick", "abrir", "abre", "fechadura", "caixa trancada" },
    },
    {
        id = "enchant_generic",
        kind = "profession",
        profession = "ENCHANTING",
        name = "enchant",
        namePT = "encantamento",
        nameES = "encantamiento",
        cues = { "enchant", "encantar", "encantamento", "encantamiento" },
    },
    {
        id = "alchemy_generic",
        kind = "profession",
        profession = "ALCHEMY",
        name = "potion or flask",
        namePT = "poção ou frasco",
        nameES = "poción o frasco",
        cues = { "potion", "pocao", "flask", "frasco", "transmute", "transmutar" },
    },
    {
        id = "tailoring_bags",
        kind = "profession",
        profession = "TAILORING",
        name = "bag",
        namePT = "bolsa",
        nameES = "bolsa",
        cues = { "bag", "bolsa", "mochila", "saco", "sacola" },
    },
    {
        id = "leatherworking_kit",
        kind = "profession",
        profession = "LEATHERWORKING",
        name = "armor kit",
        namePT = "kit de armadura",
        nameES = "kit de armadura",
        cues = { "armor kit", "kit", "kit de armadura" },
    },
    {
        id = "blacksmithing_stone",
        kind = "profession",
        profession = "BLACKSMITHING",
        name = "sharpening or weightstone",
        namePT = "pedra de amolar ou de peso",
        nameES = "piedra de afilar o de peso",
        cues = { "sharpening", "weightstone", "amolar", "pedra de amolar", "pedra de peso" },
    },
    {
        id = "engineering_bot",
        kind = "profession",
        profession = "ENGINEERING",
        name = "repair bot",
        namePT = "robô de reparo",
        nameES = "robot de reparación",
        cues = { "repair bot", "bot", "reparo", "robo" },
    },
    {
        id = "firstaid_bandage",
        kind = "profession",
        profession = "FIRSTAID",
        name = "bandage",
        namePT = "bandagem",
        nameES = "venda",
        cues = { "bandage", "bandagem", "atadura", "venda" },
    },
}

addon.servicesByID = {}
for _, service in ipairs(addon.services) do
    service.normalizedCues = {}
    for _, cue in ipairs(service.cues) do
        table.insert(service.normalizedCues, addon.Normalize(cue))
    end
    addon.servicesByID[service.id] = service
end

function addon.ServiceName(service)
    local locale = GetLocale and GetLocale() or "enUS"
    if locale == "ptBR" and service.namePT then
        return service.namePT
    end
    if (locale == "esES" or locale == "esMX") and service.nameES then
        return service.nameES
    end
    return service.name
end
