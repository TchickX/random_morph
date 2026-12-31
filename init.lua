local timer = 0
local last_announced = -1
local player_mob = {}
local player_powers = {}

-- Détection de TOUS les vrais mobs (Mineclonia, Zombies4Test, Mobs Redo...) sans les objets posés au sol
local function get_mobs()
	local list = {}
	local ignored = {
		"fireball", "arrow", "item", "falling", "wither_skull", "boat", "minecart",
		"tnt", "xp_orb", "painting", "itemframe", "armor_stand", "leash", "lightning",
		"eye_of_ender", "ender_pearl", "snowball", "egg", "potion", "trident",
		"fishing_bobber", "spider_eye", "dropped", "entity", "bone", "orb"
	}
	for name, def in pairs(minetest.registered_entities) do
		local props = def.initial_properties or def
		local mesh = props.mesh or def.mesh
		local textures = props.textures or def.textures or def.texture_list
		if mesh and textures then
			local skip = false
			local low = name:lower()
			for _, word in ipairs(ignored) do
				if low:find(word) then
					skip = true
					break
				end
			end
			if not skip then
				table.insert(list, name)
			end
		end
	end
	return list
end

local function extract_textures(raw_tex)
	local base = "character.png"
	if type(raw_tex) == "string" then
		base = raw_tex
	elseif type(raw_tex) == "table" then
		if type(raw_tex[1]) == "table" and type(raw_tex[1][1]) == "string" then
			base = raw_tex[1][1]
		elseif type(raw_tex[1]) == "string" then
			base = raw_tex[1]
		end
	end
	return {base, "blank.png", "blank.png"}
end

local function apply_powers(player, mob_name)
	local name = player:get_player_name()
	local m = mob_name:lower()
	player_mob[name] = m
	player_powers[name] = {}

	-- Réinitialisation propre avant chaque transformation
	player:set_physics_override({speed = 1, jump = 1, gravity = 1})
	player:set_properties({collisionbox = {-0.3, 0.0, -0.3, 0.3, 1.7, 0.3}, eye_height = 1.62, hp_max = 20})
	if player:get_hp() > 20 then player:set_hp(20) end

	-- 1. Immunité au feu / lave
	if m:find("blaze") or m:find("magma") or m:find("strider") or m:find("ghast") or m:find("piglin") then
		player_powers[name].fire_immune = true
	end

	-- 2. Pouvoirs aquatiques (Respiration sous l'eau & nage rapide)
	if m:find("squid") or m:find("guardian") or m:find("salmon") or m:find("cod") or m:find("dolphin") or m:find("axolotl") or m:find("turtle") or m:find("drowned") or m:find("pufferfish") or m:find("tropical") then
		player_powers[name].water_breath = true
		player:set_physics_override({speed = 1.6, jump = 1.3, gravity = 0.6})
		minetest.chat_send_player(name, "Pouvoir : Respiration sous l'eau & nage rapide !")
		return
	end

	-- 3. Créatures volantes / Planeurs
	if m:find("bat") or m:find("chicken") or m:find("blaze") or m:find("parrot") or m:find("bee") or m:find("dragon") or m:find("ghast") or m:find("phantom") or m:find("vex") or m:find("allay") then
		player:set_physics_override({speed = 1.4, jump = 1.9, gravity = 0.2})
		minetest.chat_send_player(name, "Pouvoir : Planeur & chute lente" .. (player_powers[name].fire_immune and " + Immunité au feu !" or " !"))
	-- 4. Créatures ultra-rapides
	elseif m:find("enderman") or m:find("spider") or m:find("rabbit") or m:find("wolf") or m:find("ocelot") or m:find("cat") or m:find("fox") or m:find("horse") or m:find("strider") then
		player:set_physics_override({speed = 2.0, jump = 1.8, gravity = 1})
		minetest.chat_send_player(name, "Pouvoir : Super-vitesse & saut géant !")
	-- 5. Tanks / Colosse (40 PV)
	elseif m:find("golem") or m:find("ravager") or m:find("warden") or m:find("wither") or m:find("hoglin") or m:find("zoglin") then
		player:set_physics_override({speed = 0.85, jump = 1.1, gravity = 1})
		player:set_properties({hp_max = 40})
		player:set_hp(40)
		minetest.chat_send_player(name, "Pouvoir : Colosse (20 cœurs / 40 PV) !")
	-- 6. Creeper
	elseif m:find("creeper") then
		minetest.chat_send_player(name, "Pouvoir : Tape /boom dans le chat pour exploser !")
	-- 7. Petites créatures (1 bloc de haut)
	elseif m:find("pig") or m:find("sheep") or m:find("cow") or m:find("silverfish") or m:find("endermite") or m:find("slime") then
		player:set_properties({collisionbox = {-0.3, 0.0, -0.3, 0.3, 0.9, 0.3}, eye_height = 0.8})
		minetest.chat_send_player(name, "Pouvoir : Petite taille (passe sous 1 bloc) !")
	-- 8. Zombies & Squelettes
	elseif m:find("zombie") or m:find("skeleton") or m:find("husk") or m:find("stray") then
		player:set_physics_override({speed = 1.35, jump = 1.2, gravity = 1})
		minetest.chat_send_player(name, "Pouvoir : Vitesse de horde !")
	else
		minetest.chat_send_player(name, "Pouvoir : Camouflage parfait !")
	end
end

-- Gestion des dégâts et immunités
minetest.register_on_player_hpchange(function(player, hp_change, reason)
	local name = player:get_player_name()
	local powers = player_powers[name]
	if powers and hp_change < 0 then
		if powers.fire_immune and (reason.type == "node_damage" or reason.type == "lava" or reason.type == "fire") then
			return 0
		end
		if powers.water_breath and reason.type == "drown" then
			return 0
		end
	end
	return hp_change
end, true)

local function morph_all()
	local mobs_list = get_mobs()
	if #mobs_list == 0 then
		minetest.chat_send_all("Erreur : 0 mob trouvé.")
		return
	end
	for _, player in ipairs(minetest.get_connected_players()) do
		local pname = player:get_player_name()
		local mob_name = mobs_list[math.random(#mobs_list)]
		local def = minetest.registered_entities[mob_name]
		if def then
			local props = def.initial_properties or def
			local mesh = props.mesh or def.mesh
			local tex = extract_textures(props.textures or def.textures or def.texture_list)
			local vsize = props.visual_size or def.visual_size or {x = 1, y = 1}

			-- Petit saut automatique pour éviter de rester coincé dans le sol
			local pos = player:get_pos()
			if pos then
				pos.y = pos.y + 0.5
				player:set_pos(pos)
			end

			pcall(function()
				player:set_properties({
					visual = "mesh",
					mesh = mesh,
					textures = tex,
					visual_size = vsize,
				})
			end)

			minetest.chat_send_player(pname, "Transformation en : " .. mob_name)
			apply_powers(player, mob_name)
		end
	end
end

minetest.register_globalstep(function(dtime)
	timer = timer + dtime
	local remaining = math.ceil(120 - timer)

	-- Maintien de l'air sous l'eau pour les créatures aquatiques
	for _, player in ipairs(minetest.get_connected_players()) do
		local name = player:get_player_name()
		if player_powers[name] and player_powers[name].water_breath then
			if player:get_breath() < 10 then
				player:set_breath(10)
			end
		end
	end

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

-- Empêche Mineclonia de faire bugger votre modèle 3D quand vous prenez un coup
if minetest.global_exists("mcl_player") and mcl_player.player_set_textures then
	local old_set_textures = mcl_player.player_set_textures
	mcl_player.player_set_textures = function(player, textures)
		local name = player and player:get_player_name()
		if name and player_mob[name] then
			return
		end
		return old_set_textures(player, textures)
	end
end
