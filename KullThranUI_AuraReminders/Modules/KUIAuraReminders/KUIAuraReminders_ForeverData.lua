-- Aura Reminders, Forever only: spell, enchant and item data. No logic here.
-- Read from the installed Forever client, 1.60.1.71542: SpellName, Spell, SpellLevels, SpellMisc, SpellDuration,
-- SpellEffect, SpellReagents, SkillLineAbility, TraitDefinition, SpellItemEnchantment and ItemSparse.

local _, ns = ...

ns.AuraRemindersForeverData = {
    -- Group-wide buffs. ranks: single-target versions, low to high; group: versions for the whole group, low to
    -- high; groupReagent: item one cast of each group version uses up; also: other auras of the same name and effect
    -- (scrolls, NPCs, items), never cast by the player.
    raidBuffs = {
        { key = "motw", class = "DRUID", name = "Mark of the Wild",
          ranks = { 1126, 5232, 6756, 5234, 8907, 9884, 9885 },
          group = { 21849, 21850 }, groupName = "Gift of the Wild",
          groupReagent = { [21849] = 17021, [21850] = 17026 },  -- Wild Berries, Wild Thornroot
          also = { 16878, 24752, 364163, 1291335, 1310503 } },
        { key = "fort", class = "PRIEST", name = "Power Word: Fortitude",
          ranks = { 1243, 1244, 1245, 2791, 10937, 10938 },
          group = { 21562, 21564 }, groupName = "Prayer of Fortitude",
          groupReagent = { [21562] = 17028, [21564] = 17029 },  -- Holy Candle, Sacred Candle
          also = { 13864, 23947, 23948, 450086 } },
        { key = "ai", class = "MAGE", name = "Arcane Intellect",
          ranks = { 1459, 1460, 1461, 10156, 10157 },
          group = { 23028 }, groupName = "Arcane Brilliance",
          groupReagent = { [23028] = 17020 },  -- Arcane Powder
          also = { 13326, 16876, 364161 } },
        { key = "bshout", class = "WARRIOR", name = "Battle Shout",
          ranks = { 6673, 5242, 6192, 11549, 11550, 11551, 25289 },
          also = { 9128, 25101, 27578 } },
        { key = "divine_spirit", class = "PRIEST", name = "Divine Spirit",
          ranks = { 14752, 14818, 14819, 27841 },
          group = { 27681 }, groupName = "Prayer of Spirit",
          groupReagent = { [27681] = 17029 },  -- Sacred Candle
          also = { 16875 } },
        { key = "shadow_protection", class = "PRIEST", name = "Shadow Protection",
          ranks = { 976, 10957, 10958 },
          group = { 27683 }, groupName = "Prayer of Shadow Protection",
          groupReagent = { [27683] = 17029 },  -- Sacred Candle
          also = { 16874 } },
    },

    -- Upkeep each class puts on itself. buffIDs answers "is any of the family up"; members are what can be cast, in the
    -- order they are suggested (first known one). kind "form" is read from the shapeshift bar: formID is the client's
    -- shapeshift form. Optional fields: travel (not a combat choice), onAlly (goes on somebody else), needsChoice (one
    -- member must be picked), needsPet. Omen of Clarity is a passive on Forever, so it is not here.
    selfBuffs = {
        { key = "mage_armor", class = "MAGE", name = "Mage armor", kind = "buff", defaultOn = true,
          members = {
            { key = "mage", name = "Mage Armor", ranks = { 6117, 22782, 22783 } },
            { key = "ice", name = "Ice Armor", ranks = { 7302, 7320, 10219, 10220 } },
            { key = "frost", name = "Frost Armor", ranks = { 168, 7300, 7301 } },
          },
          buffIDs = { 6117, 22782, 22783, 7302, 7320, 10219, 10220, 168, 7300, 7301 } },
        { key = "warlock_armor", class = "WARLOCK", name = "Demon Armor", kind = "buff", defaultOn = true,
          members = {
            { key = "demon_armor", name = "Demon Armor", ranks = { 706, 1086, 11733, 11734, 11735 } },
            { key = "demon_skin", name = "Demon Skin", ranks = { 687, 696 } },
          },
          buffIDs = { 706, 1086, 11733, 11734, 11735, 687, 696 } },
        { key = "hunter_aspect", class = "HUNTER", name = "Aspect", kind = "buff", defaultOn = true,
          members = {
            { key = "hawk", name = "Aspect of the Hawk", ranks = { 13165, 14318, 14319, 14320, 14321, 14322, 25296 } },
            { key = "monkey", name = "Aspect of the Monkey", ranks = { 13163 } },
            { key = "beast", name = "Aspect of the Beast", ranks = { 13161, 1299445, 1299446, 1299447 } },
            { key = "wild", name = "Aspect of the Wild", ranks = { 20043, 20190 } },
            { key = "cheetah", name = "Aspect of the Cheetah", ranks = { 5118 }, travel = true },
            { key = "pack", name = "Aspect of the Pack", ranks = { 13159 }, travel = true },
          },
          buffIDs = { 13165, 14318, 14319, 14320, 14321, 14322, 25296, 13163, 13161, 1299445, 1299446, 1299447,
            20043, 20190, 5118, 13159 } },
        -- Talent.
        { key = "trueshot_aura", class = "HUNTER", name = "Trueshot Aura", kind = "buff", defaultOn = true,
          members = {
            { key = "trueshot", name = "Trueshot Aura", ranks = { 1299346, 1299348, 19506, 20905, 20906 } },
          },
          buffIDs = { 1299346, 1299348, 19506, 20905, 20906 } },
        -- Salvation, Sanctuary and Light do not exist on Forever.
        { key = "paladin_blessing", class = "PALADIN", name = "Blessing", kind = "buff", defaultOn = true,
          members = {
            { key = "might", name = "Blessing of Might", ranks = { 19740, 19834, 19835, 19836, 19837, 19838, 25291 },
              group = { 25782, 25916 }, groupName = "Greater Blessing of Might", groupReagent = { [25782] = 21177, [25916] = 21177 } },
            { key = "wisdom", name = "Blessing of Wisdom", ranks = { 19742, 19850, 19852, 19853, 19854, 25290 },
              group = { 25894, 25918 }, groupName = "Greater Blessing of Wisdom", groupReagent = { [25894] = 21177, [25918] = 21177 } },
            { key = "kings", name = "Blessing of Kings", ranks = { 20217 },
              group = { 25898 }, groupName = "Greater Blessing of Kings", groupReagent = { [25898] = 21177 } },
          },
          buffIDs = { 19740, 19834, 19835, 19836, 19837, 19838, 25291, 25782, 25916, 19742, 19850, 19852, 19853,
            19854, 25290, 25894, 25918, 20217, 25898, 1213408 } },
        -- Threat: tanks only.
        { key = "righteous_fury", class = "PALADIN", name = "Righteous Fury", kind = "buff", defaultOn = false,
          members = {
            { key = "righteous_fury", name = "Righteous Fury", ranks = { 25780 } },
          },
          buffIDs = { 25780 } },
        -- New holy talent: one hour, on one ally at a time.
        { key = "oath_of_light", class = "PALADIN", name = "Oath of Light", kind = "buff", defaultOn = false, onAlly = true,
          members = {
            { key = "oath", name = "Oath of Light", ranks = { 1328548 } },
          },
          buffIDs = { 1328548 } },
        { key = "thorns", class = "DRUID", name = "Thorns", kind = "buff", defaultOn = false,
          members = {
            { key = "thorns", name = "Thorns", ranks = { 467, 782, 1075, 8914, 9756, 9910 } },
          },
          buffIDs = { 467, 782, 1075, 8914, 9756, 9910, 16877, 21335, 21337, 22128, 1236308, 1291338 } },
        -- Talent.
        { key = "moonkin_form", class = "DRUID", name = "Moonkin Form", kind = "form", defaultOn = false,
          members = {
            { key = "moonkin", name = "Moonkin Form", ranks = { 24858 }, formID = 31 },
          },
          buffIDs = { 24858 } },
        { key = "inner_fire", class = "PRIEST", name = "Inner Fire", kind = "buff", defaultOn = true,
          members = {
            { key = "inner_fire", name = "Inner Fire", ranks = { 588, 7128, 602, 1006, 10951, 10952 } },
          },
          buffIDs = { 588, 7128, 602, 1006, 10951, 10952 } },
        -- Undead priests.
        { key = "touch_of_weakness", class = "PRIEST", name = "Touch of Weakness", kind = "buff", defaultOn = false,
          members = {
            { key = "touch", name = "Touch of Weakness", ranks = { 2652, 19261, 19262, 19264, 19265, 19266 } },
          },
          buffIDs = { 2652, 19261, 19262, 19264, 19265, 19266 } },
        -- Troll priests.
        { key = "shadowguard", class = "PRIEST", name = "Shadowguard", kind = "buff", defaultOn = false,
          members = {
            { key = "shadowguard", name = "Shadowguard", ranks = { 18137, 19308, 19309, 19310, 19311, 19312 } },
          },
          buffIDs = { 18137, 19308, 19309, 19310, 19311, 19312 } },
        -- Talent. The aura is 25228; it lasts while the demon is out.
        { key = "soul_link", class = "WARLOCK", name = "Soul Link", kind = "buff", defaultOn = false, needsPet = true,
          members = {
            { key = "soul_link", name = "Soul Link", ranks = { 19028 } },
          },
          buffIDs = { 19028, 25228 } },
        -- One is always up, so it only means something against a stance the player picks.
        { key = "warrior_stance", class = "WARRIOR", name = "Stance", kind = "form", defaultOn = false, needsChoice = true,
          members = {
            { key = "battle", name = "Battle Stance", ranks = { 2457 }, formID = 17 },
            { key = "defensive", name = "Defensive Stance", ranks = { 71 }, formID = 18 },
            { key = "berserker", name = "Berserker Stance", ranks = { 2458 }, formID = 19 },
          },
          buffIDs = { 2457, 71, 2458 } },
    },

    -- Lowest target level each rank takes. The client tables hold no such number: this is the classic rule, the
    -- rank's own spell level (SpellLevels) minus 10. Battle Shout is cast on nobody, so it is not listed.
    targetLevel = {
        -- Mark of the Wild
        [1126] = 1, [5232] = 1, [6756] = 10, [5234] = 20, [8907] = 30, [9884] = 40, [9885] = 50,
        -- Gift of the Wild
        [21849] = 40, [21850] = 50,
        -- Power Word: Fortitude
        [1243] = 1, [1244] = 2, [1245] = 14, [2791] = 26, [10937] = 38, [10938] = 50,
        -- Prayer of Fortitude
        [21562] = 38, [21564] = 50,
        -- Arcane Intellect
        [1459] = 1, [1460] = 4, [1461] = 18, [10156] = 32, [10157] = 46,
        -- Arcane Brilliance
        [23028] = 46,
        -- Divine Spirit
        [14752] = 20, [14818] = 30, [14819] = 40, [27841] = 50,
        -- Prayer of Spirit
        [27681] = 50,
        -- Shadow Protection
        [976] = 20, [10957] = 32, [10958] = 46,
        -- Prayer of Shadow Protection
        [27683] = 46,
        -- Blessing of Might
        [19740] = 1, [19834] = 2, [19835] = 12, [19836] = 22, [19837] = 32, [19838] = 42, [25291] = 50,
        -- Greater Blessing of Might
        [25782] = 42, [25916] = 50,
        -- Blessing of Wisdom
        [19742] = 4, [19850] = 14, [19852] = 24, [19853] = 34, [19854] = 44, [25290] = 50,
        -- Greater Blessing of Wisdom
        [25894] = 44, [25918] = 50,
        -- Blessing of Kings
        [20217] = 10,
        -- Greater Blessing of Kings
        [25898] = 50,
        -- Thorns
        [467] = 1, [782] = 4, [1075] = 14, [8914] = 24, [9756] = 34, [9910] = 44,
    },

    -- Temporary weapon enchant ID to what put it there: a shaman imbue (its settings key), "totem" (Windfury and
    -- Flametongue Totem pulses, gone 10 seconds after leaving the totem) or "item" (poisons, stones, oils, scrolls).
    weaponEnchants = {
        [29] = "rockbiter", [6] = "rockbiter", [1] = "rockbiter", [503] = "rockbiter", [1663] = "rockbiter",
        [683] = "rockbiter", [1664] = "rockbiter",
        [5] = "flametongue", [4] = "flametongue", [3] = "flametongue", [523] = "flametongue", [1665] = "flametongue",
        [1666] = "flametongue",
        [2] = "frostbrand", [12] = "frostbrand", [524] = "frostbrand", [1667] = "frostbrand", [1668] = "frostbrand",
        [283] = "windfury", [284] = "windfury", [525] = "windfury", [1669] = "windfury",
        [124] = "totem", [285] = "totem", [543] = "totem", [563] = "totem", [564] = "totem", [1683] = "totem",
        [1783] = "totem",
        -- Poisons.
        [625] = "item", [624] = "item", [623] = "item", [325] = "item", [324] = "item", [323] = "item",
        [2630] = "item", [627] = "item", [626] = "item", [8] = "item", [7] = "item", [706] = "item", [705] = "item",
        [704] = "item", [703] = "item", [603] = "item", [22] = "item", [643] = "item", [23] = "item",
        [35] = "item",
        -- Stones and oils.
        [2506] = "item", [1643] = "item", [1703] = "item", [2628] = "item", [2629] = "item", [25] = "item",
        [26] = "item", [483] = "item", [14] = "item", [13] = "item", [40] = "item", [484] = "item", [21] = "item",
        [20] = "item", [19] = "item", [2627] = "item", [2626] = "item", [2623] = "item", [2625] = "item",
        [2624] = "item", [2684] = "item", [2685] = "item",
        -- Warlock firestones and spellstones, "Scroll of Imbue ...".
        [1803] = "item", [1823] = "item", [1824] = "item", [1825] = "item", [8059] = "item", [8060] = "item",
        [8061] = "item", [8700] = "item", [8698] = "item", [8709] = "item", [8708] = "item", [8706] = "item",
        [8710] = "item", [8707] = "item", [8711] = "item", [8712] = "item", [8714] = "item", [8713] = "item",
        [8715] = "item", [8716] = "item", [8717] = "item", [8718] = "item",
    },

    -- Item ID to the level it asks for (0: none), for the flask, weapon and food lists of KUIAuraReminders.lua.
    itemLevels = {
        -- Flasks.
        [13510] = 50, [13512] = 50, [13511] = 50, [13513] = 50, [274273] = 55, [274274] = 55, [274275] = 55,
        [274276] = 55,
        -- Weapon items.
        [8928] = 60, [8927] = 52, [8926] = 44, [6950] = 36, [6949] = 28, [6947] = 20, [20844] = 60, [8985] = 54,
        [8984] = 46, [2893] = 38, [2892] = 30, [10922] = 56, [10921] = 48, [10920] = 40, [10918] = 32, [3776] = 50,
        [3775] = 20, [9186] = 52, [6951] = 38, [5237] = 24, [18262] = 50, [12404] = 35, [12643] = 35, [20749] = 45,
        [20748] = 45, [3824] = 24, [3829] = 30, [7964] = 25, [2871] = 15, [2863] = 5, [2862] = 1, [7965] = 25,
        [3241] = 15, [3240] = 5, [3239] = 1, [20750] = 40, [20746] = 30, [20744] = 5, [20747] = 40, [20745] = 20,
        [23122] = 50, [23123] = 50,
        -- Warlock stones and "Scroll of Imbue ..." items.
        [1254] = 0, [13699] = 0, [13700] = 0, [13701] = 0, [5522] = 0, [13602] = 0, [13603] = 0,
        [274947] = 5, [275067] = 5, [277485] = 16, [277486] = 16, [277487] = 16, [277488] = 16, [277489] = 16,
        [277494] = 25, [277495] = 25, [277496] = 25, [277497] = 25, [277498] = 25, [277500] = 46, [277501] = 46,
        [277502] = 46,
        -- Food.
        [238637] = 55, [238638] = 55, [238639] = 55, [13933] = 45, [13934] = 45, [13935] = 45, [20452] = 45,
        [249870] = 45, [249876] = 45, [250066] = 45, [250067] = 45, [250068] = 45, [250069] = 45, [250070] = 45,
        [250071] = 45, [250072] = 45, [250075] = 45, [250081] = 45, [16971] = 40, [6887] = 35, [12212] = 35,
        [12218] = 35, [13927] = 35, [13928] = 35, [13929] = 35, [13931] = 35, [13932] = 35, [16766] = 35,
        [17222] = 35, [18045] = 35, [18254] = 35, [249869] = 35, [249875] = 35, [250065] = 35, [250076] = 35,
        [286152] = 35, [21217] = 30, [3728] = 25, [4457] = 25, [6038] = 25, [8364] = 25, [12215] = 25, [12216] = 25,
        [13851] = 25, [20074] = 25, [249868] = 25, [249874] = 25, [250073] = 25, [250074] = 25, [250078] = 25,
        [274971] = 25, [274976] = 25, [1017] = 15, [2685] = 15, [3664] = 15, [3665] = 15, [3666] = 15, [3727] = 15,
        [3729] = 15, [5480] = 15, [5527] = 15, [12209] = 15, [12210] = 15, [12214] = 15, [249867] = 15, [249873] = 15,
        [21072] = 10, [724] = 5, [1082] = 5, [2683] = 5, [2684] = 5, [2687] = 5, [3220] = 5, [3662] = 5, [3726] = 5,
        [4592] = 5, [5095] = 5, [5479] = 5, [5526] = 5, [12213] = 5, [249866] = 5, [249872] = 5, [250077] = 5,
        [250080] = 5, [263509] = 5, [263512] = 5, [787] = 1, [2680] = 1, [2681] = 1, [2682] = 1, [2888] = 1,
        [3663] = 1, [5472] = 1, [5474] = 1, [5477] = 1, [5525] = 1, [6290] = 1, [6888] = 1, [6890] = 1, [7806] = 1,
        [7807] = 1, [7808] = 1, [12224] = 1, [17197] = 1, [17198] = 1, [206177] = 1, [249865] = 1, [249871] = 1,
        [250079] = 1, [11584] = 0,
    },
}
