local timer = 0
local last_announced = -1
local mobs_list = {}
local player_mob = {}

minetest.register_on_mods_loaded(function()
	for name, def in pairs(minetest.registered_entities) do
		if def.mesh and def.textures and (
			name:find("^mobs_mc:") or
			def._cmi_is_mob or
			def.type == "monster" or
			def.type == "animal"
		) then
			-- On exclut les objets qui ne sont pas des créatures (boules de feu, flèches, etc.)
			if not name:find("fireball") and not name:find("arrow") and not name:find("item") then
				table.insert(mobs_list, name)
			end
		end
	end
end)


local function apply_powers(player, mob_name)
	local name = player:get_player_name()
	player_mob[name] = mob_name:lower()
	local m = player_mob[name]

	-- Réinitialisation par défaut
	player:set_physics_override({speed = 1, jump = 1, gravity = 1})
	player:set_properties({collisionbox = {-0.3, 0.0, -0.3, 0.3, 1.7, 0.3}, eye_height = 1.62, hp_max = 20})
	if player:get_hp() > 20 then player:set_hp(20) end

	if m:find("bat") or m:find("chicken") or m:find("blaze") or m:find("parrot") or m:find("bee") or m:find("dragon") then
		player:set_physics_override({speed = 1.3, jump = 1.8, gravity = 0.25})
		minetest.chat_send_player(name, "Pouvoir : Chute lente & super-planeur !")
	elseif m:find("enderman") or m:find("spider") or m:find("rabbit") then
		player:set_physics_override({speed = 1.9, jump = 1.8, gravity = 1})
		minetest.chat_send_player(name, "Pouvoir : Super-vitesse & saut géant !")
	elseif m:find("golem") then
		player:set_physics_override({speed = 0.8, jump = 1.1, gravity = 1})
		player:set_properties({hp_max = 40})
		player:set_hp(40)
		minetest.chat_send_player(name, "Pouvoir : Tank (20 cœurs / 40 PV) !")
	elseif m:find("creeper") then
		minetest.chat_send_player(name, "Pouvoir : Tape /boom dans le chat pour exploser !")
	elseif m:find("pig") or m:find("sheep") or m:find("cow") then
		player:set_properties({collisionbox = {-0.3, 0.0, -0.3, 0.3, 0.9, 0.3}, eye_height = 0.8})
		minetest.chat_send_player(name, "Pouvoir : Petite taille (passe sous 1 bloc) !")
	end
end

local function morph_all()
	if #mobs_list == 0 then return end
	for _, player in ipairs(minetest.get_connected_players()) do
		local mob_name = mobs_list[math.random(#mobs_list)]
		local def = minetest.registered_entities[mob_name]
		if def and def.mesh and def.textures then
			player:set_properties({
				visual = "mesh",
				mesh = def.mesh,
				textures = def.textures,
				visual_size = def.visual_size or {x = 1, y = 1},
			})
			minetest.chat_send_player(player:get_player_name(), "Transformation en : " .. mob_name)
			apply_powers(player, mob_name)
		end
	end
end

minetest.register_globalstep(function(dtime)
	timer = timer + dtime
	local remaining = math.ceil(120 - timer)

	if remaining ~= last_announced and remaining > 0 then
		if remaining == 30 or remaining == 10 or remaining <= 5 then
			minetest.chat_send_all("Changement de mob dans " .. remaining .. "s !")
			last_announced = remaining
		end
	end

	if timer >= 120 then
		timer = 0
		last_announced = -1
		morph_all()
	end
end)

minetest.register_chatcommand("morphnow", {
	description = "Force une transformation aléatoire tout de suite",
	func = function()
		timer = 0
		last_announced = -1
		morph_all()
	end
})

minetest.register_chatcommand("boom", {
	description = "Explosion du Creeper",
	func = function(name)
		if player_mob[name] and player_mob[name]:find("creeper") then
			local player = minetest.get_player_by_name(name)
			if player and minetest.global_exists("mcl_explosions") then
				mcl_explosions.explode(player:get_pos(), 3, {drop_chance = 1})
			end
		else
			minetest.chat_send_player(name, "Tu dois être un Creeper pour utiliser /boom !")
		end
	end
})
