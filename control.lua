local TOTAL_PAGES = 10
local MAX_SLOTS = 3

local function read_slot(player, page, slot_idx)
	local slot = player.get_quick_bar_slot(page, slot_idx)
	if not slot then return nil end

	if slot.type == "filter" and slot.filter then
		return {
			type = "filter",
			filter = {
				name = slot.filter.name,
				quality = slot.filter.quality or "normal",
				comparator = slot.filter.comparator
			}
		}
	end

	-- Preserve non-filter slots (blueprints/records, spidertron remotes, specific items)
	return { raw = slot }
end

local function write_slot(player, page, slot_idx, cached)
	if not cached then
		player.set_quick_bar_slot(page, slot_idx, nil)
		return
	end

	if cached.type == "filter" then
		player.set_quick_bar_slot(page, slot_idx, cached)
	elseif cached.raw then
		player.set_quick_bar_slot(page, slot_idx, cached.raw)
	end
end

local function slots_equal(a, b)
	if a == nil and b == nil then return true end
	if a == nil or b == nil then return false end
	if a.type == "filter" and b.type == "filter" then
		return a.filter.name == b.filter.name
			and a.filter.quality == b.filter.quality
			and a.filter.comparator == b.filter.comparator
	end
	if a.raw and b.raw then
		return a.raw.type == b.raw.type
			and a.raw.record == b.raw.record
			and a.raw.item == b.raw.item
	end
	return false
end

-- Returns true if the player is holding any item, ghost, or blueprint/planner
local function is_holding_anything(player)
	local stack = player.cursor_stack
	if stack and stack.valid_for_read then return true end
	if player.cursor_ghost ~= nil then return true end
	if player.cursor_record ~= nil then return true end
	return false
end

local function cache_quickbar(player)
	storage.quickbar_cache = storage.quickbar_cache or {}
	local width = player.quick_bar_width or 10
	local cache = {}

	for page = 1, TOTAL_PAGES do
		cache[page] = {}
		for slot_idx = 1, width do
			cache[page][slot_idx] = read_slot(player, page, slot_idx)
		end
	end

	storage.quickbar_cache[player.index] = cache
end

local function set_player_cursor_to_quickbar(player, page, slot_idx)
	local slot = player.get_quick_bar_slot(page, slot_idx)
	if not slot or slot.type ~= "filter" or not slot.filter or not slot.filter.name then
		return
	end

	player.clear_cursor()

	local item = { name = slot.filter.name, quality = slot.filter.quality }

	local player_inventory = player.get_main_inventory()
	if player_inventory then
		local stack = player_inventory.find_item_stack(item)
		if stack and player.cursor_stack then
			player.cursor_stack.swap_stack(stack)
			return
		end
	end

	player.cursor_ghost = item
end

script.on_init(function()
	storage.slot = 1
	for _, player in pairs(game.players) do
		cache_quickbar(player)
	end
end)

script.on_configuration_changed(function()
	for _, player in pairs(game.players) do
		cache_quickbar(player)
	end
end)

script.on_event(defines.events.on_player_created, function(event)
	local player = game.get_player(event.player_index)
	if player then
		cache_quickbar(player)
	end
end)

script.on_event(defines.events.on_player_set_quick_bar_slot, function(event)
	local player = game.get_player(event.player_index)
	if not player then return end

	storage.quickbar_cache = storage.quickbar_cache or {}
	local old_cache = storage.quickbar_cache[player.index]
	local width = player.quick_bar_width or 10

	if not old_cache then
		cache_quickbar(player)
		return
	end

	local holding = is_holding_anything(player)

	for page = 1, TOTAL_PAGES do
		old_cache[page] = old_cache[page] or {}
		for slot_idx = 1, width do
			local old_slot = old_cache[page][slot_idx]
			local new_slot = read_slot(player, page, slot_idx)

			if not slots_equal(old_slot, new_slot) then
				if old_slot ~= nil and new_slot ~= nil then
					-- Slot B was about to be overwritten: restore Slot B
					write_slot(player, page, slot_idx, old_slot)
					set_player_cursor_to_quickbar(player, page, slot_idx)
				elseif old_slot ~= nil and new_slot == nil then
					if holding then
						-- Slot A was cleared during a hotbar-to-hotbar switch while holding an item: restore Slot A
						write_slot(player, page, slot_idx, old_slot)
					else
						-- Cursor is empty, so this was a genuine middle-click clear: allow it
						old_cache[page][slot_idx] = nil
					end
				else
					-- Empty slot was given a new filter: allow it
					old_cache[page][slot_idx] = new_slot
				end
			end
		end
	end
end)

script.on_event("my-quicksave-trigger", function(event)
	storage.slot = storage.slot or 1
	-- TODO: add UI popup to choose save name
	local save_name = "quicksave-" .. storage.slot

	if game.is_multiplayer() then
		game.server_save(save_name)
	else
		game.auto_save(save_name)
	end

	storage.slot = (storage.slot % MAX_SLOTS) + 1
end)
