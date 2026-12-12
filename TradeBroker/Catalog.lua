-- Known services. Cues are plain words or short phrases, matched against the
-- normalized chat line. A service is only offered when the character passes
-- the class/profession/level checks in Dynamic.lua. `spellNames` is the
-- fallback when the client does not expose IsSpellKnown for the spell id.
local _, addon = ...

addon.professionNames = {
    ENCHANTING = { "enchanting", "encantamento", "encantamiento" },
    ALCHEMY = { "alchemy", "alquimia" },
    TAILORING = { "tailoring", "alfaiataria", "sastreria" },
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
        cues = { "agua", "water", "waters", "aguas", "bebida", "drink", "drinks", "mana", "conjure water", "conjurar agua" },
        spellNames = { "Conjure Water", "Conjurar Água", "Conjurar Agua" },
    },
    {
        id = "mage_food",
        kind = "class",
        class = "MAGE",
        name = "conjured food",
        namePT = "comida conjurada",
        nameES = "comida conjurada",
        cues = { "comida", "comidas", "food", "foods", "pao", "bread", "breads", "lanche", "conjure food", "conjurar comida" },
        spellNames = { "Conjure Food", "Conjurar Comida" },
    },
    {
        id = "mage_intellect",
        kind = "class",
        class = "MAGE",
        name = "Arcane Intellect",
        namePT = "Intelecto Arcano",
        nameES = "Intelecto Arcano",
        cues = { "int", "intelecto", "intellect", "buff de int", "arcane intellect" },
        spellNames = { "Arcane Intellect", "Intelecto Arcano" },
    },
    {
        id = "mage_portal",
        kind = "class",
        class = "MAGE",
        minLevel = 40,
        name = "portal",
        namePT = "portal",
        nameES = "portal",
        cues = { "portal", "portais", "teleporte", "teleport", "tp", "teleportar" },
    },
    {
        id = "mage_table",
        kind = "class",
        class = "MAGE",
        minLevel = 60,
        name = "ritual table",
        namePT = "mesa de comida",
        nameES = "mesa de comida",
        cues = { "mesa", "table", "banquete", "feast", "ritual of refreshment", "mesa de comida" },
    },
    {
        id = "warlock_summon",
        kind = "class",
        class = "WARLOCK",
        name = "summon",
        namePT = "summon",
        nameES = "invocación",
        cues = { "summon", "summoning", "sumonar", "invocar", "invocacao", "invocación", "invocacion", "chamar", "ritual of summoning" },
        spellNames = { "Ritual of Summoning", "Ritual de Invocação", "Ritual de Invocacion" },
    },
    {
        id = "warlock_healthstone",
        kind = "class",
        class = "WARLOCK",
        name = "healthstone",
        namePT = "pedra de vida",
        nameES = "piedra de salud",
        cues = { "healthstone", "healthstones", "health stone", "pedra de vida", "pedras de vida", "piedra de salud", "stone" },
        spellNames = { "Create Healthstone", "Criar Pedra de Vida" },
    },
    {
        id = "warlock_soulwell",
        kind = "class",
        class = "WARLOCK",
        name = "soulwell",
        namePT = "poço de almas",
        nameES = "pozo de almas",
        cues = { "soulwell", "soul well", "poco de almas", "poço de almas", "pozo de almas", "well" },
        spellNames = { "Soulwell", "Poço de Almas", "Pozo de Almas" },
    },
    {
        id = "priest_fortitude",
        kind = "class",
        class = "PRIEST",
        name = "Power Word: Fortitude",
        namePT = "Palavra de Poder: Fortitude",
        nameES = "Palabra de Poder: Entereza",
        cues = { "fort", "fortitude", "stamina", "buff de stamina", "power word fortitude" },
        spellNames = { "Power Word: Fortitude", "Palavra de Poder: Fortitude" },
    },
    {
        id = "priest_shadow_protection",
        kind = "class",
        class = "PRIEST",
        name = "Shadow Protection",
        namePT = "Proteção contra a Sombra",
        nameES = "Protección contra las Sombras",
        cues = { "shadow prot", "protecao sombria", "proteção contra a sombra", "sombra", "shadow", "shadow protection" },
        spellNames = { "Shadow Protection", "Proteção contra a Sombra", "Protección contra las Sombras" },
    },
    {
        id = "priest_resurrection",
        kind = "class",
        class = "PRIEST",
        name = "resurrection",
        namePT = "ressurreição",
        nameES = "resurrección",
        cues = { "resurrection", "resurrect", "ressuscitar", "resucitar", "rez", "res", "ress", "revive", "reviver", "revivir" },
        spellNames = { "Resurrection", "Ressurreição", "Ressuscitar", "Resurrección", "Resucitar" },
    },
    {
        id = "paladin_blessing",
        kind = "class",
        class = "PALADIN",
        name = "blessing",
        namePT = "bênção",
        nameES = "bendición",
        cues = { "bencao", "bênção", "blessing", "kings", "rei", "might", "sabedoria", "wisdom", "salvation", "salvacao", "salvación", "poder" },
        spellNames = { "Blessing of", "Bênção", "Bendición" },
    },
    {
        id = "druid_mark",
        kind = "class",
        class = "DRUID",
        name = "Mark of the Wild",
        namePT = "Marca do Selvagem",
        nameES = "Marca de lo Salvaje",
        cues = { "mark", "marca", "marca do selvagem", "motw", "mark of the wild" },
        spellNames = { "Mark of the Wild", "Marca do Selvagem", "Marca de lo Salvaje" },
    },
    {
        id = "druid_rebirth",
        kind = "class",
        class = "DRUID",
        name = "rebirth",
        namePT = "renascimento",
        nameES = "renacer",
        cues = { "rebirth", "renascimento", "renacer", "rez", "res", "ress", "revive", "reviver", "revivir" },
        spellNames = { "Rebirth", "Renascimento", "Renacer" },
    },
    {
        id = "druid_thorns",
        kind = "class",
        class = "DRUID",
        name = "Thorns",
        namePT = "Espinhos",
        nameES = "Espinas",
        cues = { "thorns", "espinhos", "espinas" },
        spellNames = { "Thorns", "Espinhos", "Espinas" },
    },
    {
        id = "druid_innervate",
        kind = "class",
        class = "DRUID",
        name = "Innervate",
        namePT = "Inervar",
        nameES = "Inervar",
        cues = { "innervate", "inervar", "inervacao", "inervación" },
        spellNames = { "Innervate", "Inervar" },
    },
    {
        id = "shaman_water_walking",
        kind = "class",
        class = "SHAMAN",
        name = "water walking",
        namePT = "andar sobre a água",
        nameES = "caminar sobre el agua",
        cues = { "water walking", "water walk", "waterwalking", "andar sobre a agua", "caminar sobre el agua" },
        spellNames = { "Water Walking", "Andar sobre a Água", "Caminar sobre el Agua" },
    },
    {
        id = "shaman_water_breathing",
        kind = "class",
        class = "SHAMAN",
        name = "water breathing",
        namePT = "respirar debaixo d'água",
        nameES = "respirar bajo el agua",
        cues = { "water breathing", "waterbreathing", "respirar debaixo d'agua", "respirar debaixo d agua", "respirar bajo el agua" },
        spellNames = { "Water Breathing", "Respirar Debaixo d'Água", "Respirar bajo el Agua" },
    },
    {
        id = "shaman_rebirth",
        kind = "class",
        class = "SHAMAN",
        name = "rebirth",
        namePT = "renascimento",
        nameES = "renacer",
        cues = { "rebirth", "renascimento", "renacer", "rez", "res", "ress", "revive", "reviver", "revivir" },
        spellNames = { "Rebirth", "Renascimento", "Renacer" },
    },
    {
        id = "rogue_lockpick",
        kind = "class",
        class = "ROGUE",
        name = "lockpicking",
        namePT = "abrir fechadura",
        nameES = "abrir cerradura",
        cues = { "lockpick", "lock pick", "lockpicking", "lockbox", "lock box", "lockboxes", "abrir", "abre", "fechadura", "caixa trancada", "caixas trancadas", "cofre", "cofres", "cerradura", "cerraduras" },
    },
    {
        id = "enchant_generic",
        kind = "profession",
        profession = "ENCHANTING",
        name = "enchant",
        namePT = "encantamento",
        nameES = "encantamiento",
        cues = { "enchant", "enchanting", "enchanter", "enchants", "encant", "encanta", "encantam", "encantador", "encantadora", "encantamento", "encantamiento" },
    },
    {
        id = "alchemy_generic",
        kind = "profession",
        profession = "ALCHEMY",
        name = "potion or flask",
        namePT = "poção ou frasco",
        nameES = "poción o frasco",
        cues = { "potion", "potions", "pocao", "pocoes", "poción", "pocion", "pociones", "flask", "flasks", "frasco", "frascos", "transmute", "transmutar", "transmutacao", "transmutación" },
    },
    {
        id = "tailoring_bags",
        kind = "profession",
        profession = "TAILORING",
        name = "bag",
        namePT = "bolsa",
        nameES = "bolsa",
        cues = { "bag", "bags", "bolsa", "bolsas", "mochila", "mochilas", "saco", "sacos", "sacola", "sacolas", "backpack", "rucksack" },
    },
    {
        id = "leatherworking_kit",
        kind = "profession",
        profession = "LEATHERWORKING",
        name = "armor kit",
        namePT = "kit de armadura",
        nameES = "kit de armadura",
        cues = { "armor kit", "armor kits", "kit", "kits", "kit de armadura", "kits de armadura" },
    },
    {
        id = "blacksmithing_stone",
        kind = "profession",
        profession = "BLACKSMITHING",
        name = "sharpening or weightstone",
        namePT = "pedra de amolar ou de peso",
        nameES = "piedra de afilar o de peso",
        cues = { "sharpening", "sharpening stone", "sharpening stones", "weightstone", "weightstones", "whetstone", "amolar", "pedra de amolar", "pedra de afiar", "pedra de peso", "pedras de amolar" },
    },
    {
        id = "engineering_bot",
        kind = "profession",
        profession = "ENGINEERING",
        name = "repair bot",
        namePT = "robô de reparo",
        nameES = "robot de reparación",
        cues = { "repair bot", "repair bots", "bot", "bots", "reparo", "robo", "robô", "robos" },
    },
    {
        id = "firstaid_bandage",
        kind = "profession",
        profession = "FIRSTAID",
        name = "bandage",
        namePT = "bandagem",
        nameES = "venda",
        cues = { "bandage", "bandages", "bandagem", "bandagens", "atadura", "ataduras", "venda" },
    },
}

addon.servicesByID = {}
for index, service in ipairs(addon.services) do
    service.order = index
    service.normalizedCues = {}
    for _, cue in ipairs(service.cues) do
        table.insert(service.normalizedCues, addon.Normalize(cue))
    end
    addon.servicesByID[service.id] = service
end

function addon.ServiceName(service)
    if type(service) == "string" then
        service = addon.servicesByID[service]
    end
    if not service then
        return "?"
    end
    local locale = GetLocale and GetLocale() or "enUS"
    if locale == "ptBR" and service.namePT then
        return service.namePT
    end
    if (locale == "esES" or locale == "esMX") and service.nameES then
        return service.nameES
    end
    return service.name
end
