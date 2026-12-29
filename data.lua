require("Prototypes.Loader")

local woodSmelting = {
	type = "recipe",
	name = "wood-smelting",
	categories = { "smelting" },
	icon = "__My-Mod__/graphics/icon/Wood Smelting.png",
	ingredients = { { type = "item", name = "wood", amount = 5 } },
	results = { { type = "item", name = "coal", amount = 2 } }
}

local quicksave_hotkey = {
	type = "custom-input",
	name = "my-quicksave-trigger",
	key_sequence = "CONTROL + S",
	consuming = "none"
}

data:extend({ woodSmelting, quicksave_hotkey })
