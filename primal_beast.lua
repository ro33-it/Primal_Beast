-- Primal Beast Pro v1.0.0 for Umbrella API v2.0
-- Menu path: Heroes -> Hero List -> Primal Beast Pro
-- Trample 140u Step-Distance Orbit/Zig-Zag Abuse, Smart Onslaught Prediction & Auto-Release,
-- Uproar 5-Stack & Aghanim Scepter Break Wave, Pre-Pulverize BKB/Shiva/Blade Mail + Shard Rock Throw Chain,
-- Full Item Synergy, Escape, Wave Clear, World Visuals & GitHub Auto-Updater

local qLocalization = (function()
	local lib = {}

	local state = {
		lang = (Menu and type(Menu.Find) == "function") and Menu.Find("SettingsHidden", "", "", "", "Main", "Language") or nil,
		instances = {},
	}

	local setters = {
		ToolTip = "tooltip",
	}

	local helpers = {}

	function helpers.resolve(root, path)
		for key in path:gmatch("[^.]+") do
			if type(root) ~= "table" then
				return nil
			end
			root = root[key]
		end
		return root
	end

	function helpers.is_object(value)
		return type(value) == "table" or type(value) == "userdata"
	end

	function helpers.has_method(object, name)
		return helpers.is_object(object) and type(object[name]) == "function"
	end

	function helpers.is_menu_object(value)
		return helpers.has_method(value, "Name") and helpers.has_method(value, "Type")
	end

	function helpers.is_list(value)
		if type(value) ~= "table" or #value == 0 then
			return false
		end
		for i = 1, #value do
			if type(value[i]) ~= "string" then
				return false
			end
		end
		return true
	end

	function helpers.is_indexed_list(object)
		return helpers.has_method(object, "List") and not helpers.has_method(object, "ListEnabled")
	end

	function lib.new(translations)
		local languages = {}
		if state.lang and type(state.lang.List) == "function" then
			for i, name in ipairs(state.lang:List() or {}) do
				local code = name:match("%a+")
				if code and translations[code] then
					languages[i - 1] = code
				end
			end
		end

		local localization = {
			translations = translations,
			languages = languages,
			objects = {},
		}

		local methods = {}

		function methods.get_language(language_index)
			if language_index == nil and state.lang and type(state.lang.Get) == "function" then
				language_index = state.lang:Get()
			end
			if language_index ~= nil and localization.languages[language_index] then
				return localization.languages[language_index]
			end
			if Steam and type(Steam.GetGameLanguage) == "function" then
				local gl = Steam.GetGameLanguage()
				if type(gl) == "string" and gl:lower():find("rus", 1, true) and translations.ru then
					return "ru"
				end
			end
			return "en"
		end

		function methods.localize(path, language_index)
			if type(path) ~= "string" then
				return path
			end
			local language = methods.get_language(language_index)
			return helpers.resolve(localization.translations[language], path)
				or helpers.resolve(localization.translations.en, path)
				or path
		end

		function methods.has(path)
			if type(path) ~= "string" then
				return false
			end
			return helpers.resolve(localization.translations.en, path) ~= nil
				or helpers.resolve(localization.translations[methods.get_language()], path) ~= nil
		end

		function methods.localize_items(items, language_index)
			local result, localized = {}, false
			for i = 1, #items do
				local value = items[i]
				if methods.has(value) then
					result[i] = methods.localize(value, language_index)
					localized = true
				else
					result[i] = value
				end
			end
			return result, localized
		end

		function methods.apply(object, kind, path, language_index)
			if kind == "label" then
				object:ForceLocalization(methods.localize(path, language_index))
			elseif kind == "tooltip" then
				object:ToolTip(methods.localize(path, language_index))
			elseif kind == "items" then
				local value = object:Get()
				object:Update((methods.localize_items(path, language_index)))
				object:Set(value)
			end
		end

		function methods.track(object, kind, path, apply_now)
			local record = localization.objects[object]
			if record == nil then
				record = {}
				localization.objects[object] = record
			end
			record[kind] = path
			if apply_now then
				methods.apply(object, kind, path)
			end
		end

		function methods.register(object, path)
			if not methods.has(path) or not helpers.has_method(object, "ForceLocalization") then
				return
			end
			methods.track(object, "label", path, true)
		end

		function methods.update(language_index)
			for object, record in pairs(localization.objects) do
				for kind, path in pairs(record) do
					methods.apply(object, kind, path, language_index)
				end
			end
		end

		function methods.wrap(target, bind_self)
			if not helpers.is_object(target) then
				return target
			end

			local proxy
			proxy = setmetatable({}, {
				__index = function(_, key)
					local member = target[key]
					if type(member) ~= "function" then
						return member
					end

					return function(...)
						local args = table.pack(...)

						if bind_self and args[1] == proxy then
							table.remove(args, 1)
							args.n = args.n - 1
						end

						if key == "Switch" and args.n < 2 then
							args[2] = false
							args.n = 2
						end

						local name_path, item_paths

						if setters[key] then
							if methods.has(args[1]) then
								methods.track(target, setters[key], args[1], false)
								args[1] = methods.localize(args[1])
							end
						else
							local name_index = bind_self and 1 or args.n
							if methods.has(args[name_index]) then
								name_path = args[name_index]
							end

							local items_index
							if key == "Combo" then
								items_index = 2
							elseif key == "Update" and helpers.is_indexed_list(target) then
								items_index = 1
							end

							if items_index ~= nil and helpers.is_list(args[items_index]) then
								local items, localized = methods.localize_items(args[items_index])
								if localized then
									item_paths = args[items_index]
									args[items_index] = items
								end
							end
						end

						local results
						if bind_self then
							results = table.pack(member(target, table.unpack(args, 1, args.n)))
						else
							results = table.pack(member(table.unpack(args, 1, args.n)))
						end

						for i = 1, results.n do
							local result = results[i]
							if helpers.is_menu_object(result) then
								if name_path then
									methods.register(result, name_path)
								end
								if item_paths then
									methods.track(result, "items", item_paths, false)
									item_paths = nil
								end
								results[i] = methods.wrap(result, true)
							end
						end

						if item_paths then
							methods.track(target, "items", item_paths, false)
						end

						return table.unpack(results, 1, results.n)
					end
				end,

				__newindex = function(_, key, value)
					target[key] = value
				end,
			})

			return proxy
		end

		state.instances[methods] = true

		return {
			GetLanguage = methods.get_language,
			Get = methods.localize,
			Localize = methods.localize,
			Update = methods.update,
			Register = methods.register,
			Wrap = methods.wrap,
			WrapLibrary = function(library)
				return methods.wrap(library, false)
			end,
		}
	end

	if state.lang and type(state.lang.SetCallback) == "function" then
		state.lang:SetCallback(function(this)
			local language_index = this:Get()
			for methods in pairs(state.instances) do
				methods.update(language_index)
			end
		end, true)
	end

	return lib
end)()

local localization = qLocalization.new({
	en = {
		-- Groups
		pbp_group_combo = "Core & Keybinds",
		pbp_group_items = "Items & Priority",
		pbp_group_neutrals = "Neutral Items",
		pbp_group_escape = "Escape Settings",
		pbp_group_update = "Auto Update",
		pbp_group_trample = "Trample Orbit & Abuse",
		pbp_group_onslaught = "Smart Onslaught",
		pbp_group_uproar = "Smart Uproar & Aghanim",
		pbp_group_auto = "Auto Killsteal & Interrupt",
		pbp_group_visuals = "World Visuals",
		pbp_group_target = "Target Selection",
		pbp_group_units = "Units Controller",
		pbp_group_hitrun = "Hit and Run",
		pbp_group_hud_ind = "Item Indicators",

		-- Auto Update
		pbp_upd_mode = "Mode",
		pbp_upd_mode_tip = "Ask: shows update card. Auto: installs silently in main menu. Off: manual check only.",
		pbp_upd_m_ask = "Ask me",
		pbp_upd_m_auto = "Auto",
		pbp_upd_m_off = "Off",
		pbp_upd_status_lbl = "v1.1.0",
		pbp_upd_check = "Check / Update",
		pbp_upd_check_tip = "Check GitHub for a newer version.",
		pbp_upd_changelog = "What's New",
		pbp_upd_changelog_tip = "Show changelog for the current or new version.",
		pbp_upd_reload = "Reload Scripts",
		pbp_upd_reload_tip = "Reload scripts to apply the downloaded update.",
		pbp_upd_st_idle = "%s (latest)",
		pbp_upd_st_checking = "%s (checking...)",
		pbp_upd_st_downloading = "Downloading %s...",
		pbp_upd_st_avail = "Available: %s",
		pbp_upd_st_ready = "Installed %s (reload)",
		pbp_upd_st_err = "%s (no response)",
		pbp_upd_st_nowrite = "%s (write error)",
		pbp_upd_st_off = "%s (auto off)",
		pbp_upd_st_dup = "%s (duplicates: %d)",
		pbp_upd_card_title = "Primal Beast Pro",
		pbp_upd_card_sub_avail = "Update available",
		pbp_upd_card_sub_done = "Updated",
		pbp_upd_card_sub_cur = "What's new",
		pbp_upd_card_dl = "Downloading update...",
		pbp_upd_card_ready = "Update installed. Reload scripts to apply.",
		pbp_upd_card_fallback = "Stability fixes and improvements.",
		pbp_upd_btn_update = "Update",
		pbp_upd_btn_later = "Later",
		pbp_upd_btn_skip = "Skip",
		pbp_upd_btn_reload = "Reload now",
		pbp_upd_btn_ok = "Got it",
		pbp_upd_toast_ready = "[Primal Beast Pro] Updated to %s! Reloading...",
		pbp_upd_toast_avail = "[Primal Beast Pro] New version %s is available",
		pbp_upd_toast_latest = "[Primal Beast Pro] Already on the latest version (%s)",
		pbp_upd_toast_dedup = "[Primal Beast Pro] Removed %d duplicate file(s), kept primal_beast.lua.",
		pbp_upd_toast_dedup_lock = "[Primal Beast Pro] Found %d duplicate script file(s). Delete extra primal_beast*.lua manually.",

		-- Main / Combo
		pbp_enable = "Enable",
		pbp_enable_tip = "Master switch for Primal Beast Pro.",
		pbp_gear_core = "Timing & Safety",
		pbp_debug = "Debug Log",
		pbp_debug_tip = "Write diagnostic logs for combo and abilities.",
		pbp_manual_pause = "Manual Cast Auto-Pause",
		pbp_manual_pause_tip = "Pause passive automations briefly after a manual ability cast.",
		pbp_fog_combo_time = "Fog Target Memory",
		pbp_fog_combo_time_tip = "Keep tracking a combo target that recently entered Fog of War.",
		pbp_protect_pulverize = "Protect Pulverize Channel",
		pbp_protect_pulverize_tip = "Prevent movement, attacks, Blink, and unsafe items from cancelling Pulverize.",
		pbp_shield_smart = "Smart Shield / Lotus / BKB",
		pbp_shield_smart_tip = "Skip targeted items into active Lotus Orb, Mirror Shield, Counterspell, or BKB.",
		pbp_umbrella_synergy = "Humanizer Queue Synergy",
		pbp_umbrella_synergy_tip = "Balance order queue depth so movement and casts stay responsive.",

		pbp_combo_key = "Combo Key",
		pbp_combo_key_tip = "Hold for full initiation, items, Trample orbit, Pulverize, and Rock Throw.",
		pbp_bind_combo = "Full Combo",
		pbp_combo_q_key = "Combo Key (Onslaught First)",
		pbp_combo_q_key_tip = "Same full combo, but forces starting with Onslaught (Q) first without switching menu settings.",
		pbp_bind_combo_q = "Combo (Q First)",
		pbp_gear_combo = "Combo Behavior",
		pbp_combo_blink_mode = "Blink Mode",
		pbp_combo_blink_mode_tip = "Off: never Blink. Engage: Blink to initiate. Smart: Blink to gap-close or chase.",
		pbp_blink_off = "Off",
		pbp_blink_init = "Engage",
		pbp_blink_smart = "Smart",
		pbp_combo_opener = "Combo Opener",
		pbp_combo_opener_tip = "Choose whether Combo opens with Blink -> Pulverize (saving Onslaught for chain-stun) or opens with Onslaught first.",
		pbp_opener_ult = "Pulverize First (Blink -> R -> Q -> W)",
		pbp_opener_onslaught = "Onslaught First (Q -> Blink/R -> W)",
		pbp_combo_onslaught_mode = "Onslaught in Combo",
		pbp_combo_onslaught_mode_tip = "Control when Combo initiates or chases with Onslaught.",
		pbp_ons_off = "Off",
		pbp_ons_gap = "Gap-Close / Chase",
		pbp_ons_always = "Always in Range",
		pbp_combo_ult_q_extend = "Onslaught after Pulverize (Stun Extend)",
		pbp_combo_ult_q_extend_tip = "After the Pulverize slam, charge the stunned target with Onslaught to extend the stun; Trample starts only after the charge.",
		pbp_combo_trample_overlap = "Onslaught + Trample Combo",
		pbp_combo_trample_overlap_tip = "Activate Trample right before releasing Onslaught for extra Trample hits.",
		pbp_pullback = "Cooldown Pullback",
		pbp_pullback_tip = "While holding Combo with Q/W/R on CD (> 1s), Blink unready, target unkillable and > 30% HP, steps back ~700u (55% away + 45% toward fountain) and re-engages as soon as a spell recovers; yields immediately for 1.5 s on manual orders or S.",
		pbp_combo_rock_chain = "Rock Throw Chain Stun (Shard)",
		pbp_combo_rock_chain_tip = "Automatically throw Rock Throw on fleeing targets or after Pulverize.",
		pbp_combo_pre_bkb = "Pre-Pulverize BKB",
		pbp_combo_pre_bkb_tip = "Activate Black King Bar before Pulverize when threats or enemies are near.",
		pbp_combo_pre_shiva = "Pre-Pulverize Shiva's Guard",
		pbp_combo_pre_shiva_tip = "Activate Shiva's Guard before/during Pulverize.",
		pbp_combo_pre_blademail = "Pre-Pulverize Blade Mail",
		pbp_combo_pre_blademail_tip = "Activate Blade Mail conditionally when a free enemy (<=950) attacks or casts a combat spell (<=700), HP drops >=8% in 600ms, or HP <=60% (excludes Soul Ring window).",
		pbp_combo_bkb_pierce_ult = "Pulverize Through BKB",
		pbp_combo_bkb_pierce_ult_tip = "Allow Pulverize to grab debuff-immune targets for control.",
		pbp_aoe_cluster = "Cluster AoE Aim",
		pbp_aoe_cluster_tip = "Bias Onslaught, Rock Throw, and Blink toward grouped enemies.",
		pbp_combo_onslaught_cancel_btn = "Onslaught Cancel Button",
		pbp_combo_onslaught_cancel_btn_tip = "Shows a clickable cancel button above the item panel while Onslaught is active.",

		pbp_onslaught_key = "Onslaught Aim Key",
		pbp_onslaught_key_tip = "Hold to cast, steer, and auto-release Onslaught at the target.",
		pbp_bind_onslaught = "Onslaught Aim",
		pbp_combo_abilities = "Combo Abilities",
		pbp_combo_abilities_tip = "Select Primal Beast abilities allowed in Combo.",

		-- Items
		pbp_items_enable = "Use Items",
		pbp_items_enable_tip = "Master switch for offensive, defensive, Blink, and Linken-breaker items.",
		pbp_gear_items = "Item Conditions",
		pbp_bkb_enemies = "BKB Min Enemies",
		pbp_bkb_enemies_tip = "Minimum nearby enemies to activate BKB in combat.",
		pbp_bkb_hp = "BKB HP Threshold",
		pbp_bkb_hp_tip = "Activate BKB when HP drops below this %.",
		pbp_self_items_outside = "Defensive Items Outside Combo",
		pbp_self_items_outside_tip = "Allow defensive items to trigger automatically outside Combo.",
		pbp_auto_wand_faerie = "Auto Magic Wand / Stick / Faerie",
		pbp_auto_wand_faerie_tip = "Automatically use Magic Wand, Magic Stick, Holy Locket, or Faerie Fire on low HP.",
		pbp_wand_hp_pct = "Wand / Faerie HP %",
		pbp_hex_no_overlap = "Avoid Disables Overlap",
		pbp_hex_no_overlap_tip = "Do not stack Hex or Abyssal Blade while the target is already disabled.",
		pbp_refresher_min_cd = "Refresher Min Cooldowns",
		pbp_refresher_min_cd_tip = "Minimum spells/items on cooldown before using Refresher Orb.",
		pbp_off_items = "Offensive & Utility Items",
		pbp_off_items_tip = "Drag to reorder priority. Uncheck to disable an item.",
		pbp_self_items = "Defensive & Speed Items",
		pbp_self_items_tip = "Drag to reorder defensive and speed items.",
		pbp_linkens = "Linken's Breakers",
		pbp_linkens_tip = "Priority order for breaking Linken's Sphere.",
		pbp_neutrals_enable = "Use Neutral Items",
		pbp_neutrals_enable_tip = "Enable offensive and defensive neutral items.",
		pbp_gear_neutrals = "Neutral Thresholds",
		pbp_neutral_save_hp = "Neutral Save HP %",
		pbp_fallen_sky_ctrl = "Wait CC for Fallen Sky",
		pbp_fallen_sky_ctrl_tip = "Prefer Fallen Sky on stunned, pulverized, or rooted targets.",
		pbp_neutral_off = "Offensive Neutrals",
		pbp_neutral_def = "Defensive Neutrals",

		-- Escape & Farm
		pbp_escape_key = "Escape Key",
		pbp_escape_key_tip = "Hold to dispel, use defensive/mobility items and neutrals, and dash away with Onslaught.",
		pbp_bind_escape = "Escape",
		pbp_wave_clear_key = "Wave Clear / Farm Key",
		pbp_wave_clear_key_tip = "Hold to farm lane creeps, neutrals, or Roshan using Trample and Uproar.",
		pbp_bind_wave_clear = "Wave Clear",
		pbp_escape_dir = "Escape Direction",
		pbp_escape_dir_tip = "Where Escape directs Blink, Force Staff, and Onslaught.",
		pbp_dir_fountain = "Toward Fountain",
		pbp_dir_cursor = "Toward Cursor",
		pbp_dir_away = "Away from Enemies",
		pbp_escape_items = "Escape Items & Neutrals",
		pbp_escape_items_tip = "Items and neutrals allowed during Escape (drag to prioritize).",
		pbp_escape_onslaught_quick = "Escape Quick-Release Time",
		pbp_escape_onslaught_quick_tip = "Release Escape Onslaught early if an enemy is right behind you.",

		-- Trample Abuse
		pbp_trample_orbit_enable = "Enable Trample Orbit Abuse",
		pbp_trample_orbit_enable_tip = "Move continuously around the target during Trample to maximize proc frequency.",
		pbp_trample_style = "Movement Pattern",
		pbp_trample_style_tip = "Orbit circles the target smoothly; Zig-Zag crosses back and forth; Follow chases ahead.",
		pbp_trample_s_orbit = "Smooth Orbit",
		pbp_trample_s_zigzag = "Wide Zig-Zag",
		pbp_trample_s_follow = "Follow Intercept",
		pbp_trample_auto_phase = "Auto Phase Boots on Trample",
		pbp_trample_auto_phase_tip = "Activate Phase Boots during Trample for extra speed and phasing.",
		pbp_trample_auto_shiva = "Auto Shiva on Trample",
		pbp_trample_auto_shiva_tip = "Activate Shiva's Guard while Trampling nearby targets.",
		pbp_trample_windwaker = "Wind Waker Air-Walk in Trample",
		pbp_trample_windwaker_tip = "Self-cast Wind Waker at low HP while Trample is active so Trample keeps dealing damage safely.",
		pbp_trample_windwaker_hp = "Wind Waker Trample HP %",
		pbp_trample_no_attack = "Suppress Attacks in Trample",
		pbp_trample_no_attack_tip = "Stop right-click attacks while Trample is active so movement does not pause.",
		pbp_trample_no_ult = "Don't Cast Pulverize During Trample",
		pbp_trample_no_ult_tip = "Blocks Pulverize in Combo, Auto Killsteal, and Auto Interrupt while Trample is active.",
		pbp_trample_step_interval = "Zig-Zag Flip Interval",
		pbp_trample_step_interval_tip = "Minimum interval between direction flips in Zig-Zag mode.",

		-- Smart Onslaught
		pbp_onslaught_steer = "Auto-Steer & Intercept",
		pbp_onslaught_steer_tip = "Steer Onslaught windup and charge toward predicted enemy movement.",
		pbp_onslaught_auto_release = "Auto-Release on Hit / Kill",
		pbp_onslaught_auto_release_tip = "Automatically trigger Onslaught Release as soon as range and aim guarantee an impact or kill.",
		pbp_onslaught_min_charge = "Min Charge Time",
		pbp_onslaught_min_charge_tip = "Minimum charge time before auto-releasing (ignored for kills or urgent interrupts).",
		pbp_onslaught_cancel_danger = "Safe Cancel on Invuln",
		pbp_onslaught_cancel_danger_tip = "Cancel Onslaught windup if the target becomes invulnerable or banished.",
		pbp_onslaught_overlap_trample = "Auto Trample Before Release",
		pbp_onslaught_overlap_trample_tip = "Activate Trample right before releasing Onslaught.",
		pbp_onslaught_cliffbrake = "Cliff Brake & Downhill Follow",
		pbp_onslaught_cliffbrake_tip = "Stops Onslaught before cliffs/impassable edges after knockback, steers 65u away from side cliffs, follows downhill knockbacks until Z levels, and lets Trample use native pathfinding across >= 95 drops.",
		pbp_onslaught_multi_line = "Multi-Hit Line Geometry",
		pbp_onslaught_multi_line_tip = "Extends (up to +230, cap 1900) and laterally shifts Onslaught aim to hit more heroes along the charge corridor while keeping the locked target within 120u.",
		pbp_onslaught_multi_shift = "Multi-Hit Lateral Shift",
		pbp_onslaught_multi_shift_tip = "Maximum sideways shift (0-120u) toward the denser enemy group.",

		-- Smart Uproar
		pbp_auto_uproar = "Enable Smart Uproar",
		pbp_auto_uproar_tip = "Activate Uproar at stack thresholds, for Aghanim Break waves, armor saves, or dispels.",
		pbp_uproar_min_stacks = "Auto Cast Min Stacks",
		pbp_uproar_min_stacks_tip = "Use Uproar when reaching these stacks with reachable enemies.",
		pbp_uproar_pre_combo_stacks = "Pre-Burst / Pulverize Stacks",
		pbp_uproar_pre_combo_stacks_tip = "Use Uproar at >= this stack count before Pulverize or Trample.",
		pbp_uproar_scepter_break = "Aghanim Scepter Break Waves",
		pbp_uproar_scepter_break_tip = "Prioritize Aghanim Uproar waves against passive-reliant enemies within reachable wave range.",
		pbp_uproar_save_hp = "Survival Armor HP %",
		pbp_uproar_save_hp_tip = "Use Uproar at low HP in combat for bonus armor.",
		pbp_uproar_dispel = "Auto Dispel (Talent)",
		pbp_uproar_dispel_tip = "Use Uproar to dispel roots and debuffs when the Uproar Dispel talent is learned.",

		-- Auto KS & Interrupt
		pbp_auto_ks = "Auto Killsteal",
		pbp_auto_ks_tip = "Finish low-HP heroes ahead of time using enabled kill tools.",
		pbp_ks_tools = "Killsteal Tools",
		pbp_auto_interrupt = "Auto Interrupt",
		pbp_auto_interrupt_tip = "Interrupt enemy TP scrolls and channeled abilities.",
		pbp_interrupt_tp = "Interrupt TP Scrolls",
		pbp_interrupt_tp_fog = "Interrupt TP in Fog",
		pbp_interrupt_tp_fog_tip = "Interrupt enemy teleports in Fog of War by TP particles or last seen position using Rock Throw or Onslaught.",
		pbp_interrupt_channels = "Interrupt Abilities",
		pbp_interrupt_tools = "Interrupt Tools",

		-- Visuals
		pbp_vis_enable = "Enable World Visuals",
		pbp_vis_enable_tip = "Master switch for world circles, trajectories, and HUD.",
		pbp_vis_onslaught_line = "Onslaught Aim & Reach",
		pbp_vis_onslaught_line_tip = "Show Onslaught aim path, live charge reach, and impact width.",
		pbp_vis_trample_ring = "Trample Radius & Timer",
		pbp_vis_trample_ring_tip = "Draw Trample radius around Primal Beast and remaining timer.",
		pbp_vis_uproar_hud = "Uproar Stacks & Aghanim Ring",
		pbp_vis_uproar_hud_tip = "Show Uproar stacks and Aghanim wave radius.",
		pbp_vis_rock_range = "Rock Throw Range (Shard)",
		pbp_vis_rock_range_tip = "Show min/max Rock Throw range indicator when Shard is owned.",
		pbp_vis_killable = "Killable Badge",
		pbp_vis_killable_tip = "Show KILLABLE badge above enemies lethal to your burst.",
		pbp_vis_status_hud = "Primal Beast Status HUD",
		pbp_vis_status_hud_tip = "Compact status panel near hero showing stacks and active mode.",
		pbp_hud_killable = "KILLABLE",
		pbp_hud_trample = "TRAMPLE",
		pbp_hud_onslaught = "ONSLAUGHT",
		pbp_hud_pulverize = "PULVERIZE",
		pbp_hud_uproar = "UPROAR",
		pbp_badge_on = "ON",
		pbp_badge_off = "OFF",
		pbp_builtin_warn_title = "DISABLE BUILT-IN SCRIPT!",
		pbp_builtin_warn_sub = "Built-in Primal Beast script is ON and conflicts with Primal Beast Pro.",
		pbp_builtin_warn_path = "Disable: Heroes -> Hero List -> Primal Beast -> Hero Settings -> Enable",

		-- Target & HitRun & HUD
		pbp_target_style = "Target Lock Style",
		pbp_target_style_tip = "Locked keeps your initial combo target; Free switches dynamically.",
		pbp_target_locked = "Locked",
		pbp_target_free = "Free",
		pbp_target_radius = "Search Radius",
		pbp_target_radius_tip = "Maximum cursor search radius for target selection.",
		pbp_target_indicator = "Target Circle",
		pbp_gear_target_ind = "Circle Style",
		pbp_target_ind_size = "Size",
		pbp_target_ind_alpha = "Opacity",
		pbp_target_ind_color = "Color",
		pbp_target_tracer = "Target Line",
		pbp_target_tracer_tip = "Draw a line from Primal Beast to the target.",
		pbp_target_works_on = "Valid Targets",
		pbp_target_works_on_tip = "Include Illusions, Clones, or Lone Druid Spirit Bear.",
		pbp_target_unsafe = "Ignore Cursor Radius",
		pbp_target_unsafe_tip = "Pick the nearest valid enemy even outside cursor search radius.",

		pbp_hitrun = "Hit and Run",
		pbp_hitrun_tip = "Step between melee attacks when not actively orbiting with Trample.",
		pbp_attack_in_combo = "Attack in Combo",
		pbp_attack_in_combo_tip = "Issue attacks between cooldowns when not suppressing swings in Trample.",
		pbp_move_style = "Movement Style",
		pbp_move_style_tip = "How Combo moves when not orbiting.",
		pbp_move_enemy = "To Target",
		pbp_move_cursor = "To Cursor",
		pbp_move_none = "Stand Still",
		pbp_no_target_mode = "No Target Action",
		pbp_no_target_mode_tip = "Action when Combo is held without a target.",
		pbp_no_target_move = "Move to Cursor",
		pbp_no_target_idle = "Stand Still",
		pbp_keep_distance = "Keep Distance %",
		pbp_keep_distance_tip = "Preferred attack spacing %.",
		pbp_unit_control = "Units in Combo",
		pbp_unit_control_tip = "Command illusions (Manta / Illusion Rune / Prism) and summons (Book of the Dead) during combo.",
		pbp_unit_types = "Controlled Unit Types",
		pbp_unit_attack = "Attack Combo Target",

		pbp_inv_item_badges = "Inventory On/Off Badges",
		pbp_inv_item_badges_tip = "Show clickable ON/OFF badges directly on inventory slots.",
		pbp_inv_hotkey_toggle = "Alt + Click Whole Slot",
		pbp_inv_hotkey_toggle_tip = "Toggle item by Alt+Clicking anywhere on its slot.",
		pbp_inv_ctrl_toggle = "Ctrl + Click Whole Slot",
		pbp_inv_ctrl_toggle_tip = "Require Ctrl+Click on slot instead of clicking the badge.",
	},

	ru = {
		-- Groups
		pbp_group_combo = "Основные и клавиши",
		pbp_group_items = "Предметы и приоритет",
		pbp_group_neutrals = "Нейтральные предметы",
		pbp_group_escape = "Настройки побега",
		pbp_group_update = "Автообновление",
		pbp_group_trample = "Абуз Trample",
		pbp_group_onslaught = "Умный Onslaught",
		pbp_group_uproar = "Умный Uproar и Аганим",
		pbp_group_auto = "Авто-киллстил и сбив",
		pbp_group_visuals = "Визуалы в мире",
		pbp_group_target = "Выбор цели",
		pbp_group_units = "Контроль юнитов",
		pbp_group_hitrun = "Хит-энд-ран",
		pbp_group_hud_ind = "Индикаторы слотов",

		-- Auto Update
		pbp_upd_mode = "Режим",
		pbp_upd_mode_tip = "Спросить: показывает карточку обновления. Авто: ставит тихо в главном меню. Выкл: только ручная проверка.",
		pbp_upd_m_ask = "Спросить",
		pbp_upd_m_auto = "Авто",
		pbp_upd_m_off = "Выкл",
		pbp_upd_status_lbl = "v1.1.0",
		pbp_upd_check = "Проверить / Обновить",
		pbp_upd_check_tip = "Проверить новую версию на GitHub.",
		pbp_upd_changelog = "Что нового",
		pbp_upd_changelog_tip = "Показать список изменений версии.",
		pbp_upd_reload = "Перезагрузить скрипты",
		pbp_upd_reload_tip = "Перезагрузить скрипты для применения обновления.",
		pbp_upd_st_idle = "%s (актуальная)",
		pbp_upd_st_checking = "%s (проверка...)",
		pbp_upd_st_downloading = "Скачивание %s...",
		pbp_upd_st_avail = "Доступна: %s",
		pbp_upd_st_ready = "Установлено %s (перезагрузка)",
		pbp_upd_st_err = "%s (нет ответа)",
		pbp_upd_st_nowrite = "%s (ошибка записи)",
		pbp_upd_st_off = "%s (авто выкл)",
		pbp_upd_st_dup = "%s (дубликаты: %d)",
		pbp_upd_card_title = "Primal Beast Pro",
		pbp_upd_card_sub_avail = "Доступно обновление",
		pbp_upd_card_sub_done = "Обновлено",
		pbp_upd_card_sub_cur = "Что нового",
		pbp_upd_card_dl = "Скачивание обновления...",
		pbp_upd_card_ready = "Обновление установлено. Перезагрузите скрипты.",
		pbp_upd_card_fallback = "Исправления стабильности и улучшения.",
		pbp_upd_btn_update = "Обновить",
		pbp_upd_btn_later = "Позже",
		pbp_upd_btn_skip = "Пропустить",
		pbp_upd_btn_reload = "Перезагрузить",
		pbp_upd_btn_ok = "Понятно",
		pbp_upd_toast_ready = "[Primal Beast Pro] Обновлён до %s! Перезагрузка...",
		pbp_upd_toast_avail = "[Primal Beast Pro] Доступна новая версия %s",
		pbp_upd_toast_latest = "[Primal Beast Pro] У вас уже последняя версия (%s)",
		pbp_upd_toast_dedup = "[Primal Beast Pro] Удалено дубликатов: %d, оставлен primal_beast.lua.",
		pbp_upd_toast_dedup_lock = "[Primal Beast Pro] Найдено дубликатов: %d. Удалите лишние primal_beast*.lua вручную.",

		-- Main / Combo
		pbp_enable = "Включено",
		pbp_enable_tip = "Главный переключатель Primal Beast Pro.",
		pbp_gear_core = "Тайминги и защита",
		pbp_debug = "Debug Log",
		pbp_debug_tip = "Записывать подробные логи работы комбо и способностей.",
		pbp_manual_pause = "Пауза после ручного каста",
		pbp_manual_pause_tip = "Кратковременная пауза пассивных функций после вашего ручного нажатия скилла.",
		pbp_fog_combo_time = "Память цели в тумане",
		pbp_fog_combo_time_tip = "Вести цель комбо, недавно зашедшую в туман войны.",
		pbp_protect_pulverize = "Защита канала Pulverize",
		pbp_protect_pulverize_tip = "Не даёт движению, атакам и предметам случайно сбить ульт Pulverize.",
		pbp_shield_smart = "Умный обход Lotus / BKB",
		pbp_shield_smart_tip = "Не тратить направленные предметы в Lotus Orb, Mirror Shield, Counterspell и BKB.",
		pbp_umbrella_synergy = "Синергия очереди приказов",
		pbp_umbrella_synergy_tip = "Регулирует частоту приказов, чтобы движение и касты шли плавно и без задержек.",

		pbp_combo_key = "Клавиша комбо",
		pbp_combo_key_tip = "Удерживайте для полного прокаста: инициация, предметы, Trample, Pulverize и Rock Throw.",
		pbp_bind_combo = "Полное комбо",
		pbp_combo_q_key = "Клавиша комбо (с разгона)",
		pbp_combo_q_key_tip = "То же полное комбо, но всегда начинает врыв с Onslaught (1-й скилл) без переключения настройки в меню.",
		pbp_bind_combo_q = "Комбо (с разгона)",
		pbp_gear_combo = "Логика комбо",
		pbp_combo_blink_mode = "Режим Blink",
		pbp_combo_blink_mode_tip = "Выкл: не блинкаться. Инициация: всегда сближаться. Умный: блинк для врыва и догона.",
		pbp_blink_off = "Выкл",
		pbp_blink_init = "Инициация",
		pbp_blink_smart = "Умный",
		pbp_combo_opener = "Начало комбо",
		pbp_combo_opener_tip = "С чего начинать комбо: с Blink -> Pulverize (разгон уходит в чейн-стан через Shift) или сначала влёт с Onslaught.",
		pbp_opener_ult = "С ульта (Blink -> R -> Q -> W)",
		pbp_opener_onslaught = "С разгона (Q -> Blink/R -> W)",
		pbp_combo_onslaught_mode = "Onslaught в комбо",
		pbp_combo_onslaught_mode_tip = "Когда комбо использует разбег Onslaught.",
		pbp_ons_off = "Выкл",
		pbp_ons_gap = "Сближение / Догон",
		pbp_ons_always = "Всегда в радиусе",
		pbp_combo_ult_q_extend = "Onslaught после Pulverize (продление стана)",
		pbp_combo_ult_q_extend_tip = "После удара Pulverize бьёт разгоном Onslaught по оглушённой цели, продлевая стан; Trample включается только после разгона.",
		pbp_combo_trample_overlap = "Связка Onslaught + Trample",
		pbp_combo_trample_overlap_tip = "Включать Trample прямо перед выпуском Onslaught для дополнительного урона по пути.",
		pbp_pullback = "Отход на перезарядке (Pullback)",
		pbp_pullback_tip = "При удержании комбо: если R/Q/W на КД (> 1s), Blink не готов, цель не добивается и > 30% HP — отходит на ~700 (55% от цели + 45% к фонтану) и возвращается при откате; ручной приказ или S сразу отдаёт управление на 1.5 s.",
		pbp_combo_rock_chain = "Чейн-стан Rock Throw (Shard)",
		pbp_combo_rock_chain_tip = "Кидать камень с упреждением после Pulverize или по убегающей цели.",
		pbp_combo_pre_bkb = "BKB перед Pulverize",
		pbp_combo_pre_bkb_tip = "Активировать Black King Bar перед ультом при угрозе сбива.",
		pbp_combo_pre_shiva = "Shiva перед Pulverize",
		pbp_combo_pre_shiva_tip = "Активировать Shiva's Guard перед или во время ульта.",
		pbp_combo_pre_blademail = "Blade Mail перед Pulverize",
		pbp_combo_pre_blademail_tip = "Включает Blade Mail по условию: рядом (<=950) есть свободный враг и он бьёт/кастует боевое (<=700), HP упало >=8% за 600 мс или HP <=60% (с защитой от Soul Ring).",
		pbp_combo_bkb_pierce_ult = "Pulverize сквозь BKB",
		pbp_combo_bkb_pierce_ult_tip = "Хватать ультом цели с невосприимчивостью к эффектам для удержания.",
		pbp_aoe_cluster = "Смещение под кластер врагов",
		pbp_aoe_cluster_tip = "Сдвигать точку Blink, Onslaught и Rock Throw, чтобы задеть больше врагов.",
		pbp_combo_onslaught_cancel_btn = "Кнопка отмены Onslaught",
		pbp_combo_onslaught_cancel_btn_tip = "Показывать кликабельную кнопку отмены над панелью предметов во время действия Onslaught.",

		pbp_onslaught_key = "Клавиша прицела Onslaught",
		pbp_onslaught_key_tip = "Удерживайте для разгона, авто-руления и раннего выпуска Onslaught в цель.",
		pbp_bind_onslaught = "Прицел Onslaught",
		pbp_combo_abilities = "Способности в комбо",
		pbp_combo_abilities_tip = "Выберите способности, которые разрешено использовать в комбо.",

		-- Items
		pbp_items_enable = "Использовать предметы",
		pbp_items_enable_tip = "Главный переключатель атакующих, защитных предметов, Blink и сбива Linken's.",
		pbp_gear_items = "Условия предметов",
		pbp_bkb_enemies = "BKB мин. врагов",
		pbp_bkb_enemies_tip = "Минимум врагов рядом для автоматического прожима BKB в бою.",
		pbp_bkb_hp = "Порог HP для BKB",
		pbp_bkb_hp_tip = "Прожимать BKB, если здоровье упало ниже указанного процента.",
		pbp_self_items_outside = "Защитные предметы вне комбо",
		pbp_self_items_outside_tip = "Разрешить авто-прожим защитных предметов при угрозе вне клавиши комбо.",
		pbp_auto_wand_faerie = "Авто Magic Wand / Stick / Faerie",
		pbp_auto_wand_faerie_tip = "Автоматически прожимать стики, Holy Locket или Faerie Fire при низком HP.",
		pbp_wand_hp_pct = "Порог HP для стиков",
		pbp_hex_no_overlap = "Без наложения контроля",
		pbp_hex_no_overlap_tip = "Не накладывать Hex и Abyssal, пока цель уже в контроле.",
		pbp_refresher_min_cd = "Мин. КД для Refresher",
		pbp_refresher_min_cd_tip = "Сколько скиллов и предметов должно быть в КД перед Refresher Orb.",
		pbp_off_items = "Атакующие и утилити предметы",
		pbp_off_items_tip = "Перетаскивайте для смены приоритета. Снимите галочку для отключения.",
		pbp_self_items = "Защитные и скорость",
		pbp_self_items_tip = "Перетаскивайте для смены приоритета защитных предметов.",
		pbp_linkens = "Сбив Linken's Sphere",
		pbp_linkens_tip = "Приоритет предметов для снятия Linken's Sphere.",
		pbp_neutrals_enable = "Использовать нейтралки",
		pbp_neutrals_enable_tip = "Включить атакующие и защитные нейтральные предметы.",
		pbp_gear_neutrals = "Пороги нейтралок",
		pbp_neutral_save_hp = "HP % для сейв-нейтралок",
		pbp_fallen_sky_ctrl = "Fallen Sky под контроль",
		pbp_fallen_sky_ctrl_tip = "Предпочитать каст Fallen Sky по оглушённым или схваченным целям.",
		pbp_neutral_off = "Атакующие нейтралки",
		pbp_neutral_def = "Защитные нейтралки",

		-- Escape & Farm
		pbp_escape_key = "Клавиша побега (Escape)",
		pbp_escape_key_tip = "Удерживайте для диспела, прожима защитных/мобильных предметов и нейтралок, а также отхода на Onslaught.",
		pbp_bind_escape = "Побег",
		pbp_wave_clear_key = "Клавиша фарма / пуша",
		pbp_wave_clear_key_tip = "Удерживайте для быстрого фарма крипов и Рошана через Trample и Uproar.",
		pbp_bind_wave_clear = "Фарм волн",
		pbp_escape_dir = "Направление побега",
		pbp_escape_dir_tip = "Куда направлять Blink, Force Staff и Onslaught при побеге.",
		pbp_dir_fountain = "На фонтан",
		pbp_dir_cursor = "К курсору",
		pbp_dir_away = "От врагов",
		pbp_escape_items = "Предметы и нейтралки для побега",
		pbp_escape_items_tip = "Предметы и нейтральные артефакты для побега (перетаскивайте для приоритета).",
		pbp_escape_onslaught_quick = "Быстрый выпуск при погоне",
		pbp_escape_onslaught_quick_tip = "Задержка быстрого отпускания Onslaught при побеге, если враг бежит вплотную.",

		-- Trample Abuse
		pbp_trample_orbit_enable = "Включить орбиту в Trample",
		pbp_trample_orbit_enable_tip = "Непрерывное движение вокруг цели во время Trample для максимальной частоты урона.",
		pbp_trample_style = "Траектория движения",
		pbp_trample_style_tip = "Плавная орбита кружит вокруг цели без торможения; Зигзаг проходит туда-обратно; Преследование бежит в упреждение.",
		pbp_trample_s_orbit = "Плавная орбита",
		pbp_trample_s_zigzag = "Широкий зигзаг",
		pbp_trample_s_follow = "Преследование цели",
		pbp_trample_auto_phase = "Авто Phase Boots в Trample",
		pbp_trample_auto_phase_tip = "Активировать Phase Boots при Trample для скорости и прохода сквозь юнитов.",
		pbp_trample_auto_shiva = "Авто Shiva в Trample",
		pbp_trample_auto_shiva_tip = "Активировать Shiva's Guard при Trample по врагам рядом.",
		pbp_trample_windwaker = "Wind Waker полёт в Trample",
		pbp_trample_windwaker_tip = "Поднимать себя в Wind Waker на низком HP: герой неуязвим, а Trample продолжает наносить урон.",
		pbp_trample_windwaker_hp = "HP % для Wind Waker в Trample",
		pbp_trample_no_attack = "Не бить с руки в Trample",
		pbp_trample_no_attack_tip = "Не бьёт с руки во время активного Trample, чтобы герой не останавливался на замах.",
		pbp_trample_no_ult = "Не жать Pulverize во время Trample",
		pbp_trample_no_ult_tip = "Запрещает ульт Pulverize в комбо, авто-добивании и авто-прерывании, пока активен Trample.",
		pbp_trample_step_interval = "Интервал смены стороны",
		pbp_trample_step_interval_tip = "Минимальный интервал разворота в режиме зигзага.",

		-- Smart Onslaught
		pbp_onslaught_steer = "Авто-руление в упреждение",
		pbp_onslaught_steer_tip = "Плавно докручивает разгон и рывок Onslaught в предсказанную позицию цели.",
		pbp_onslaught_auto_release = "Авто-выпуск при гаранте удара",
		pbp_onslaught_auto_release_tip = "Мгновенно отпускает Onslaught, когда дальности и угла достаточно для удара или добивания.",
		pbp_onslaught_min_charge = "Мин. время разгона",
		pbp_onslaught_min_charge_tip = "Минимальный заряд перед выпуском (игнорируется при добивании или сбиве TP/каста).",
		pbp_onslaught_cancel_danger = "Отмена при неуязвимости цели",
		pbp_onslaught_cancel_danger_tip = "Останавливать разгон Onslaught, если цель ушла в неуязвимость или астрал.",
		pbp_onslaught_overlap_trample = "Авто Trample перед выпуском",
		pbp_onslaught_overlap_trample_tip = "Включать Trample прямо перед выпуском длинного Onslaught.",
		pbp_onslaught_cliffbrake = "Тормоз на обрывах (Cliff Brake)",
		pbp_onslaught_cliffbrake_tip = "Останавливает Onslaught перед обрывом/непроходимым краем после удара, доворачивает на 65u от боковых обрывов, едет вниз при отбрасывании со склона и отдаёт Trample нативный pathfinding при перепаде >= 95.",
		pbp_onslaught_multi_line = "Мультихит (геометрия линии)",
		pbp_onslaught_multi_line_tip = "Удлиняет прицел до дальнего врага (+230 запас, потолок 1900) и сдвигает линию вбок к большинству героев, удерживая залоченную цель в пределах 120u (кроме обрыва впереди).",
		pbp_onslaught_multi_shift = "Макс. сдвиг линии вбок",
		pbp_onslaught_multi_shift_tip = "Максимальный боковой сдвиг линии Onslaught (0–120 юнитов) в сторону большего скопления героев.",

		-- Smart Uproar
		pbp_auto_uproar = "Включить умный Uproar",
		pbp_auto_uproar_tip = "Автоматически прожимает Uproar по стакам, под волны Аганима, для брони и диспела, если рядом есть враги.",
		pbp_uproar_min_stacks = "Мин. стаков для авто-каста",
		pbp_uproar_min_stacks_tip = "Использовать Uproar при достижении этого числа стаков, когда враг в зоне поражения.",
		pbp_uproar_pre_combo_stacks = "Стаки перед Pulverize / Trample",
		pbp_uproar_pre_combo_stacks_tip = "Прожимать Uproar перед ультом или Trample, когда враг рядом.",
		pbp_uproar_scepter_break = "Абуз волн Аганима (Break)",
		pbp_uproar_scepter_break_tip = "Приоритетно выпускать волны Аганима по героям с пассивками, если волна гарантированно долетит.",
		pbp_uproar_save_hp = "HP % для сейв-брони",
		pbp_uproar_save_hp_tip = "Прожимать Uproar при падении HP в бою ради дополнительной брони.",
		pbp_uproar_dispel = "Авто-диспел (с талантом)",
		pbp_uproar_dispel_tip = "Снимать руты и опасные дебаффы через Uproar при взятом таланте на диспел.",

		-- Auto KS & Interrupt
		pbp_auto_ks = "Авто-киллстил",
		pbp_auto_ks_tip = "Заранее рассчитывает урон с учётом резистов/барьеров и добивает врагов выбранными инструментами.",
		pbp_ks_tools = "Инструменты добивания",
		pbp_auto_interrupt = "Авто-сбив кастов и TP",
		pbp_auto_interrupt_tip = "Автоматически сбивает телепорты и ченнелинг-способности врагов.",
		pbp_interrupt_tp = "Сбивать TP",
		pbp_interrupt_tp_fog = "Сбивать TP в тумане",
		pbp_interrupt_tp_fog_tip = "Сбивает телепорт врага в тумане войны по частицам TP или последней позиции с помощью Rock Throw или Onslaught.",
		pbp_interrupt_channels = "Сбивать способности",
		pbp_interrupt_tools = "Инструменты сбива",

		-- Visuals
		pbp_vis_enable = "Включить визуалы",
		pbp_vis_enable_tip = "Главный переключатель отрисовки радиусов, линий и HUD.",
		pbp_vis_onslaught_line = "Линия и дальность Onslaught",
		pbp_vis_onslaught_line_tip = "Показывает направление разбега и текущую дальность заряда Onslaught.",
		pbp_vis_trample_ring = "Радиус и таймер Trample",
		pbp_vis_trample_ring_tip = "Отрисовка радиуса Trample и таймера действия.",
		pbp_vis_uproar_hud = "Стаки Uproar и радиус Аганима",
		pbp_vis_uproar_hud_tip = "Индикатор стаков Uproar и дальности волн с Аганимом.",
		pbp_vis_rock_range = "Дистанция Rock Throw (Shard)",
		pbp_vis_rock_range_tip = "Подсветка минимальной и максимальной зоны броска камня.",
		pbp_vis_killable = "Индикатор «УБИВАЮ»",
		pbp_vis_killable_tip = "Показывать бейдж над врагами, которых хватает урона добить.",
		pbp_vis_status_hud = "Статус-HUD Primal Beast",
		pbp_vis_status_hud_tip = "Компактная плашка у героя со стаками Uproar и текущим режимом.",
		pbp_hud_killable = "УБИВАЮ",
		pbp_hud_trample = "TRAMPLE",
		pbp_hud_onslaught = "ONSLAUGHT",
		pbp_hud_pulverize = "PULVERIZE",
		pbp_hud_uproar = "UPROAR",
		pbp_badge_on = "ВКЛ",
		pbp_badge_off = "ВЫКЛ",
		pbp_builtin_warn_title = "ВЫКЛЮЧИ ОСНОВНОЙ СКРИПТ!",
		pbp_builtin_warn_sub = "Включён основной скрипт на Primal Beast — он конфликтует с Primal Beast Pro.",
		pbp_builtin_warn_path = "Отключи: Heroes -> Hero List -> Primal Beast -> Hero Settings -> Enable",

		-- Target & HitRun & HUD
		pbp_target_style = "Фиксация цели",
		pbp_target_style_tip = "Фиксированная держит цель до отпускания клавиши; Свободная переключается динамически.",
		pbp_target_locked = "Фиксированная",
		pbp_target_free = "Свободная",
		pbp_target_radius = "Радиус поиска у курсора",
		pbp_target_radius_tip = "Максимальный радиус от курсора при выборе цели.",
		pbp_target_indicator = "Кольцо под целью",
		pbp_gear_target_ind = "Вид кольца",
		pbp_target_ind_size = "Размер",
		pbp_target_ind_alpha = "Прозрачность",
		pbp_target_ind_color = "Цвет",
		pbp_target_tracer = "Линия к цели",
		pbp_target_tracer_tip = "Рисовать линию от Primal Beast к текущей цели.",
		pbp_target_works_on = "Допустимые цели",
		pbp_target_works_on_tip = "Включить иллюзии, клонов или медведя Lone Druid.",
		pbp_target_unsafe = "Игнорировать радиус курсора",
		pbp_target_unsafe_tip = "Выбирать ближайшего врага, даже если курсор далеко.",

		pbp_hitrun = "Хит-энд-ран",
		pbp_hitrun_tip = "Подшагивать между атаками, когда не активна орбита Trample.",
		pbp_attack_in_combo = "Бить с руки в комбо",
		pbp_attack_in_combo_tip = "Наносить автоатаки в окнах между способностями.",
		pbp_move_style = "Стиль движения",
		pbp_move_style_tip = "Куда двигаться в комбо вне орбиты Trample.",
		pbp_move_enemy = "К цели",
		pbp_move_cursor = "К курсору",
		pbp_move_none = "Стоять на месте",
		pbp_no_target_mode = "Без цели в комбо",
		pbp_no_target_mode_tip = "Действие, если рядом нет целей при удержании комбо.",
		pbp_no_target_move = "Идти к курсору",
		pbp_no_target_idle = "Стоять на месте",
		pbp_keep_distance = "Дистанция атаки %",
		pbp_keep_distance_tip = "Желаемая дистанция атаки в процентах.",
		pbp_unit_control = "Юниты в комбо",
		pbp_unit_control_tip = "Управлять иллюзиями (Manta / Illusion / Prism) и призывом (Book of the Dead) во время комбо.",
		pbp_unit_types = "Типы юнитов",
		pbp_unit_attack = "Атаковать цель комбо",

		pbp_inv_item_badges = "Кнопки Вкл/Выкл на слотах",
		pbp_inv_item_badges_tip = "Показывать кликабельные бейджи прямо на слотах инвентаря.",
		pbp_inv_hotkey_toggle = "Alt + клик по слоту",
		pbp_inv_hotkey_toggle_tip = "Переключать предмет по Alt+клику в любую часть слота.",
		pbp_inv_ctrl_toggle = "Ctrl + клик по слоту",
		pbp_inv_ctrl_toggle_tip = "Требовать Ctrl+клик по слоту вместо клика по угловому бейджу.",
	},
})

local UI = localization.WrapLibrary(Menu)
local L = localization.Get

-- ============================================================================
-- Constants & Verified Primal Beast KVs + Item Catalog
-- ============================================================================
local K = {
	HERO_NAME = "npc_dota_hero_primal_beast",
	HERO_ICON = "panorama/images/heroes/icons/npc_dota_hero_primal_beast_png.vtex_c",
	ORDER_ID = "pbp_cast",
	DB_KEY = "primal_beast_pro",
	VERSION = "v1.3.3",
	UPD_HEAD_API = "https://api.github.com/repos/ro33-it/Primal_Beast/git/ref/heads/main",
	UPD_MIRRORS = {
		{ name = "GitHub Raw", base = "https://raw.githubusercontent.com/ro33-it/Primal_Beast/", bust = true },
		{ name = "jsDelivr GCore", base = "https://gcore.jsdelivr.net/gh/ro33-it/Primal_Beast@", bust = false },
		{ name = "jsDelivr Fastly", base = "https://fastly.jsdelivr.net/gh/ro33-it/Primal_Beast@", bust = false },
		{ name = "jsDelivr CDN", base = "https://cdn.jsdelivr.net/gh/ro33-it/Primal_Beast@", bust = false },
	},
	UPD_FILE = "primal_beast.lua",
	DUP_GUARD_MIN_VER = { 1, 0, 0 },
	UPD_MIN_BYTES = 35000,
	UPD_CHECK_SEC = 300,
	CHANGELOG = {
		ru = {
			"Убраны все защищённые обёртки вызовов (11 мест) с заменой на прямые вызовы API и явные проверки типов, методов и валидности сущностей",
		},
		en = {
			"Removed all protected-call wrappers (11 call sites), replacing them with direct API calls and explicit type, method, and entity-validity guards",
		},
	},
	CHANGELOG_HISTORY = {
		{
			ver = "v1.3.3",
			ru = {
				"Убраны все защищённые обёртки вызовов (11 мест) с заменой на прямые вызовы API и явные проверки типов, методов и валидности сущностей",
			},
			en = {
				"Removed all protected-call wrappers (11 call sites), replacing them with direct API calls and explicit type, method, and entity-validity guards",
			},
		},
		{
			ver = "v1.3.2",
			ru = {
				"В функции «Onslaught после Pulverize» порог выпуска разгона снижен с 0.36 s до 0.10 s с авто-повтором каждые 0.07 s без переполнения очереди Humanizer",
			},
			en = {
				"Lowered 'Onslaught after Pulverize' release threshold from 0.36 s to 0.10 s with queue-safe 0.07 s retry spacing",
			},
		},
		{
			ver = "v1.3.1",
			ru = {
				"Добавлена отключаемая настройка «Кнопка отмены Onslaught» (по умолчанию выкл): во время Onslaught рядом с очередью каста над панелью предметов появляется кликабельная кнопка отмены",
				"«Быстрый выпуск при погоне»: минимум слайдера снижен до 0.00 s; при 0.00 s запрос на выпуск срабатывает в 0.10 s без искусственной задержки 0.36 s и без переполнения очереди Humanizer",
				"Удалена функция «Анти-эскейп (скользкие герои)» из настроек комбо: комбо больше не блокирует Pulverize и Onslaught перед стартом с Trample против героев с эскейпами",
			},
			en = {
				"Added optional 'Onslaught Cancel Button' toggle (disabled by default): shows a clickable cancel button above the item panel beside the cast queue during Onslaught",
				"Lowered 'Escape Quick-Release Time' minimum to 0.00 s; at 0.00 s release fires at 0.10 s without the 0.36 s artificial clamp or Humanizer queue flooding",
				"Removed 'Anti-Slippery Heroes' from Combo settings so Pulverize and Onslaught are no longer held behind Trample against heroes with escape abilities",
			},
		},
		{
			ver = "v1.3.0",
			ru = {
				"В бинде «Клавиша комбо (с разгона)» полностью отключён Blink, даже если он включён в настройках",
			},
			en = {
				"Disabled Blink completely when using 'Combo Key (Onslaught First)' even if Blink is enabled in Combo settings",
			},
		},
		{
			ver = "v1.2.9",
			ru = {
				"Исправлен выпуск Onslaught после Pulverize: минимум заряда поднят до 0.36 с и добавлен предохранитель авто-повтора через 0.10 с при залипании в windup",
				"Добавлен тормоз на обрывах (Cliff Brake), удлинение и боковой сдвиг линии мультихита Onslaught, двухступенчатая логика «Анти-эскейп», условный Blade Mail с защитой от Soul Ring, отход на перезарядке (Pullback) и единый порог min_range (550) для Rock Throw",
			},
			en = {
				"Fixed post-Pulverize Onslaught Release getting swallowed in its 0.3s sub-ability cooldown (0.36s floor + 0.10s stuck-windup retry fuse)",
				"Added Cliff Brake & downhill cliff follow, Onslaught Multi-Hit line geometry, two-state Anti-Slippery Heroes combo logic, conditional Blade Mail with Soul Ring exclusion, Cooldown Pullback, and unified Rock Throw min_range (550) checks",
			},
		},
		{
			ver = "v1.2.8",
			ru = {
				"Починен чейн-стан с талантом 25-го уровня на длительность Pulverize: Shift-очередь Onslaught ставится по старту канала (>= 0.25с после входа в ульт) и больше не зависит от расчёта остатка канала",
				"Устранён случайный сброс флага пост-ультового разгона в переходные тики и на 25-м лвле: отмена (Release) жмётся на 0-м тике без влияния ползунков минимального заряда/погони",
			},
			en = {
				"Fixed chain-stun with the Level 25 Pulverize duration talent: Shift-queues Onslaught after >= 0.25s of channeling instead of relying on channel remaining time prediction",
				"Fixed transient state clearing between Pulverize end and Onslaught windup so post-ult Release always fires on frame 0 without falling back to charge delay sliders",
			},
		},
		{
			ver = "v1.2.7",
			ru = {
				"Ускорен чейн-стан через Pulverize -> Shift Onslaught -> Отмена: исправлен сброс флага во время канала ульта, убрано смещение прицела вбок от цели, а кнопка отмены (Onslaught Release) прожимается мгновенно на 0-м тике без ожидания min_charge и поворота",
				"Добавлен отдельный бинд «Клавиша комбо (с разгона)» в Core & Keybinds: основной бинд начинает как настроено в «Начало комбо», а второй бинд сразу запускает врыв с Onslaught (без переключения в меню)",
			},
			en = {
				"Fixed Pulverize -> Shift Onslaught -> Release chain stun: fixed flag clearing during Pulverize channel, removed sideways cluster offset on queued Onslaught, and fires Onslaught Release immediately on frame 0 without waiting for turn/min-charge",
				"Added separate 'Combo Key (Onslaught First)' bind in Core & Keybinds to open with Onslaught on demand without changing menu options",
			},
		},
		{
			ver = "v1.2.6",
			ru = {
				"Починен чейн-стан через ульт: за 0.42с до конца канала Pulverize скрипт через Shift-очередь ставит Onslaught по цели и мгновенно его отпускает на старте разгона (без ожидания min_charge), после чего сразу запускает Trample",
				"Добавлен переключатель «Начало комбо» в Логике комбо: выбор между стартом с ульта («Blink -> R -> Q -> W», не жмёт сразу 1-й и 2-й после блинка) и стартом с разгона («Q -> Blink/R -> W»)",
			},
			en = {
				"Fixed Pulverize chain stun: Shift-queues Onslaught ~0.42s before Pulverize channel ends, instantly cancels/releases Onslaught on frame 1 of windup (bypassing min charge delay), and transitions straight into Trample",
				"Added 'Combo Opener' setting in Combo Behavior: switch between 'Pulverize First (Blink -> R -> Q -> W)' (stops post-Blink Q+W spam) and 'Onslaught First (Q -> Blink/R -> W)'",
			},
		},
		{
			ver = "v1.2.5",
			ru = {
				"Trample в комбо больше не тратится впустую до или во время канала Pulverize, а гарантированно прожимается сразу по окончанию Pulverize (или сразу после пост-ультового Onslaught, если продление стана активно)",
			},
			en = {
				"Trample in Combo is no longer wasted before or during Pulverize channel and now activates immediately when Pulverize ends (or right after post-ult Onslaught stun extension finishes)",
			},
		},
		{
			ver = "v1.2.4",
			ru = {
				"Исправлено продление стана Onslaught после Pulverize: добавлены повторные попытки в окне 0.85с до реального каста (Trample ждёт окончания разгона), безопасное сравнение цели H.same_entity, проверка галочки Onslaught в «Способностях в комбо» и быстрый авто-выпуск (~0.25с)",
				"Исправлен Onslaught в комбо: не блокируется при догоне во время Trample (360+ без ульта), сближается с 320+ без Blink и не прожимает лишний Trample во время разгона, если Pulverize готов и включён запрет ульта в Trample",
				"Усилена защита «Не жать Pulverize во время Trample»: добавлено окно 0.35с сразу после нажатия Trample до прихода модификатора с сервера, а отпускание кнопки комбо больше не сбивает защиту от Trample во время пост-ультового разгона",
			},
			en = {
				"Fixed post-Pulverize Onslaught stun extension: retries across frames inside the 0.85s window until cast (Trample holds until the charge finishes), uses H.same_entity target check, respects the Combo Abilities Onslaught toggle, and releases cleanly (~0.25s) before enemies can blink out",
				"Improved Combo Onslaught usage: allows gap-closing during active Trample when chasing (360+), engages from 320+ without Blink, and avoids overlapping Trample during engage Onslaught while Pulverize is ready and Trample blocks ult",
				"Hardened 'Don't Cast Pulverize During Trample': blocks Pulverize for 0.35s right after casting Trample (before server modifier sync) and preserves post-ult charge state if Combo key is released mid-charge",
			},
		},
		{
			ver = "v1.2.3",
			ru = {
				"Исправлен Onslaught в комбо: разгон проверяется раньше Blink и срабатывает как инициация с 430+ (или с 240+, когда Pulverize на КД), а не теряется после блинка",
				"Добавлено продление стана Onslaught после Pulverize: после удара ульта герой сначала бьёт разгоном по оглушённой цели и только потом включает Trample-орбиту (переключатель в логике комбо)",
				"Добавлена настройка «Не жать Pulverize во время Trample»: блокирует ульт в комбо, авто-добивании и авто-прерывании, пока активен Trample",
				"Исправлено устаревшее состояние хитбоксов инвентаря при смене героя",
			},
			en = {
				"Fixed Onslaught usage in Combo: the charge is now checked before Blink and fires as engage from 430+ range (or 240+ when Pulverize is on cooldown) instead of being skipped after Blink",
				"Added post-Pulverize Onslaught stun extension: after the ult slam the hero charges the stunned target first and starts Trample orbit only after the charge (new Combo Logic switch)",
				"Added 'Don't Cast Pulverize During Trample' setting: blocks Pulverize in Combo, Auto Killsteal, and Auto Interrupt while Trample is active",
				"Fixed stale inventory hitbox state when switching heroes",
			},
		},
		{
			ver = "v1.2.2",
			ru = {
				"Бинды Primal Beast Pro (Комбо, Onslaught, Побег, Фарм волн) теперь автоматически отключаются в меню и Binds Island, если в матче выбран другой герой",
			},
			en = {
				"Primal Beast Pro binds (Combo, Onslaught, Escape, Wave Clear) are now automatically disabled in the menu and Binds Island when playing a different hero",
			},
		},
		{
			ver = "v1.2.1",
			ru = {
				"Исправлен обрыв старта Onslaught: увеличен таймер ожидания windup-модификатора и блокировка каста в анимации, чтобы Rock Throw или движение не сбивали разбег",
				"Исправлены повторные приказы на Rock Throw и Pulverize при задержке сервера (добавлена проверка анимации каста и увеличено окно анти-дубля)",
				"Убран спам повторных команд MoveTo в одну и ту же точку при рулении Onslaught (меньше флуда ордерами и сбросов фронта)",
			},
			en = {
				"Fixed early Onslaught startup cancellation: extended windup confirmation timeout and phase guard so Rock Throw or movement orders cannot interrupt charge start",
				"Fixed duplicate Rock Throw and Pulverize orders under server latency by checking Ability.IsInAbilityPhase and extending per-ability re-order cooldowns",
				"Eliminated redundant MoveTo order spam to identical coordinates while steering Onslaught",
			},
		},
		{
			ver = "v1.2.0",
			ru = {
				"Добавлен блок «Контроль юнитов» в Additional Settings: автоматическая атака цели комбо иллюзиями (Manta / Illusion / Prism) и призываемыми юнитами (Book of the Dead), включая работу во время канала Pulverize и Onslaught",
			},
			en = {
				"Added 'Units Controller' section in Additional Settings: automatically commands illusions (Manta / Illusion / Prism) and summons (Book of the Dead) to attack the combo target, including during Pulverize and Onslaught",
			},
		},
		{
			ver = "v1.1.9",
			ru = {
				"Добавлено крупное предупреждение на пол-экрана «ВЫКЛЮЧИ ОСНОВНОЙ СКРИПТ!», если включён встроенный скрипт на Primal Beast (Heroes -> Hero List -> Primal Beast -> Enable)",
			},
			en = {
				"Added a large center-screen warning banner if Umbrella's built-in Primal Beast script is enabled (Heroes -> Hero List -> Primal Beast -> Enable)",
			},
		},
		{
			ver = "v1.1.8",
			ru = {
				"BKB перед Pulverize теперь сканирует реальные сбивающие скиллы и предметы врагов рядом (стан, хекс, циклон, подброс/нокбэк, страх, сон, изгнание + КД, мана, сайленс, мут и дистанция): без готового сбития у врагов BKB больше не тратится впустую",
			},
			en = {
				"Pre-Pulverize BKB now inspects nearby enemies' actual interrupt spells and items (stun, hex, cyclone, knockback/lift, fear, sleep, banish plus cooldown, mana, silence, mute, and cast range), avoiding wasted BKB when enemies have no ready interrupts",
			},
		},
		{
			ver = "v1.1.7",
			ru = {
				"BKB перед Pulverize теперь прожимается только при реальной угрозе сбива или фокуса (другой свободный враг рядом, порог врагов, низкое HP или активный каст цели) и не тратится впустую 1х1 без угрозы",
			},
			en = {
				"Pre-Pulverize BKB now triggers only on actual interrupt or focus threat (another free enemy nearby, enemy count threshold, low HP, or target mid-cast) instead of wasting BKB in safe 1v1s",
			},
		},
		{
			ver = "v1.1.6",
			ru = {
				"Исправлена работа всех 9 настроек в «Логике комбо»: раздельные pre-Pulverize бафы за 1 тик до ульта (BKB / Shiva / Blade Mail без зависимости от доп. списков), связка Onslaught + Trample во время разгона без конфликта с release, чейн-стан Rock Throw вблизи со сплешом, кластерное смещение под Blink/Fallen Sky/Rock Throw, умный Blink до дальней границы ульта и приоритет Pulverize сквозь BKB",
			},
			en = {
				"Fixed all 9 Combo Logic settings: 1-tick separated pre-Pulverize buffs (BKB / Shiva / Blade Mail independent from self-item lists), reliable Onslaught + Trample activation during charge, near-range Shard Rock Throw splash chains, cluster offset for Blink/Fallen Sky/Rock Throw, Smart Blink range clamp, and Pulverize-pierce-BKB priority",
			},
		},
		{
			ver = "v1.1.5",
			ru = {
				"Удалена лишняя клавиша абуза Trample из Main Settings (орбита и абуз Trample по-прежнему работают внутри основного комбо)",
			},
			en = {
				"Removed redundant Trample Abuse keybind from Main Settings (Trample orbit and abuse remain active inside Full Combo)",
			},
		},
		{
			ver = "v1.1.4",
			ru = {
				"Убраны лишние нейтралки из предметов побега (Polliwog Charm, Seeds of Serenity, Ash Legion Shield, Metamorphic Mandible) — оставлены только реально помогающие уйти/засейвиться предметы",
			},
			en = {
				"Removed unsuitable neutrals from Escape items (Polliwog Charm, Seeds of Serenity, Ash Legion Shield, Metamorphic Mandible), keeping only items that actually help escape",
			},
		},
		{
			ver = "v1.1.3",
			ru = {
				"Автообновление перенесено в правую колонку под Нейтральные предметы, а клавиши Побега и Фарма возвращены в группу Настройки побега",
			},
			en = {
				"Moved Auto Update under Neutral Items in the right column and returned Escape and Wave Clear keybinds to Escape Settings",
			},
		},
		{
			ver = "v1.1.2",
			ru = {
				"Добавлена включаемая функция «Сбивать TP в тумане» в настройках Авто-сбива: отслеживает старт телепорта врага в тумане войны по частицам и последней позиции и сбивает через Rock Throw или Onslaught",
			},
			en = {
				"Added toggleable 'Interrupt TP in Fog' setting in Auto Interrupt: tracks enemy teleport starts in Fog of War via TP particles or last seen position and interrupts with Rock Throw or Onslaught",
			},
		},
		{
			ver = "v1.1.1",
			ru = {
				"Убраны лишние предметы из Авто-сбива (Atos, Gleipnir, Harpoon, Orchid) — оставлены только реально сбивающие TP и ченнелинги (Rock Throw, Onslaught, Pulverize, Hex, Abyssal Blade, Eul / Wind Waker)",
			},
			en = {
				"Removed non-interrupting items from Auto Interrupt (Atos, Gleipnir, Harpoon, Orchid), keeping only real TP and channel interrupts (Rock Throw, Onslaught, Pulverize, Hex, Abyssal Blade, Eul / Wind Waker)",
			},
		},
		{
			ver = "v1.1.0",
			ru = {
				"Переработан абуз Trample и клавиша Trample: сближение при дальности, плавная орбита по касательной без дергания каждые 0.18с",
				"Починена клавиша Побега (Escape): сначала прожимаются сейв/мобильные предметы и все защитные нейтралки, затем Onslaught",
				"Починен Rock Throw в Авто-сбиве (учёт сплеша вблизи и остатка TP), добавлены Onslaught, Harpoon, Atos и Gleipnir в сбив",
				"Улучшен Авто-киллстил (ранний расчёт времени полёта/разгона, Spell Amp для физ. спеллов, Uproar Scepter, Pulverize) + точная проверка врагов в Uproar/Аганиме + порядок настроек и очищенные описания",
			},
			en = {
				"Reworked Trample Abuse & keybind: gap-closes smoothly when out of range and orbits tangentially without 0.18s jitter reversals",
				"Fixed Escape key: activates defensive/mobility items and all defensive neutrals before Onslaught instead of skipping them",
				"Fixed Rock Throw in Auto Interrupt (near-range splash + TP timer check) and added Onslaught, Harpoon, Atos, Gleipnir",
				"Improved Auto Killsteal (predictive cast lead, physical spell amp, Uproar Scepter & Pulverize), strict Uproar/Aghanim target reachability, balanced Main Settings layout, and clean descriptions",
			},
		},
		{
			ver = "v1.0.0",
			ru = {
				"Релиз Primal Beast Pro v1.0.0 для Umbrella v2.0 (Heroes -> Hero List -> Primal Beast Pro)",
				"Абуз Trample (шаг 140u): адаптивная орбита/зигзаг без срыва замахом, авто Phase Boots, опц. Shiva и Wind Waker Air-Walk, связка Onslaught + Trample на скорости 1200 u/s",
				"Умный Onslaught: предикт перехвата, авто-руление (70°/с в размахе, 50°/с в беге) и авто-выпуск primal_beast_onslaught_release при гарантированном попадании/килле",
				"Умный Uproar (5-стак берст, волны Break с Аганимом, сейв-броня и авто-диспел с талантом) + Pre-Pulverize (BKB/Shiva/Blade Mail/Trample) с блокировкой сбива ульта и чейн-станом Shard Rock Throw (550-1800u)",
				"Полная синергия предметов, Escape, Фарм/Пуш (Wave Clear), Авто-киллстил/сбив, визуалы в мире, бейджи инвентаря и автообновление с GitHub (ro33-it/Primal_Beast)",
			},
			en = {
				"Initial release of Primal Beast Pro v1.0.0 for Umbrella v2.0 (Heroes -> Hero List -> Primal Beast Pro)",
				"Trample 140u step-distance abuse: adaptive orbit/zig-zag with attack-swing suppression, auto Phase Boots, optional Shiva & Wind Waker Air-Walk, and 1200 u/s Onslaught+Trample overlap",
				"Smart Onslaught engine: intercept prediction, windup/charge auto-steering (70/50 deg/s), and automatic early release (primal_beast_onslaught_release) on guaranteed hit/kill/interrupt",
				"Smart Uproar (5-stack burst, Aghanim Scepter Break waves, survival armor, talent auto-dispel) + Pre-Pulverize BKB/Shiva/Blade Mail/Trample with channel lockout & Shard Rock Throw (550-1800u) chain stun",
				"Full item synergy, Escape, Wave Clear / Jungle Trample, Auto KS/Interrupt, world visuals, inventory badges, and built-in GitHub auto-updater (ro33-it/Primal_Beast)",
			},
		},
	},

	SPELLS = {
		onslaught = {
			ability = "primal_beast_onslaught",
			menu = "Onslaught",
			target = "point",
			range = 2000,
			charge_speed = 1200,
			chargeup_time = 2.2,
			max_charge_time = 1.7,
			base_power = 0.05,
			knockback_radius = 190,
			delay = 0.0,
			icon = "panorama/images/spellicons/primal_beast_onslaught_png.vtex_c",
		},
		release = {
			ability = "primal_beast_onslaught_release",
			menu = "Onslaught Release",
			target = "none",
			range = 0,
			delay = 0.0,
			icon = "panorama/images/spellicons/primal_beast_onslaught_release_png.vtex_c",
		},
		trample = {
			ability = "primal_beast_trample",
			menu = "Trample",
			target = "none",
			range = 200,
			step_distance = 140,
			duration = 5.5,
			delay = 0.0,
			icon = "panorama/images/spellicons/primal_beast_trample_png.vtex_c",
		},
		uproar = {
			ability = "primal_beast_uproar",
			menu = "Uproar",
			target = "none",
			range = 900,
			scepter_range = 1400,
			stack_limit = 6,
			delay = 0.0,
			icon = "panorama/images/spellicons/primal_beast_uproar_png.vtex_c",
		},
		rock_throw = {
			ability = "primal_beast_rock_throw",
			menu = "Rock Throw",
			target = "point",
			min_range = 550,
			range = 1800,
			impact_radius = 225,
			min_travel = 0.65,
			max_travel = 1.75,
			delay = 0.25,
			icon = "panorama/images/spellicons/primal_beast_rock_throw_png.vtex_c",
		},
		pulverize = {
			ability = "primal_beast_pulverize",
			menu = "Pulverize",
			target = "enemy",
			range = 200,
			splash_radius = 575,
			delay = 0.25,
			pierce = true,
			icon = "panorama/images/spellicons/primal_beast_pulverize_png.vtex_c",
		},
	},

	MODS = {
		onslaught_windup = "modifier_primal_beast_onslaught_windup",
		onslaught_charge = "modifier_primal_beast_onslaught_movement_adjustable",
		trample = "modifier_primal_beast_trample",
		pulverize_target = "modifier_primal_beast_pulverize",
		pulverize_self = "modifier_primal_beast_pulverize_self",
		uproar = "modifier_primal_beast_uproar",
		roared_self = "modifier_primal_beast_roared_self",
	},

	ITEMS = {
		harpoon = { menu = "Harpoon", names = { "item_harpoon" }, target = "enemy", range = 700, delay = 0.20, icon = "panorama/images/items/harpoon_png.vtex_c" },
		abyssal = { menu = "Abyssal Blade", names = { "item_abyssal_blade" }, target = "enemy", range = 160, delay = 0.02, pierce = true, icon = "panorama/images/items/abyssal_blade_png.vtex_c" },
		hex = { menu = "Hex", names = { "item_sheepstick" }, target = "enemy", range = 800, delay = 0.02, icon = "panorama/images/items/sheepstick_png.vtex_c" },
		bloodthorn = { menu = "Bloodthorn", names = { "item_bloodthorn" }, target = "enemy", range = 900, delay = 0.02, icon = "panorama/images/items/bloodthorn_png.vtex_c" },
		orchid = { menu = "Orchid", names = { "item_orchid" }, target = "enemy", range = 900, delay = 0.02, icon = "panorama/images/items/orchid_png.vtex_c" },
		nullifier = { menu = "Nullifier", names = { "item_nullifier" }, target = "enemy", range = 900, delay = 0.15, pierce = true, icon = "panorama/images/items/nullifier_png.vtex_c" },
		shiva = { menu = "Shiva's Guard", names = { "item_shivas_guard" }, target = "none", range = 840, delay = 0.02, ignore_channel = true, icon = "panorama/images/items/shivas_guard_png.vtex_c" },
		veil = { menu = "Veil of Discord", names = { "item_veil_of_discord" }, target = "none", range = 900, delay = 0.02, icon = "panorama/images/items/veil_of_discord_png.vtex_c" },
		gleipnir = { menu = "Gleipnir", names = { "item_gungir" }, target = "point", range = 1100, aoe_edge = 240, delay = 0.20, icon = "panorama/images/items/gungir_png.vtex_c" },
		atos = { menu = "Rod of Atos", names = { "item_rod_of_atos" }, target = "enemy", range = 1100, delay = 0.20, icon = "panorama/images/items/rod_of_atos_png.vtex_c" },
		eul = { menu = "Eul's Scepter", names = { "item_cyclone" }, target = "enemy", range = 550, delay = 0.02, cyclone = 2.5, icon = "panorama/images/items/cyclone_png.vtex_c" },
		wind_waker = { menu = "Wind Waker", names = { "item_wind_waker" }, target = "enemy", range = 550, delay = 0.02, cyclone = 2.5, icon = "panorama/images/items/wind_waker_png.vtex_c" },
		vessel = { menu = "Spirit Vessel", names = { "item_spirit_vessel" }, target = "enemy", range = 750, delay = 0.02, icon = "panorama/images/items/spirit_vessel_png.vtex_c" },
		urn = { menu = "Urn of Shadows", names = { "item_urn_of_shadows" }, target = "enemy", range = 750, delay = 0.02, icon = "panorama/images/items/urn_of_shadows_png.vtex_c" },
		halberd = { menu = "Heaven's Halberd", names = { "item_heavens_halberd" }, target = "enemy", range = 500, delay = 0.02, icon = "panorama/images/items/heavens_halberd_png.vtex_c" },
		diffusal = { menu = "Diffusal Blade", names = { "item_diffusal_blade" }, target = "enemy", range = 600, delay = 0.02, icon = "panorama/images/items/diffusal_blade_png.vtex_c" },
		disperser = { menu = "Disperser", names = { "item_disperser" }, target = "enemy", range = 600, delay = 0.02, icon = "panorama/images/items/disperser_png.vtex_c" },
		force_staff = { menu = "Force Staff", names = { "item_force_staff" }, target = "enemy", range = 550, delay = 0.02, icon = "panorama/images/items/force_staff_png.vtex_c" },
		hurricane_pike = { menu = "Hurricane Pike", names = { "item_hurricane_pike" }, target = "enemy", range = 650, delay = 0.02, icon = "panorama/images/items/hurricane_pike_png.vtex_c" },
		caduceus = { menu = "Caduceus", names = { "item_caduceus", "item_staff_of_caduceus" }, match_pats = { "caduceus" }, target = "enemy", range = 550, delay = 0.02, icon = "panorama/images/items/caduceus_png.vtex_c" },
		blood_grenade = { menu = "Blood Grenade", names = { "item_blood_grenade" }, target = "point", range = 900, aoe_edge = 240, delay = 0.10, icon = "panorama/images/items/blood_grenade_png.vtex_c" },
		refresher = { menu = "Refresher Orb", names = { "item_refresher", "item_refresher_shard" }, target = "none", range = 0, delay = 0.02, icon = "panorama/images/items/refresher_png.vtex_c" },

		-- Defensive / Speed
		bkb = { menu = "Black King Bar", names = { "item_black_king_bar" }, target = "none", range = 0, delay = 0.02, icon = "panorama/images/items/black_king_bar_png.vtex_c" },
		phase_boots = { menu = "Phase Boots", names = { "item_phase_boots" }, target = "none", range = 0, delay = 0.0, ignore_channel = true, icon = "panorama/images/items/phase_boots_png.vtex_c" },
		blade_mail = { menu = "Blade Mail", names = { "item_blade_mail" }, target = "none", range = 0, delay = 0.02, ignore_channel = true, icon = "panorama/images/items/blade_mail_png.vtex_c" },
		lotus = { menu = "Lotus Orb", names = { "item_lotus_orb" }, target = "self", range = 900, delay = 0.02, icon = "panorama/images/items/lotus_orb_png.vtex_c" },
		bloodstone = { menu = "Bloodstone", names = { "item_bloodstone" }, target = "none", range = 0, delay = 0.02, icon = "panorama/images/items/bloodstone_png.vtex_c" },
		pipe = { menu = "Pipe of Insight", names = { "item_pipe" }, target = "none", range = 0, delay = 0.02, icon = "panorama/images/items/pipe_png.vtex_c" },
		crimson = { menu = "Crimson Guard", names = { "item_crimson_guard" }, target = "none", range = 0, delay = 0.02, icon = "panorama/images/items/crimson_guard_png.vtex_c" },
		manta = { menu = "Manta Style", names = { "item_manta" }, target = "none", range = 0, delay = 0.02, icon = "panorama/images/items/manta_png.vtex_c" },
		glimmer = { menu = "Glimmer Cape", names = { "item_glimmer_cape" }, target = "self", range = 600, delay = 0.02, icon = "panorama/images/items/glimmer_cape_png.vtex_c" },
		solar = { menu = "Solar Crest", names = { "item_solar_crest" }, target = "self", range = 900, delay = 0.02, icon = "panorama/images/items/solar_crest_png.vtex_c" },
		silver_edge = { menu = "Silver Edge", names = { "item_silver_edge" }, target = "none", range = 0, delay = 0.02, icon = "panorama/images/items/silver_edge_png.vtex_c" },
		shadow_blade = { menu = "Shadow Blade", names = { "item_invis_sword" }, target = "none", range = 0, delay = 0.02, icon = "panorama/images/items/invis_sword_png.vtex_c" },

		-- Blink
		blink = { menu = "Blink Dagger", names = { "item_overwhelming_blink", "item_arcane_blink", "item_swift_blink", "item_blink" }, target = "point", range = 1200, delay = 0.02, icon = "panorama/images/items/blink_png.vtex_c" },

		-- Neutrals
		fallen_sky = { menu = "Fallen Sky", names = { "item_fallen_sky" }, target = "point", range = 1200, aoe_edge = 260, delay = 1.00, neutral = true, icon = "panorama/images/items/fallen_sky_png.vtex_c" },
		jidi_pollen_bag = { menu = "Jidi Pollen Bag", names = { "item_jidi_pollen_bag" }, target = "none", range = 850, delay = 0.02, neutral = true, icon = "panorama/images/items/jidi_pollen_bag_png.vtex_c" },
		crippling_crossbow = { menu = "Crippling Crossbow", names = { "item_crippling_crossbow" }, target = "enemy", range = 700, delay = 0.15, neutral = true, icon = "panorama/images/items/crippling_crossbow_png.vtex_c" },
		brick = { menu = "Brick", names = { "item_brick" }, target = "enemy", range = 600, delay = 0.15, neutral = true, icon = "panorama/images/items/brick_png.vtex_c" },
		heavy_blade = { menu = "Heavy Blade", names = { "item_heavy_blade" }, target = "point", range = 700, aoe_edge = 200, delay = 0.15, neutral = true, icon = "panorama/images/items/heavy_blade_png.vtex_c" },
		demonicon = { menu = "Book of the Dead", names = { "item_demonicon" }, target = "none", range = 900, delay = 0.02, neutral = true, icon = "panorama/images/items/demonicon_png.vtex_c" },
		riftshadow_prism = { menu = "Riftshadow Prism", names = { "item_riftshadow_prism" }, target = "none", range = 900, delay = 0.02, neutral = true, icon = "panorama/images/items/riftshadow_prism_png.vtex_c" },
		kobold_cup = { menu = "Kobold Cup", names = { "item_kobold_cup" }, target = "none", range = 1000, delay = 0.02, neutral = true, icon = "panorama/images/items/kobold_cup_png.vtex_c" },
		minotaur_horn = { menu = "Minotaur Horn", names = { "item_minotaur_horn" }, target = "none", range = 0, delay = 0.02, neutral = true, icon = "panorama/images/items/minotaur_horn_png.vtex_c" },
		psychic_headband = { menu = "Psychic Headband", names = { "item_psychic_headband" }, target = "enemy", range = 650, delay = 0.02, neutral = true, icon = "panorama/images/items/psychic_headband_png.vtex_c" },
		idol_of_screeauk = { menu = "Idol of Scree'Auk", names = { "item_idol_of_screeauk" }, target = "none", range = 0, delay = 0.02, neutral = true, icon = "panorama/images/items/idol_of_screeauk_png.vtex_c" },
		ash_legion_shield = { menu = "Ash Legion Shield", names = { "item_ash_legion_shield" }, target = "none", range = 0, delay = 0.02, neutral = true, icon = "panorama/images/items/ash_legion_shield_png.vtex_c" },
		metamorphic_mandible = { menu = "Metamorphic Mandible", names = { "item_metamorphic_mandible" }, target = "none", range = 0, delay = 0.02, neutral = true, icon = "panorama/images/items/metamorphic_mandible_png.vtex_c" },
		seeds_of_serenity = { menu = "Seeds of Serenity", names = { "item_seeds_of_serenity" }, target = "point", range = 350, delay = 0.02, neutral = true, icon = "panorama/images/items/seeds_of_serenity_png.vtex_c" },
		polliwog_charm = { menu = "Polliwog Charm", names = { "item_polliwog_charm" }, target = "self", range = 1000, delay = 0.02, neutral = true, icon = "panorama/images/items/polliwog_charm_png.vtex_c" },
		mana_draught = { menu = "Mana Draught", names = { "item_mana_draught" }, target = "none", range = 0, delay = 0.02, neutral = true, icon = "panorama/images/items/mana_draught_png.vtex_c" },
		flicker = { menu = "Flicker", names = { "item_flicker" }, target = "none", range = 0, delay = 0.02, neutral = true, icon = "panorama/images/items/flicker_png.vtex_c" },
	},

	OFF_ORDER = {
		"harpoon", "abyssal", "hex", "bloodthorn", "orchid", "nullifier", "shiva", "veil",
		"gleipnir", "atos", "eul", "wind_waker", "vessel", "urn", "halberd", "diffusal",
		"disperser", "force_staff", "hurricane_pike", "caduceus", "refresher", "blood_grenade",
	},
	DEF_ORDER = {
		"bkb", "phase_boots", "blade_mail", "lotus", "bloodstone", "pipe", "crimson", "manta", "glimmer", "solar",
	},
	NEUTRAL_OFF_ORDER = { "fallen_sky", "jidi_pollen_bag", "crippling_crossbow", "brick", "heavy_blade", "demonicon", "riftshadow_prism", "kobold_cup" },
	NEUTRAL_DEF_ORDER = { "minotaur_horn", "psychic_headband", "idol_of_screeauk", "ash_legion_shield", "metamorphic_mandible", "seeds_of_serenity", "polliwog_charm", "mana_draught", "flicker" },
	ESCAPE_ITEMS_ORDER = {
		"blink", "fallen_sky", "phase_boots", "flicker", "wind_waker", "eul", "force_staff", "hurricane_pike",
		"caduceus", "psychic_headband", "disperser", "manta", "lotus", "bkb", "minotaur_horn",
		"idol_of_screeauk", "glimmer", "silver_edge", "shadow_blade",
	},
	LINK_ORDER = {
		"force_staff", "caduceus", "hurricane_pike", "harpoon", "atos", "eul", "wind_waker",
		"nullifier", "diffusal", "disperser", "halberd", "orchid", "bloodthorn", "hex",
	},

	INSTANT_SELF_ITEMS = {
		shiva = true,
		veil = true,
		bkb = true,
		phase_boots = true,
		blade_mail = true,
		bloodstone = true,
		pipe = true,
		crimson = true,
		manta = true,
		refresher = true,
		jidi_pollen_bag = true,
		demonicon = true,
		riftshadow_prism = true,
		kobold_cup = true,
		minotaur_horn = true,
		idol_of_screeauk = true,
		ash_legion_shield = true,
		metamorphic_mandible = true,
		mana_draught = true,
		flicker = true,
		silver_edge = true,
		shadow_blade = true,
	},

	IGNORE_CHANNEL_ACTIONS = {
		trample = true,
		uproar = true,
		release = true,
		phase_boots = true,
		shiva = true,
		blade_mail = true,
	},

	CYCLONE_MODS = {
		modifier_invoker_tornado = true,
		modifier_invoker_tornado_cyclone = true,
		modifier_eul_cyclone = true,
		modifier_wind_waker = true,
		modifier_windwaker = true,
		modifier_windwaker_cyclone = true,
		modifier_eul_wind_waker_thinker = true,
		modifier_brewmaster_storm_cyclone = true,
	},

	REFLECT_MODS = {
		modifier_item_lotus_orb_active = true,
		modifier_antimage_counterspell = true,
		modifier_item_mirror_shield_delay = true,
	},

	NO_KS_MODS = {
		modifier_dazzle_shallow_grave = true,
		modifier_oracle_false_promise_timer = true,
		modifier_abaddon_borrowed_time = true,
		modifier_skeleton_king_reincarnation_scepter_active = true,
		modifier_troll_warlord_battle_trance = true,
		modifier_item_aeon_disk_buff = true,
		modifier_winter_wyvern_winters_curse = true,
		modifier_winter_wyvern_winters_curse_aura = true,
	},

	DMG_REDUCE_MODS = {
		modifier_ursa_enrage = true,
		modifier_nyx_assassin_burrow = true,
		modifier_medusa_mana_shield = true,
	},

	SAVE_BUFF_MODS = {
		modifier_ghost_state = true,
		modifier_item_ethereal_blade_ethereal = true,
		modifier_item_glimmer_cape_fade = true,
		modifier_item_aeon_disk_buff = true,
		modifier_necrolyte_sadist_active = true,
		modifier_pugna_decrepify = true,
		modifier_windrunner_windrun = true,
		modifier_omniknight_martyr = true,
		modifier_omniknight_guardian_angel = true,
		modifier_dark_seer_surge = true,
		modifier_item_crimson_guard_extra = true,
		modifier_item_solar_crest_armor_addition = true,
		modifier_item_satanic_unholy = true,
	},

	SCEPTER_BREAK_TARGETS = {
		npc_dota_hero_phantom_assassin = true,
		npc_dota_hero_bristleback = true,
		npc_dota_hero_spectre = true,
		npc_dota_hero_huskar = true,
		npc_dota_hero_shredder = true,
		npc_dota_hero_dragon_knight = true,
		npc_dota_hero_tidehunter = true,
		npc_dota_hero_abaddon = true,
		npc_dota_hero_axe = true,
		npc_dota_hero_centaur = true,
		npc_dota_hero_skeleton_king = true,
		npc_dota_hero_necrolyte = true,
		npc_dota_hero_slark = true,
		npc_dota_hero_ursa = true,
		npc_dota_hero_viper = true,
		npc_dota_hero_medusa = true,
		npc_dota_hero_enchantress = true,
		npc_dota_hero_antimage = true,
		npc_dota_hero_tiny = true,
		npc_dota_hero_mars = true,
	},

	PASSIVE_DISPEL_MODS = {
		modifier_item_spirit_vessel_damage = true,
		modifier_item_urn_damage = true,
		modifier_venomancer_venomous_gale = true,
		modifier_queenofpain_shadow_strike = true,
		modifier_slark_pounce_leash = true,
		modifier_crystal_maiden_frostbite = true,
		modifier_rod_of_atos_debuff = true,
		modifier_item_gungir_debuff = true,
		modifier_treant_overgrowth = true,
		modifier_oracle_fortunes_end_purge = true,
		modifier_drow_ranger_frost_arrows_slow = true,
		modifier_skywrath_mage_concussive_shot_slow = true,
	},

	TP_CHANNEL_ABILITIES = {
		item_tpscroll = true,
		item_travel_boots = true,
		item_travel_boots_2 = true,
		tinker_keen_teleport = true,
		furion_teleportation = true,
	},

	PRE_SPELL_ITEMS = {
		harpoon = true,
		abyssal = true,
		hex = true,
		bloodthorn = true,
		orchid = true,
		nullifier = true,
		shiva = true,
		veil = true,
		gleipnir = true,
		atos = true,
	},

	-- Items & spells on enemies that actually interrupt Pulverize and are blocked by BKB
	INTERRUPT_THREAT_ITEMS = {
		item_sheepstick = true,
		item_cyclone = true,
		item_wind_waker = true,
		item_fallen_sky = true,
	},
	BKB_PIERCE_INTERRUPTS = {
		bane_fiends_grip = true,
		pudge_dismember = true,
		pudge_meat_hook = true,
		enigma_black_hole = true,
		faceless_void_chronosphere = true,
		magnataur_reverse_polarity = true,
		beastmaster_primal_roar = true,
		batrider_flaming_lasso = true,
		axe_berserkers_call = true,
		legion_commander_duel = true,
		warlock_rain_of_chaos = true,
		rattletrap_hookshot = true,
		spirit_breaker_nether_strike = true,
		primal_beast_pulverize = true,
		tusk_walrus_punch = true,
		phoenix_supernova = true,
	},
	INTERRUPT_THREAT_SPELLS = {
		earthshaker_fissure = true,
		earthshaker_enchant_totem = true,
		earthshaker_echo_slam = true,
		sven_storm_bolt = true,
		tiny_avalanche = true,
		tiny_toss = true,
		sandking_burrowstrike = true,
		storm_spirit_electric_vortex = true,
		vengefulspirit_magic_missile = true,
		vengefulspirit_nether_swap = true,
		windrunner_shackleshot = true,
		mirana_arrow = true,
		morphling_adaptive_strike_agi = true,
		puck_dream_coil = true,
		zuus_lightning_bolt = true,
		kunkka_torrent = true,
		kunkka_x_marks_the_spot = true,
		kunkka_ghostship = true,
		lina_light_strike_array = true,
		lion_impale = true,
		lion_voodoo = true,
		shadow_shaman_voodoo = true,
		shadow_shaman_shackles = true,
		slardar_slithereen_crush = true,
		tidehunter_ravage = true,
		tidehunter_arm_of_the_deep = true,
		witch_doctor_paralyzing_cask = true,
		enigma_malefice = true,
		bane_nightmare = true,
		sniper_concussive_grenade = true,
		skeleton_king_hellfire_blast = true,
		luna_lucent_beam = true,
		dragon_knight_dragon_tail = true,
		leshrac_split_earth = true,
		dark_seer_vacuum = true,
		huskar_inner_fire = true,
		jakiro_ice_path = true,
		batrider_flamebreak = true,
		doom_bringer_infernal_blade = true,
		spirit_breaker_charge_of_darkness = true,
		gyrocopter_homing_missile = true,
		alchemist_unstable_concoction = true,
		alchemist_unstable_concoction_throw = true,
		invoker_tornado = true,
		invoker_cold_snap = true,
		invoker_deafening_blast = true,
		nevermore_requiem = true,
		brewmaster_earth_hurl_boulder = true,
		chaos_knight_chaos_bolt = true,
		ogre_magi_fireblast = true,
		ogre_magi_unrefined_fireblast = true,
		rubick_telekinesis = true,
		disruptor_glimpse = true,
		nyx_assassin_impale = true,
		nyx_assassin_spiked_carapace = true,
		keeper_of_the_light_blinding_light = true,
		lone_druid_savage_roar = true,
		shadow_demon_disruption = true,
		obsidian_destroyer_astral_imprisonment = true,
		centaur_hoof_stomp = true,
		magnataur_skewer = true,
		magnataur_shockwave = true,
		tusk_snowball = true,
		tusk_ice_shards = true,
		elder_titan_echo_stomp = true,
		elder_titan_echo_stomp_spirit = true,
		earth_spirit_boulder_smash = true,
		earth_spirit_rolling_boulder = true,
		terrorblade_terror_wave = true,
		techies_suicide = true,
		monkey_king_boundless_strike = true,
		pangolier_gyroshell = true,
		pangolier_shield_crash = true,
		dark_willow_cursed_crown = true,
		dark_willow_terrorize = true,
		mars_spear = true,
		mars_gods_rebuke = true,
		snapfire_firesnap_cookie = true,
		snapfire_gobble_up = true,
		hoodwink_bushwhack = true,
		marci_companion_run = true,
		marci_grapple = true,
		primal_beast_onslaught = true,
		primal_beast_rock_throw = true,
		muerta_dead_shot = true,
		ringmaster_tame_the_beasts = true,
		ringmaster_wheel = true,
		largo_frogstomp = true,
		bex_howling_mass = true,
	},

	IMMUNE_STATE_MAP = {
		[Enum.ModifierState.MODIFIER_STATE_DEBUFF_IMMUNE] = true,
		[Enum.ModifierState.MODIFIER_STATE_MAGIC_IMMUNE] = true,
	},

	LINKEN_PROJ_SPEED = {
		atos = 1500,
		nullifier = 1100,
		harpoon = 1400,
	},

	FOUNTAIN_RADIANT = Vector(-7150, -6650, 384),
	FOUNTAIN_DIRE = Vector(7000, 6500, 384),
}

K.ITEM_BY_MENU = {}
for id, def in pairs(K.ITEMS) do
	K.ITEM_BY_MENU[def.menu] = id
end

K.HUD_ITEM_MAP = {}
for _, id in ipairs(K.OFF_ORDER) do
	for _, nm in ipairs(K.ITEMS[id].names) do
		K.HUD_ITEM_MAP[nm] = { id = id, def = K.ITEMS[id], kind = "off" }
	end
end
for _, id in ipairs(K.DEF_ORDER) do
	for _, nm in ipairs(K.ITEMS[id].names) do
		K.HUD_ITEM_MAP[nm] = { id = id, def = K.ITEMS[id], kind = "def" }
	end
end
for _, nm in ipairs(K.ITEMS.blink.names) do
	K.HUD_ITEM_MAP[nm] = { id = "blink", def = K.ITEMS.blink, kind = "blink" }
end
for _, id in ipairs(K.NEUTRAL_OFF_ORDER) do
	for _, nm in ipairs(K.ITEMS[id].names) do
		K.HUD_ITEM_MAP[nm] = { id = id, def = K.ITEMS[id], kind = "neu_off" }
	end
end
for _, id in ipairs(K.NEUTRAL_DEF_ORDER) do
	for _, nm in ipairs(K.ITEMS[id].names) do
		K.HUD_ITEM_MAP[nm] = { id = id, def = K.ITEMS[id], kind = "neu_def" }
	end
end

-- ============================================================================
-- Menu Setup (Heroes -> Hero List -> Primal Beast Pro)
-- ============================================================================
local ui = {}

do
	local tab = UI.Create("Heroes", "Hero List", "Primal Beast Pro")
	tab:Image(K.HERO_ICON)

	-- 1. Main Settings (clean balanced two-column layout)
	local p_main = tab:Create("Main Settings")
	local g_combo = p_main:Create("pbp_group_combo", Enum.GroupSide.Left)
	local g_escape = p_main:Create("pbp_group_escape", Enum.GroupSide.Left)
	local g_items = p_main:Create("pbp_group_items", Enum.GroupSide.Right)
	local g_neutrals = p_main:Create("pbp_group_neutrals", Enum.GroupSide.Right)
	local g_upd = p_main:Create("pbp_group_update", Enum.GroupSide.Right)

	ui.enable = g_combo:Switch("pbp_enable", true, "\u{f011}")
	ui.enable:ToolTip("pbp_enable_tip")
	local g_core = ui.enable:Gear("pbp_gear_core")
	ui.debug = g_core:Switch("pbp_debug", false, "\u{f188}")
	ui.debug:ToolTip("pbp_debug_tip")
	ui.manual_pause = g_core:Slider("pbp_manual_pause", 0.0, 5.0, 0.8, "%.1f s")
	ui.manual_pause:Icon("\u{f017}")
	ui.manual_pause:ToolTip("pbp_manual_pause_tip")
	ui.fog_combo_time = g_core:Slider("pbp_fog_combo_time", 0.0, 2.5, 1.2, "%.1f s")
	ui.fog_combo_time:Icon("\u{f06e}")
	ui.fog_combo_time:ToolTip("pbp_fog_combo_time_tip")
	ui.protect_pulverize = g_core:Switch("pbp_protect_pulverize", true, K.SPELLS.pulverize.icon)
	ui.protect_pulverize:ToolTip("pbp_protect_pulverize_tip")
	ui.shield_smart = g_core:Switch("pbp_shield_smart", true, "\u{f3ed}")
	ui.shield_smart:ToolTip("pbp_shield_smart_tip")
	ui.umbrella_synergy = g_core:Switch("pbp_umbrella_synergy", true, "\u{f0e8}")
	ui.umbrella_synergy:ToolTip("pbp_umbrella_synergy_tip")

	ui.combo_key = g_combo:Bind("pbp_combo_key", Enum.ButtonCode.KEY_MOUSE5, "\u{f11c}")
	ui.combo_key:ToolTip("pbp_combo_key_tip")
	ui.combo_key:Properties(L("pbp_bind_combo"))
	local g_combo_cfg = ui.combo_key:Gear("pbp_gear_combo")
	ui.combo_blink_mode = g_combo_cfg:Combo("pbp_combo_blink_mode", { "pbp_blink_off", "pbp_blink_init", "pbp_blink_smart" }, 2)
	ui.combo_blink_mode:Image(K.ITEMS.blink.icon)
	ui.combo_blink_mode:ToolTip("pbp_combo_blink_mode_tip")
	ui.combo_opener = g_combo_cfg:Combo("pbp_combo_opener", { "pbp_opener_ult", "pbp_opener_onslaught" }, 0)
	ui.combo_opener:Image(K.SPELLS.pulverize.icon)
	ui.combo_opener:ToolTip("pbp_combo_opener_tip")
	ui.combo_onslaught_mode = g_combo_cfg:Combo("pbp_combo_onslaught_mode", { "pbp_ons_off", "pbp_ons_gap", "pbp_ons_always" }, 1)
	ui.combo_onslaught_mode:Image(K.SPELLS.onslaught.icon)
	ui.combo_onslaught_mode:ToolTip("pbp_combo_onslaught_mode_tip")
	ui.combo_ult_q_extend = g_combo_cfg:Switch("pbp_combo_ult_q_extend", true, K.SPELLS.onslaught.icon)
	ui.combo_ult_q_extend:ToolTip("pbp_combo_ult_q_extend_tip")
	ui.combo_trample_overlap = g_combo_cfg:Switch("pbp_combo_trample_overlap", true, K.SPELLS.trample.icon)
	ui.combo_trample_overlap:ToolTip("pbp_combo_trample_overlap_tip")
	ui.combo_pullback = g_combo_cfg:Switch("pbp_pullback", true, "\u{f3e5}")
	ui.combo_pullback:ToolTip("pbp_pullback_tip")
	ui.combo_rock_chain = g_combo_cfg:Switch("pbp_combo_rock_chain", true, K.SPELLS.rock_throw.icon)
	ui.combo_rock_chain:ToolTip("pbp_combo_rock_chain_tip")
	ui.combo_pre_bkb = g_combo_cfg:Switch("pbp_combo_pre_bkb", true, K.ITEMS.bkb.icon)
	ui.combo_pre_bkb:ToolTip("pbp_combo_pre_bkb_tip")
	ui.combo_pre_shiva = g_combo_cfg:Switch("pbp_combo_pre_shiva", true, K.ITEMS.shiva.icon)
	ui.combo_pre_shiva:ToolTip("pbp_combo_pre_shiva_tip")
	ui.combo_pre_blademail = g_combo_cfg:Switch("pbp_combo_pre_blademail", true, K.ITEMS.blade_mail.icon)
	ui.combo_pre_blademail:ToolTip("pbp_combo_pre_blademail_tip")
	ui.combo_bkb_pierce_ult = g_combo_cfg:Switch("pbp_combo_bkb_pierce_ult", true, K.SPELLS.pulverize.icon)
	ui.combo_bkb_pierce_ult:ToolTip("pbp_combo_bkb_pierce_ult_tip")
	ui.aoe_cluster = g_combo_cfg:Switch("pbp_aoe_cluster", true, "\u{f0c0}")
	ui.aoe_cluster:ToolTip("pbp_aoe_cluster_tip")
	ui.combo_onslaught_cancel_btn = g_combo_cfg:Switch("pbp_combo_onslaught_cancel_btn", false, "\u{f00d}")
	ui.combo_onslaught_cancel_btn:ToolTip("pbp_combo_onslaught_cancel_btn_tip")

	ui.onslaught_key = g_combo:Bind("pbp_onslaught_key", Enum.ButtonCode.KEY_NONE, K.SPELLS.onslaught.icon)
	ui.onslaught_key:ToolTip("pbp_onslaught_key_tip")
	ui.onslaught_key:Properties(L("pbp_bind_onslaught"))

	ui.combo_q_key = g_combo:Bind("pbp_combo_q_key", Enum.ButtonCode.KEY_NONE, K.SPELLS.onslaught.icon)
	ui.combo_q_key:ToolTip("pbp_combo_q_key_tip")
	ui.combo_q_key:Properties(L("pbp_bind_combo_q"))

	ui.combo_abilities = g_combo:MultiSelect("pbp_combo_abilities", {
		{ K.SPELLS.onslaught.menu, K.SPELLS.onslaught.icon, true },
		{ K.SPELLS.trample.menu, K.SPELLS.trample.icon, true },
		{ K.SPELLS.uproar.menu, K.SPELLS.uproar.icon, true },
		{ K.SPELLS.rock_throw.menu, K.SPELLS.rock_throw.icon, true },
		{ K.SPELLS.pulverize.menu, K.SPELLS.pulverize.icon, true },
	}, true)
	ui.combo_abilities:Icon("\u{f0d0}")
	ui.combo_abilities:ToolTip("pbp_combo_abilities_tip")

	-- Escape & Wave Clear Settings Group (Left bottom)
	ui.escape_key = g_escape:Bind("pbp_escape_key", Enum.ButtonCode.KEY_NONE, "\u{f70c}")
	ui.escape_key:ToolTip("pbp_escape_key_tip")
	ui.escape_key:Properties(L("pbp_bind_escape"))

	ui.wave_clear_key = g_escape:Bind("pbp_wave_clear_key", Enum.ButtonCode.KEY_NONE, K.SPELLS.trample.icon)
	ui.wave_clear_key:ToolTip("pbp_wave_clear_key_tip")
	ui.wave_clear_key:Properties(L("pbp_bind_wave_clear"))

	ui.escape_dir = g_escape:Combo("pbp_escape_dir", { "pbp_dir_fountain", "pbp_dir_cursor", "pbp_dir_away" }, 0)
	ui.escape_dir:Icon("\u{f124}")
	ui.escape_dir:ToolTip("pbp_escape_dir_tip")

	local esc_list = {}
	for _, id in ipairs(K.ESCAPE_ITEMS_ORDER) do
		local d = K.ITEMS[id]
		esc_list[#esc_list + 1] = { d.menu, d.icon, true }
	end
	ui.escape_items = g_escape:MultiSelect("pbp_escape_items", esc_list, false)
	ui.escape_items:Icon("\u{f3ed}")
	ui.escape_items:ToolTip("pbp_escape_items_tip")
	ui.escape_items:DragAllowed(true)

	ui.escape_onslaught_quick = g_escape:Slider("pbp_escape_onslaught_quick", 0.00, 1.70, 0.55, "%.2f s")
	ui.escape_onslaught_quick:Image(K.SPELLS.onslaught.icon)
	ui.escape_onslaught_quick:ToolTip("pbp_escape_onslaught_quick_tip")

	-- Auto Update Group (Left bottom)
	ui.upd_mode = g_upd:Combo("pbp_upd_mode", { "pbp_upd_m_ask", "pbp_upd_m_auto", "pbp_upd_m_off" }, 0)
	ui.upd_mode:Icon("\u{f021}")
	ui.upd_mode:ToolTip("pbp_upd_mode_tip")
	ui.upd_status = g_upd:Label("pbp_upd_status_lbl", "\u{f05a}")
	ui.upd_check = g_upd:Button("pbp_upd_check", function() end)
	ui.upd_check:Icon("\u{f019}")
	ui.upd_check:ToolTip("pbp_upd_check_tip")
	ui.upd_changelog = g_upd:Button("pbp_upd_changelog", function() end)
	ui.upd_changelog:Icon("\u{f15c}")
	ui.upd_changelog:ToolTip("pbp_upd_changelog_tip")
	ui.upd_reload = g_upd:Button("pbp_upd_reload", function() end)
	ui.upd_reload:Icon("\u{f2f1}")
	ui.upd_reload:ToolTip("pbp_upd_reload_tip")
	ui.upd_reload:Visible(false)

	-- Items Group (Right Top)
	ui.items_enable = g_items:Switch("pbp_items_enable", true, "\u{f1de}")
	ui.items_enable:ToolTip("pbp_items_enable_tip")
	local g_cond = ui.items_enable:Gear("pbp_gear_items")
	ui.bkb_enemies = g_cond:Slider("pbp_bkb_enemies", 1, 5, 2, "%d")
	ui.bkb_enemies:Icon("\u{f0c0}")
	ui.bkb_enemies:ToolTip("pbp_bkb_enemies_tip")
	ui.bkb_hp = g_cond:Slider("pbp_bkb_hp", 10, 90, 50, "%d%%")
	ui.bkb_hp:Icon("\u{f004}")
	ui.bkb_hp:ToolTip("pbp_bkb_hp_tip")
	ui.self_items_outside = g_cond:Switch("pbp_self_items_outside", true, "\u{f3ed}")
	ui.self_items_outside:ToolTip("pbp_self_items_outside_tip")
	ui.auto_wand_faerie = g_cond:Switch("pbp_auto_wand_faerie", true, "panorama/images/items/magic_wand_png.vtex_c")
	ui.auto_wand_faerie:ToolTip("pbp_auto_wand_faerie_tip")
	ui.wand_hp_pct = g_cond:Slider("pbp_wand_hp_pct", 5, 50, 22, "%d%%")
	ui.wand_hp_pct:Icon("\u{f004}")
	ui.hex_no_overlap = g_cond:Switch("pbp_hex_no_overlap", true, "\u{f017}")
	ui.hex_no_overlap:ToolTip("pbp_hex_no_overlap_tip")
	ui.refresher_min_cd = g_cond:Slider("pbp_refresher_min_cd", 1, 4, 2, "%d")
	ui.refresher_min_cd:Icon("\u{f021}")
	ui.refresher_min_cd:ToolTip("pbp_refresher_min_cd_tip")

	local off_list = {}
	for _, id in ipairs(K.OFF_ORDER) do
		local d = K.ITEMS[id]
		off_list[#off_list + 1] = { d.menu, d.icon, id ~= "eul" and id ~= "wind_waker" }
	end
	ui.items = g_items:MultiSelect("pbp_off_items", off_list, false)
	ui.items:Icon("\u{f009}")
	ui.items:ToolTip("pbp_off_items_tip")
	ui.items:DragAllowed(true)

	local def_list = {}
	for _, id in ipairs(K.DEF_ORDER) do
		local d = K.ITEMS[id]
		def_list[#def_list + 1] = {
			d.menu,
			d.icon,
			id == "bkb" or id == "phase_boots" or id == "blade_mail" or id == "lotus" or id == "bloodstone" or id == "pipe" or id == "crimson",
		}
	end
	ui.self_items = g_items:MultiSelect("pbp_self_items", def_list, false)
	ui.self_items:Icon("\u{f3ed}")
	ui.self_items:ToolTip("pbp_self_items_tip")
	ui.self_items:DragAllowed(true)

	local link_list = {}
	for _, id in ipairs(K.LINK_ORDER) do
		local d = K.ITEMS[id]
		link_list[#link_list + 1] = {
			d.menu,
			d.icon,
			id == "force_staff" or id == "caduceus" or id == "hurricane_pike" or id == "harpoon" or id == "atos"
				or id == "eul" or id == "wind_waker" or id == "nullifier" or id == "diffusal"
				or id == "disperser" or id == "halberd" or id == "orchid" or id == "bloodthorn",
		}
	end
	ui.linkens = g_items:MultiSelect("pbp_linkens", link_list, false)
	ui.linkens:Image("panorama/images/items/sphere_png.vtex_c")
	ui.linkens:ToolTip("pbp_linkens_tip")
	ui.linkens:DragAllowed(true)

	-- Neutrals Group (Right Bottom)
	ui.neutrals_enable = g_neutrals:Switch("pbp_neutrals_enable", true, "\u{f005}")
	ui.neutrals_enable:ToolTip("pbp_neutrals_enable_tip")
	local g_neu = ui.neutrals_enable:Gear("pbp_gear_neutrals")
	ui.neutral_save_hp = g_neu:Slider("pbp_neutral_save_hp", 10, 85, 45, "%d%%")
	ui.neutral_save_hp:Icon("\u{f004}")
	ui.fallen_sky_ctrl = g_neu:Switch("pbp_fallen_sky_ctrl", true, K.ITEMS.fallen_sky.icon)
	ui.fallen_sky_ctrl:ToolTip("pbp_fallen_sky_ctrl_tip")

	local noff_list = {}
	for _, id in ipairs(K.NEUTRAL_OFF_ORDER) do
		local d = K.ITEMS[id]
		noff_list[#noff_list + 1] = { d.menu, d.icon, true }
	end
	ui.neutral_off = g_neutrals:MultiSelect("pbp_neutral_off", noff_list, false)
	ui.neutral_off:Icon("\u{f0e7}")
	ui.neutral_off:DragAllowed(true)

	local ndef_list = {}
	for _, id in ipairs(K.NEUTRAL_DEF_ORDER) do
		local d = K.ITEMS[id]
		ndef_list[#ndef_list + 1] = { d.menu, d.icon, id ~= "flicker" }
	end
	ui.neutral_def = g_neutrals:MultiSelect("pbp_neutral_def", ndef_list, false)
	ui.neutral_def:Icon("\u{f3ed}")
	ui.neutral_def:DragAllowed(true)

	-- 2. Abuses & Auto Usage
	local p_auto = tab:Create("Abuses & Auto Usage")
	local g_trample = p_auto:Create("pbp_group_trample", Enum.GroupSide.Left)
	local g_ons = p_auto:Create("pbp_group_onslaught", Enum.GroupSide.Left)
	local g_uproar = p_auto:Create("pbp_group_uproar", Enum.GroupSide.Right)
	local g_auto = p_auto:Create("pbp_group_auto", Enum.GroupSide.Right)

	ui.trample_orbit_enable = g_trample:Switch("pbp_trample_orbit_enable", true, K.SPELLS.trample.icon)
	ui.trample_orbit_enable:ToolTip("pbp_trample_orbit_enable_tip")
	ui.trample_style = g_trample:Combo("pbp_trample_style", { "pbp_trample_s_orbit", "pbp_trample_s_zigzag", "pbp_trample_s_follow" }, 0)
	ui.trample_style:Icon("\u{f021}")
	ui.trample_style:ToolTip("pbp_trample_style_tip")
	ui.trample_auto_phase = g_trample:Switch("pbp_trample_auto_phase", true, K.ITEMS.phase_boots.icon)
	ui.trample_auto_phase:ToolTip("pbp_trample_auto_phase_tip")
	ui.trample_auto_shiva = g_trample:Switch("pbp_trample_auto_shiva", false, K.ITEMS.shiva.icon)
	ui.trample_auto_shiva:ToolTip("pbp_trample_auto_shiva_tip")
	ui.trample_windwaker = g_trample:Switch("pbp_trample_windwaker", false, K.ITEMS.wind_waker.icon)
	ui.trample_windwaker:ToolTip("pbp_trample_windwaker_tip")
	ui.trample_windwaker_hp = g_trample:Slider("pbp_trample_windwaker_hp", 15, 85, 45, "%d%%")
	ui.trample_windwaker_hp:Icon("\u{f004}")
	ui.trample_no_attack = g_trample:Switch("pbp_trample_no_attack", true, "\u{f05e}")
	ui.trample_no_attack:ToolTip("pbp_trample_no_attack_tip")
	ui.trample_no_ult = g_trample:Switch("pbp_trample_no_ult", true, K.SPELLS.pulverize.icon)
	ui.trample_no_ult:ToolTip("pbp_trample_no_ult_tip")
	ui.trample_step_interval = g_trample:Slider("pbp_trample_step_interval", 0.22, 0.65, 0.38, "%.2f s")
	ui.trample_step_interval:Icon("\u{f017}")
	ui.trample_step_interval:ToolTip("pbp_trample_step_interval_tip")

	ui.onslaught_steer = g_ons:Switch("pbp_onslaught_steer", true, K.SPELLS.onslaught.icon)
	ui.onslaught_steer:ToolTip("pbp_onslaught_steer_tip")
	ui.onslaught_auto_release = g_ons:Switch("pbp_onslaught_auto_release", true, K.SPELLS.release.icon)
	ui.onslaught_auto_release:ToolTip("pbp_onslaught_auto_release_tip")
	ui.onslaught_min_charge = g_ons:Slider("pbp_onslaught_min_charge", 0.10, 1.70, 0.45, "%.2f s")
	ui.onslaught_min_charge:Icon("\u{f017}")
	ui.onslaught_min_charge:ToolTip("pbp_onslaught_min_charge_tip")
	ui.onslaught_cancel_danger = g_ons:Switch("pbp_onslaught_cancel_danger", false, "\u{f05e}")
	ui.onslaught_cancel_danger:ToolTip("pbp_onslaught_cancel_danger_tip")
	ui.onslaught_overlap_trample = g_ons:Switch("pbp_onslaught_overlap_trample", true, K.SPELLS.trample.icon)
	ui.onslaught_overlap_trample:ToolTip("pbp_onslaught_overlap_trample_tip")
	ui.onslaught_cliffbrake = g_ons:Switch("pbp_onslaught_cliffbrake", true, "\u{f071}")
	ui.onslaught_cliffbrake:ToolTip("pbp_onslaught_cliffbrake_tip")
	ui.onslaught_multi_line = g_ons:Switch("pbp_onslaught_multi_line", true, "\u{f0c0}")
	ui.onslaught_multi_line:ToolTip("pbp_onslaught_multi_line_tip")
	ui.onslaught_multi_shift = g_ons:Slider("pbp_onslaught_multi_shift", 0, 120, 80, "%d u")
	ui.onslaught_multi_shift:Icon("\u{f337}")
	ui.onslaught_multi_shift:ToolTip("pbp_onslaught_multi_shift_tip")

	ui.auto_uproar = g_uproar:Switch("pbp_auto_uproar", true, K.SPELLS.uproar.icon)
	ui.auto_uproar:ToolTip("pbp_auto_uproar_tip")
	ui.uproar_min_stacks = g_uproar:Slider("pbp_uproar_min_stacks", 1, 6, 5, "%d")
	ui.uproar_min_stacks:Icon("\u{f0e7}")
	ui.uproar_min_stacks:ToolTip("pbp_uproar_min_stacks_tip")
	ui.uproar_pre_combo_stacks = g_uproar:Slider("pbp_uproar_pre_combo_stacks", 1, 6, 2, "%d")
	ui.uproar_pre_combo_stacks:Icon("\u{f0e7}")
	ui.uproar_pre_combo_stacks:ToolTip("pbp_uproar_pre_combo_stacks_tip")
	ui.uproar_scepter_break = g_uproar:Switch("pbp_uproar_scepter_break", true, "panorama/images/items/ultimate_scepter_png.vtex_c")
	ui.uproar_scepter_break:ToolTip("pbp_uproar_scepter_break_tip")
	ui.uproar_save_hp = g_uproar:Slider("pbp_uproar_save_hp", 10, 80, 40, "%d%%")
	ui.uproar_save_hp:Icon("\u{f3ed}")
	ui.uproar_save_hp:ToolTip("pbp_uproar_save_hp_tip")
	ui.uproar_dispel = g_uproar:Switch("pbp_uproar_dispel", true, "\u{f021}")
	ui.uproar_dispel:ToolTip("pbp_uproar_dispel_tip")

	ui.auto_ks = g_auto:Switch("pbp_auto_ks", true, "\u{f54c}")
	ui.auto_ks:ToolTip("pbp_auto_ks_tip")
	ui.ks_tools = g_auto:MultiSelect("pbp_ks_tools", {
		{ K.SPELLS.rock_throw.menu, K.SPELLS.rock_throw.icon, true },
		{ K.SPELLS.uproar.menu, K.SPELLS.uproar.icon, true },
		{ K.SPELLS.pulverize.menu, K.SPELLS.pulverize.icon, true },
		{ K.SPELLS.onslaught.menu, K.SPELLS.onslaught.icon, false },
		{ K.ITEMS.shiva.menu, K.ITEMS.shiva.icon, true },
		{ K.ITEMS.harpoon.menu, K.ITEMS.harpoon.icon, false },
	}, true)
	ui.ks_tools:Icon("\u{f0e7}")
	ui.ks_tools:DragAllowed(true)

	ui.auto_interrupt = g_auto:Switch("pbp_auto_interrupt", true, "\u{f0e7}")
	ui.auto_interrupt:ToolTip("pbp_auto_interrupt_tip")
	ui.interrupt_tp = g_auto:Switch("pbp_interrupt_tp", true, "\u{f3c5}")
	ui.interrupt_tp_fog = g_auto:Switch("pbp_interrupt_tp_fog", false, "\u{f06e}")
	ui.interrupt_tp_fog:ToolTip("pbp_interrupt_tp_fog_tip")
	ui.interrupt_channels = g_auto:Switch("pbp_interrupt_channels", true, "\u{f05e}")
	ui.interrupt_tools = g_auto:MultiSelect("pbp_interrupt_tools", {
		{ K.SPELLS.rock_throw.menu, K.SPELLS.rock_throw.icon, true },
		{ K.SPELLS.onslaught.menu, K.SPELLS.onslaught.icon, false },
		{ K.SPELLS.pulverize.menu, K.SPELLS.pulverize.icon, true },
		{ K.ITEMS.hex.menu, K.ITEMS.hex.icon, true },
		{ K.ITEMS.abyssal.menu, K.ITEMS.abyssal.icon, true },
		{ K.ITEMS.eul.menu, K.ITEMS.eul.icon, true },
	}, true)
	ui.interrupt_tools:Icon("\u{f0d0}")
	ui.interrupt_tools:DragAllowed(true)

	-- 3. Panel Settings
	local p_panels = tab:Create("Panel Settings")
	local g_vis = p_panels:Create("pbp_group_visuals", Enum.GroupSide.Left)

	ui.vis_enable = g_vis:Switch("pbp_vis_enable", true, "\u{f06e}")
	ui.vis_enable:ToolTip("pbp_vis_enable_tip")
	ui.vis_onslaught_line = g_vis:Switch("pbp_vis_onslaught_line", true, K.SPELLS.onslaught.icon)
	ui.vis_onslaught_line:ToolTip("pbp_vis_onslaught_line_tip")
	ui.vis_trample_ring = g_vis:Switch("pbp_vis_trample_ring", true, K.SPELLS.trample.icon)
	ui.vis_trample_ring:ToolTip("pbp_vis_trample_ring_tip")
	ui.vis_uproar_hud = g_vis:Switch("pbp_vis_uproar_hud", true, K.SPELLS.uproar.icon)
	ui.vis_uproar_hud:ToolTip("pbp_vis_uproar_hud_tip")
	ui.vis_rock_range = g_vis:Switch("pbp_vis_rock_range", true, K.SPELLS.rock_throw.icon)
	ui.vis_rock_range:ToolTip("pbp_vis_rock_range_tip")
	ui.vis_killable = g_vis:Switch("pbp_vis_killable", true, "\u{f54c}")
	ui.vis_killable:ToolTip("pbp_vis_killable_tip")
	ui.vis_status_hud = g_vis:Switch("pbp_vis_status_hud", true, "\u{f05a}")
	ui.vis_status_hud:ToolTip("pbp_vis_status_hud_tip")

	-- 4. Additional Settings
	local p_extra = tab:Create("Additional Settings")
	local g_tgt = p_extra:Create("pbp_group_target", Enum.GroupSide.Left)
	local g_unt = p_extra:Create("pbp_group_units", Enum.GroupSide.Left)
	local g_hr = p_extra:Create("pbp_group_hitrun", Enum.GroupSide.Right)
	local g_hud = p_extra:Create("pbp_group_hud_ind", Enum.GroupSide.Right)

	ui.target_style = g_tgt:Combo("pbp_target_style", { "pbp_target_locked", "pbp_target_free" }, 0)
	ui.target_style:Icon("\u{f05b}")
	ui.target_style:ToolTip("pbp_target_style_tip")
	ui.target_radius = g_tgt:Slider("pbp_target_radius", 500, 2200, 1400, "%d")
	ui.target_radius:Icon("\u{f1ce}")
	ui.target_radius:ToolTip("pbp_target_radius_tip")

	ui.target_indicator = g_tgt:Switch("pbp_target_indicator", true, "\u{f06e}")
	local g_tind = ui.target_indicator:Gear("pbp_gear_target_ind")
	ui.target_ind_size = g_tind:Slider("pbp_target_ind_size", 12, 44, 22, "%d")
	ui.target_ind_size:Icon("\u{f065}")
	ui.target_ind_alpha = g_tind:Slider("pbp_target_ind_alpha", 25, 100, 100, "%d%%")
	ui.target_ind_alpha:Icon("\u{f042}")
	ui.target_ind_color = g_tind:ColorPicker("pbp_target_ind_color", Color(255, 118, 82, 225), "\u{f53f}")

	ui.target_tracer = g_tgt:Switch("pbp_target_tracer", true, "\u{f124}")
	ui.target_tracer:ToolTip("pbp_target_tracer_tip")
	ui.target_works_on = g_tgt:MultiSelect("pbp_target_works_on", {
		{ "Illusions", "panorama/images/spellicons/naga_siren_mirror_image_png.vtex_c", false },
		{ "Clones", "panorama/images/spellicons/meepo_divided_we_stand_png.vtex_c", true },
		{ "Spirit Bear", "panorama/images/spellicons/lone_druid_spirit_bear_png.vtex_c", true },
	}, true)
	ui.target_works_on:Icon("\u{f0c0}")
	ui.target_works_on:ToolTip("pbp_target_works_on_tip")
	ui.target_unsafe = g_tgt:Switch("pbp_target_unsafe", false, "\u{f071}")
	ui.target_unsafe:ToolTip("pbp_target_unsafe_tip")

	ui.hitrun = g_hr:Switch("pbp_hitrun", true, "\u{f70c}")
	ui.hitrun:ToolTip("pbp_hitrun_tip")
	ui.attack_in_combo = g_hr:Switch("pbp_attack_in_combo", true, "\u{f0e7}")
	ui.attack_in_combo:ToolTip("pbp_attack_in_combo_tip")
	ui.move_style = g_hr:Combo("pbp_move_style", { "pbp_move_enemy", "pbp_move_cursor", "pbp_move_none" }, 0)
	ui.move_style:Icon("\u{f4d7}")
	ui.move_style:ToolTip("pbp_move_style_tip")
	ui.no_target_mode = g_hr:Combo("pbp_no_target_mode", { "pbp_no_target_move", "pbp_no_target_idle" }, 0)
	ui.no_target_mode:Icon("\u{f245}")
	ui.no_target_mode:ToolTip("pbp_no_target_mode_tip")
	ui.keep_distance = g_hr:Slider("pbp_keep_distance", 0, 100, 0, "%d%%")
	ui.keep_distance:Icon("\u{f337}")
	ui.keep_distance:ToolTip("pbp_keep_distance_tip")

	ui.inv_item_badges = g_hud:Switch("pbp_inv_item_badges", true, "\u{f06e}")
	ui.inv_item_badges:ToolTip("pbp_inv_item_badges_tip")
	ui.inv_hotkey_toggle = g_hud:Switch("pbp_inv_hotkey_toggle", false, "\u{f11c}")
	ui.inv_hotkey_toggle:ToolTip("pbp_inv_hotkey_toggle_tip")
	ui.inv_ctrl_toggle = g_hud:Switch("pbp_inv_ctrl_toggle", false, "\u{f023}")
	ui.inv_ctrl_toggle:ToolTip("pbp_inv_ctrl_toggle_tip")

	ui.unit_control = g_unt:Switch("pbp_unit_control", true, "\u{f0c0}")
	ui.unit_control:ToolTip("pbp_unit_control_tip")
	ui.unit_types = g_unt:MultiSelect("pbp_unit_types", {
		{ "Illusions", "panorama/images/items/manta_png.vtex_c", true },
		{ "Summons", "panorama/images/items/demonicon_png.vtex_c", true },
	}, true)
	ui.unit_types:Icon("\u{f0c0}")
	ui.unit_attack = g_unt:Switch("pbp_unit_attack", true, "\u{f0e7}")

	local function is_bind_hero_ok()
		if not Engine or not Engine.IsInGame or not Engine.IsInGame() then
			return true
		end
		local me = Heroes and Heroes.GetLocal and Heroes.GetLocal() or nil
		if not me or not Entity.IsEntity(me) then
			return true
		end
		return NPC.GetUnitName(me) == K.HERO_NAME
	end

	local function refresh_disabled()
		local on = ui.enable:Get()
		local binds_on = on and is_bind_hero_ok()
		local items_on = on and ui.items_enable:Get()
		local neu_on = on and ui.neutrals_enable:Get()
		local tr_on = on and ui.trample_orbit_enable:Get()
		local ons_rel = on and ui.onslaught_auto_release:Get()
		local up_on = on and ui.auto_uproar:Get()
		local ks_on = on and ui.auto_ks:Get()
		local int_on = on and ui.auto_interrupt:Get()
		local vis_on = on and ui.vis_enable:Get()
		local inv_on = on and ui.inv_item_badges:Get()
		local hr_on = on and ui.hitrun:Get()
		local unt_on = on and ui.unit_control:Get()

		ui.debug:Disabled(not on)
		ui.manual_pause:Disabled(not on)
		ui.fog_combo_time:Disabled(not on)
		ui.protect_pulverize:Disabled(not on)
		ui.shield_smart:Disabled(not on)
		ui.umbrella_synergy:Disabled(not on)

		ui.combo_key:Disabled(not binds_on)
		ui.combo_q_key:Disabled(not binds_on)
		ui.combo_blink_mode:Disabled(not on)
		ui.combo_opener:Disabled(not on)
		ui.combo_onslaught_mode:Disabled(not on)
		ui.combo_ult_q_extend:Disabled(not on)
		ui.combo_trample_overlap:Disabled(not on)
		if ui.combo_pullback then ui.combo_pullback:Disabled(not on) end
		ui.combo_rock_chain:Disabled(not on)
		ui.combo_pre_bkb:Disabled(not on)
		ui.combo_pre_shiva:Disabled(not on)
		ui.combo_pre_blademail:Disabled(not on)
		ui.combo_bkb_pierce_ult:Disabled(not on)
		ui.aoe_cluster:Disabled(not on)
		if ui.combo_onslaught_cancel_btn then ui.combo_onslaught_cancel_btn:Disabled(not on) end
		ui.onslaught_key:Disabled(not binds_on)
		ui.combo_abilities:Disabled(not on)

		ui.items_enable:Disabled(not on)
		ui.bkb_enemies:Disabled(not items_on)
		ui.bkb_hp:Disabled(not items_on)
		ui.self_items_outside:Disabled(not items_on)
		ui.auto_wand_faerie:Disabled(not on)
		ui.wand_hp_pct:Disabled(not on or not ui.auto_wand_faerie:Get())
		ui.hex_no_overlap:Disabled(not items_on)
		ui.refresher_min_cd:Disabled(not items_on)
		ui.items:Disabled(not items_on)
		ui.self_items:Disabled(not items_on)
		ui.linkens:Disabled(not items_on)

		ui.neutrals_enable:Disabled(not on)
		ui.neutral_save_hp:Disabled(not neu_on)
		ui.fallen_sky_ctrl:Disabled(not neu_on)
		ui.neutral_off:Disabled(not neu_on)
		ui.neutral_def:Disabled(not neu_on)

		ui.escape_key:Disabled(not binds_on)
		ui.wave_clear_key:Disabled(not binds_on)
		ui.escape_dir:Disabled(not on)
		ui.escape_items:Disabled(not on)
		ui.escape_onslaught_quick:Disabled(not on)

		ui.trample_orbit_enable:Disabled(not on)
		ui.trample_style:Disabled(not tr_on)
		ui.trample_auto_phase:Disabled(not on)
		ui.trample_auto_shiva:Disabled(not on)
		ui.trample_windwaker:Disabled(not on)
		ui.trample_windwaker_hp:Disabled(not on or not ui.trample_windwaker:Get())
		ui.trample_no_attack:Disabled(not on)
		ui.trample_no_ult:Disabled(not on)
		ui.trample_step_interval:Disabled(not tr_on)

		ui.onslaught_steer:Disabled(not on)
		ui.onslaught_auto_release:Disabled(not on)
		ui.onslaught_min_charge:Disabled(not ons_rel)
		ui.onslaught_cancel_danger:Disabled(not on)
		ui.onslaught_overlap_trample:Disabled(not on)
		if ui.onslaught_cliffbrake then ui.onslaught_cliffbrake:Disabled(not on) end
		if ui.onslaught_multi_line then ui.onslaught_multi_line:Disabled(not on) end
		if ui.onslaught_multi_shift then ui.onslaught_multi_shift:Disabled(not (on and ui.onslaught_multi_line and ui.onslaught_multi_line:Get())) end

		ui.auto_uproar:Disabled(not on)
		ui.uproar_min_stacks:Disabled(not up_on)
		ui.uproar_pre_combo_stacks:Disabled(not up_on)
		ui.uproar_scepter_break:Disabled(not up_on)
		ui.uproar_save_hp:Disabled(not up_on)
		ui.uproar_dispel:Disabled(not up_on)

		ui.auto_ks:Disabled(not on)
		ui.ks_tools:Disabled(not ks_on)
		ui.auto_interrupt:Disabled(not on)
		ui.interrupt_tp:Disabled(not int_on)
		ui.interrupt_tp_fog:Disabled(not (int_on and ui.interrupt_tp:Get()))
		ui.interrupt_channels:Disabled(not int_on)
		ui.interrupt_tools:Disabled(not int_on)

		ui.vis_enable:Disabled(not on)
		ui.vis_onslaught_line:Disabled(not vis_on)
		ui.vis_trample_ring:Disabled(not vis_on)
		ui.vis_uproar_hud:Disabled(not vis_on)
		ui.vis_rock_range:Disabled(not vis_on)
		ui.vis_killable:Disabled(not vis_on)
		ui.vis_status_hud:Disabled(not vis_on)

		ui.target_style:Disabled(not on)
		ui.target_radius:Disabled(not on)
		ui.target_indicator:Disabled(not on)
		ui.target_tracer:Disabled(not on)
		local tgt_ind_on = on and ui.target_indicator:Get()
		local tgt_vis_on = on and (ui.target_indicator:Get() or ui.target_tracer:Get())
		ui.target_ind_size:Disabled(not tgt_ind_on)
		ui.target_ind_alpha:Disabled(not tgt_vis_on)
		ui.target_ind_color:Disabled(not tgt_vis_on)
		ui.target_works_on:Disabled(not on)
		ui.target_unsafe:Disabled(not on)

		ui.hitrun:Disabled(not on)
		ui.attack_in_combo:Disabled(not on)
		ui.move_style:Disabled(not on)
		ui.no_target_mode:Disabled(not on)
		ui.keep_distance:Disabled(not hr_on)

		ui.inv_item_badges:Disabled(not on)
		ui.inv_hotkey_toggle:Disabled(not inv_on)
		ui.inv_ctrl_toggle:Disabled(not inv_on)

		ui.unit_control:Disabled(not on)
		ui.unit_types:Disabled(not unt_on)
		ui.unit_attack:Disabled(not unt_on)
	end

	ui.refresh_disabled = refresh_disabled
	ui.enable:SetCallback(refresh_disabled)
	ui.items_enable:SetCallback(refresh_disabled)
	ui.auto_wand_faerie:SetCallback(refresh_disabled)
	ui.neutrals_enable:SetCallback(refresh_disabled)
	ui.trample_orbit_enable:SetCallback(refresh_disabled)
	ui.trample_windwaker:SetCallback(refresh_disabled)
	ui.onslaught_auto_release:SetCallback(refresh_disabled)
	ui.auto_uproar:SetCallback(refresh_disabled)
	ui.auto_ks:SetCallback(refresh_disabled)
	ui.auto_interrupt:SetCallback(refresh_disabled)
	ui.interrupt_tp:SetCallback(refresh_disabled)
	ui.vis_enable:SetCallback(refresh_disabled)
	ui.target_indicator:SetCallback(refresh_disabled)
	ui.target_tracer:SetCallback(refresh_disabled)
	ui.hitrun:SetCallback(refresh_disabled)
	ui.inv_item_badges:SetCallback(refresh_disabled)
	ui.unit_control:SetCallback(refresh_disabled)
	refresh_disabled()
end

-- ============================================================================
-- Runtime State & Render Cache
-- ============================================================================
local state = {
	enemies = {},
	locked_target = nil,
	preview_target = nil,
	was_in_combo = false,
	was_in_escape = false,
	last_game_time = nil,
	cached_extra_units = {},
	cached_extra_at = 0,
	pending_cast = nil,
	pending_linken = nil,
	item_cast_cd = {},
	last_manual_t = 0,
	last_auto_tick = -1,
	last_move_at = 0,
	last_move_pos = nil,
	last_attack_at = 0,
	last_atk_launch_at = 0,
	last_atk_target = nil,
	last_unit_order_at = 0,
	last_self_item_at = 0,
	last_neutral_save_at = 0,
	last_wand_at = 0,
	last_blink_mode = 2,
	grenade_target_cd = {},
	hex_flight = nil,
	eul_flight = nil,
	atos_flight = nil,
	-- Primal Beast specific state
	onslaught_windup_at = 0,
	onslaught_charge_at = 0,
	onslaught_last_steer_at = 0,
	onslaught_last_steer_pos = nil,
	onslaught_last_release_at = 0,
	onslaught_release_try_at = 0,
	onslaught_manual_cancel_until = 0,
	onslaught_hit_units = {},
	onslaught_hit_at = 0,
	onslaught_hit_target = nil,
	onslaught_follow_cliff_until = 0,
	onslaught_cliff_steer_until = 0,
	onslaught_cliff_steer_offset = nil,
	onslaught_cliff_braked = false,
	onslaught_aim_pos = nil,
	onslaught_pred_pos = nil,
	onslaught_auto_target = nil,
	onslaught_auto_pos = nil,
	onslaught_auto_until = 0,
	fog_tp_starts = {},
	combo_ult_channel = false,
	combo_ult_chan_at = 0,
	combo_ult_ended_at = 0,
	combo_ult_q_pending = false,
	combo_ult_q_queued = false,
	combo_ult_q_active = false,
	combo_ult_q_until = 0,
	combo_ult_q_target = nil,
	combo_post_ult_trample = false,
	combo_force_q_opener = false,
	builtin_pb_widget = nil,
	builtin_pb_conflict = false,
	builtin_pb_checked_at = -1,
	last_bind_hero_ok = nil,
	trample_sign = 1,
	trample_flip_at = 0,
	trample_orbit_ang = 0,
	trample_last_wp = nil,
	trample_last_move_at = 0,
	trample_steps_est = 0,
	trample_last_pos = nil,
	trample_started_at = 0,
	trample_cast_at = 0,
	trample_phase_at = 0,
	trample_ww_at = 0,
	uproar_last_cast_at = 0,
	self_hp_hist = {},
	last_soul_ring_at = -99,
	soul_ring_rebased_at = -99,
	enemy_atk_on_me = {},
	pullback_active = false,
	pullback_last_move_at = 0,
	pullback_manual_until = 0,
	pulverize_started_at = 0,
	pulverize_ended_at = 0,
	rock_throw_last_at = 0,
	escape_blinked_at = 0,
	escape_invis_at = 0,
	killable_cache = {},
	killable_cache_at = 0,
	fountain_cache = nil,
	dbg_cd = {},
	upd = {
		st = "idle",
		latest = nil,
		err = nil,
		remote_notes = nil,
		remote_history = nil,
		head_sha = nil,
		http_seq = 0,
		card_open = false,
		card_mode = "whatsnew",
		card_opened_at = 0,
		card_rect = nil,
		btns = {},
		scroll = 0,
		max_scroll = 0,
		sb_rect = nil,
		sb_drag = nil,
		mouse_down = false,
		layout_cache = nil,
		pending_reload = false,
		force_reload = false,
		reload_at = nil,
		dup_reload_at = nil,
		dup_warn = nil,
		req_id = 0,
		busy_since = 0,
		checked_latest = false,
		auto_shown = nil,
		notified = nil,
		post_checked = false,
		first = true,
		start_clock = os.clock(),
		next_tick = 0,
		last_tick = 0,
		last_lang = nil,
		last_mode = nil,
	},
}

local R = {
	fonts_loaded = false,
	font_n = nil,
	font_b = nil,
	font_panel = nil,
	font_icon = nil,
	hero_img = nil,
	onslaught_img = nil,
	trample_img = nil,
	uproar_img = nil,
	pulverize_img = nil,
	rock_img = nil,
	minimap_rect = nil,
	minimap_rect_at = 0,
	minimap_rect_w = 0,
	text_sz_cache = {},
	text_sz_count = 0,
	ring_lut = {},
	theme = nil,
	theme_at = 0,
	inv_rects = {},
	inv_panels = {},
	inv_rects_at = 0,
	inv_rects_w = 0,
	lower_hud_panel = nil,
	inv_badge_cache = {},
	inv_badge_cache_at = -1,
	badge_hits = {},
	team_player_buf = {},
}

-- ============================================================================
-- Helpers: Math, Queue, Safety & Entity Resolution
-- ============================================================================
local H = {}

function H.clamp(v, lo, hi)
	if v < lo then return lo end
	if v > hi then return hi end
	return v
end

function H.dbg(msg)
	if ui.debug and ui.debug:Get() and Log and type(Log.Write) == "function" then
		Log.Write("[primal_beast] " .. tostring(msg))
	end
end

function H.dbg_throttled(key, interval, msg)
	if not (ui.debug and ui.debug:Get() and Log and type(Log.Write) == "function") then return end
	local t = H.now()
	if (t - (state.dbg_cd[key] or -999)) >= (interval or 0.5) then
		state.dbg_cd[key] = t
		Log.Write("[primal_beast] " .. tostring(msg))
	end
end

function H.now()
	if GameRules and type(GameRules.GetGameTime) == "function" then
		return GameRules.GetGameTime()
	end
	return os.clock()
end

function H.ping()
	if NetChannel and type(NetChannel.GetAvgLatency) == "function" then
		return NetChannel.GetAvgLatency(Enum.Flow.FLOW_OUTGOING) or 0
	end
	return 0
end

function H.copy_vec(v)
	if not v then return nil end
	return Vector(v.x, v.y, v.z)
end

function H.dist2d(a, b)
	local dx = a.x - b.x
	local dy = a.y - b.y
	return math.sqrt(dx * dx + dy * dy)
end

function H.norm2d(x, y)
	local l = math.sqrt(x * x + y * y)
	if l < 0.0001 then return 0, 0, 0 end
	return x / l, y / l, l
end

function H.atan2(y, x)
	if math.atan2 then return math.atan2(y, x) end
	if x > 0 then return math.atan(y / x)
	elseif x < 0 and y >= 0 then return math.atan(y / x) + math.pi
	elseif x < 0 and y < 0 then return math.atan(y / x) - math.pi
	elseif x == 0 and y > 0 then return math.pi * 0.5
	elseif x == 0 and y < 0 then return -math.pi * 0.5
	end
	return 0
end

function H.ground_z(x, y, fallback)
	if World and type(World.GetGroundZ) == "function" then
		return World.GetGroundZ(x, y)
	end
	return fallback or 128
end

function H.extend2d(from_pos, to_pos, dist, fallback_dir)
	local dx, dy, len = H.norm2d(to_pos.x - from_pos.x, to_pos.y - from_pos.y)
	if len < 0.001 then
		if fallback_dir then
			local fx, fy, fl = H.norm2d(fallback_dir.x or 0, fallback_dir.y or 0)
			if fl >= 0.001 then dx, dy = fx, fy else dx, dy = 1, 0 end
		else
			dx, dy = 1, 0
		end
	end
	local x = from_pos.x + dx * dist
	local y = from_pos.y + dy * dist
	return Vector(x, y, H.ground_z(x, y, from_pos.z))
end

function H.clamp_traversable(from_pos, to_pos)
	if not from_pos or not to_pos then return to_pos end
	if not GridNav or type(GridNav.IsTraversable) ~= "function" then return to_pos end
	if GridNav.IsTraversable(to_pos) then return to_pos end
	for frac = 0.85, 0.25, -0.20 do
		local cx = from_pos.x + (to_pos.x - from_pos.x) * frac
		local cy = from_pos.y + (to_pos.y - from_pos.y) * frac
		local pt = Vector(cx, cy, H.ground_z(cx, cy, from_pos.z))
		if GridNav.IsTraversable(pt) then
			return pt
		end
	end
	return to_pos
end

function H.find_traversable_near(from_pos, desired_pos, max_r)
	if not from_pos or not desired_pos then return desired_pos end
	if not GridNav or type(GridNav.IsTraversable) ~= "function" then return desired_pos end
	if GridNav.IsTraversable(desired_pos) then return desired_pos end
	local best, best_d = nil, math.huge
	local radii = { 75, 140 }
	local step = math.pi * 0.25
	for ri = 1, #radii do
		local rad = radii[ri]
		for ai = 0, 7 do
			local ang = ai * step
			local cx = desired_pos.x + math.cos(ang) * rad
			local cy = desired_pos.y + math.sin(ang) * rad
			local pt = Vector(cx, cy, H.ground_z(cx, cy, from_pos.z))
			if (not max_r or H.dist2d(from_pos, pt) <= max_r) and GridNav.IsTraversable(pt) then
				local d = H.dist2d(desired_pos, pt)
				if d < best_d then
					best_d = d
					best = pt
				end
			end
		end
		if best then return best end
	end
	return H.clamp_traversable(from_pos, desired_pos)
end

function H.is_ctrl_down()
	return Input.IsKeyDown(Enum.ButtonCode.KEY_LCONTROL, true)
		or Input.IsKeyDown(Enum.ButtonCode.KEY_RCONTROL, true)
end

function H.queue_len()
	if not Humanizer or type(Humanizer.GetOrderQueue) ~= "function" then return 0 end
	local q = Humanizer.GetOrderQueue()
	return type(q) == "table" and #q or 0
end

function H.humanizer_ready()
	if not ui.umbrella_synergy:Get() then return true end
	return H.queue_len() < 3
end

function H.can_issue_auto_order()
	if not H.humanizer_ready() then return false end
	if ui.umbrella_synergy:Get() and GlobalVars and type(GlobalVars.GetServerTick) == "function" then
		if GlobalVars.GetServerTick() == state.last_auto_tick then
			return false
		end
	end
	return true
end

function H.mark_auto_order_tick()
	if GlobalVars and type(GlobalVars.GetServerTick) == "function" then
		state.last_auto_tick = GlobalVars.GetServerTick()
	end
end

function H.same_entity(a, b)
	if not a or not b then return false end
	if a == b then return true end
	return Entity.IsEntity(a) and Entity.IsEntity(b) and Entity.GetIndex(a) == Entity.GetIndex(b)
end

function H.has_behavior(ent, flag)
	if not ent or type(flag) ~= "number" or not Ability or type(Ability.GetBehavior) ~= "function" then
		return false
	end
	if Entity and type(Entity.IsAbility) == "function" and not Entity.IsAbility(ent) then
		return false
	end
	local raw = Ability.GetBehavior(ent)
	if type(raw) ~= "number" or raw ~= raw or raw == math.huge or raw == -math.huge then
		return false
	end
	if bit and type(bit.band) == "function" then
		local res_b = bit.band(raw, flag)
		if type(res_b) == "number" then return res_b ~= 0 end
	end
	return (math.floor(raw) & math.floor(flag)) ~= 0
end

function H.is_order_for_me(me, data)
	if not me or not data then return false end
	if data.npc then
		return H.same_entity(data.npc, me)
	end
	if data.orderIssuer == Enum.PlayerOrderIssuer.DOTA_ORDER_ISSUER_HERO_ONLY then
		return true
	end
	if data.ability and Entity.IsAbility(data.ability) then
		local an = Ability.GetName(data.ability)
		if an and an ~= "" then
			local my_ab = NPC.GetAbility(me, an)
			if my_ab and H.same_entity(my_ab, data.ability) then return true end
			local my_it = NPC.GetItem(me, an, true)
			if my_it and H.same_entity(my_it, data.ability) then return true end
		end
	end
	if data.orderIssuer == Enum.PlayerOrderIssuer.DOTA_ORDER_ISSUER_SELECTED_UNITS then
		local pl = data.player or Players.GetLocal()
		local sel = pl and Player.GetSelectedUnits(pl) or nil
		if type(sel) == "table" then
			for i = 1, #sel do
				if H.same_entity(sel[i], me) then return true end
			end
		end
	end
	return false
end

function H.is_primal_beast(hero)
	if not hero or not Entity.IsEntity(hero) then return false end
	return NPC.GetUnitName(hero) == K.HERO_NAME
end

function H.sync_bind_hero_state(force)
	local hero_ok = true
	if Engine and Engine.IsInGame and Engine.IsInGame() then
		local me = Heroes and Heroes.GetLocal and Heroes.GetLocal() or nil
		if me and Entity.IsEntity(me) then
			hero_ok = H.is_primal_beast(me)
		end
	end
	if force or state.last_bind_hero_ok ~= hero_ok then
		state.last_bind_hero_ok = hero_ok
		if not hero_ok and R.badge_hits then
			R.badge_hits = {}
		end
		if ui.refresh_disabled then
			ui.refresh_disabled()
		end
	end
	return hero_ok
end

function H.get_me()
	if not Engine.IsInGame() then return nil end
	local me = Heroes.GetLocal()
	if not me or not Entity.IsAlive(me) then return nil end
	if not H.is_primal_beast(me) then return nil end
	return me
end

function H.hp_pct(unit)
	local m = Entity.GetMaxHealth(unit)
	if not m or m <= 0 then return 100 end
	return (Entity.GetHealth(unit) / m) * 100
end

function H.mp_pct(unit)
	local m = NPC.GetMaxMana(unit)
	if not m or m <= 0 then return 100 end
	return (NPC.GetMana(unit) / m) * 100
end

function H.get_forward(unit)
	if not unit or not Entity.GetRotation then return nil end
	local rot = Entity.GetRotation(unit)
	if not rot then return nil end
	return rot:GetForward():Normalized()
end

function H.is_self_cycloned(me)
	return NPC.HasModifier(me, "modifier_eul_cyclone")
		or NPC.HasModifier(me, "modifier_windwaker")
		or NPC.HasModifier(me, "modifier_wind_waker")
		or NPC.HasModifier(me, "modifier_windwaker_cyclone")
end

function H.is_leashed(unit)
	if not unit then return false end
	local ms = Enum.ModifierState
	return ms.MODIFIER_STATE_TETHERED ~= nil and NPC.HasState(unit, ms.MODIFIER_STATE_TETHERED)
end

function H.is_rooted_or_leashed(unit)
	if not unit then return false end
	return NPC.HasState(unit, Enum.ModifierState.MODIFIER_STATE_ROOTED) or H.is_leashed(unit)
end

function H.is_hard_disabled(unit, allow_out_of_game)
	if not unit then return true end
	local ms = Enum.ModifierState
	if NPC.IsStunned(unit)
		or NPC.HasState(unit, ms.MODIFIER_STATE_HEXED)
		or NPC.HasState(unit, ms.MODIFIER_STATE_NIGHTMARED) then
		return true
	end
	if (ms.MODIFIER_STATE_TAUNTED and NPC.HasState(unit, ms.MODIFIER_STATE_TAUNTED))
		or (ms.MODIFIER_STATE_FEARED and NPC.HasState(unit, ms.MODIFIER_STATE_FEARED))
		or (ms.MODIFIER_STATE_COMMAND_RESTRICTED and NPC.HasState(unit, ms.MODIFIER_STATE_COMMAND_RESTRICTED)) then
		return true
	end
	if (not allow_out_of_game) and NPC.HasState(unit, ms.MODIFIER_STATE_OUT_OF_GAME) then
		return true
	end
	return false
end

function H.has_any_mod(unit, set)
	local mods = NPC.GetModifiers(unit)
	if not mods then return false end
	for i = 1, #mods do
		local name = Modifier.GetName(mods[i])
		if name and set[name] then
			return true
		end
	end
	return false
end

function H.is_stealth_protected(me, now)
	if not me then return false end
	local inv_st = NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_INVISIBLE)
	local recent_esc_inv = ((now - (state.escape_invis_at or 0)) <= 0.55)
	if not inv_st and not recent_esc_inv then return false end
	return (not NPC.HasModifier(me, "modifier_item_dustofappearance"))
		and (not NPC.HasModifier(me, "modifier_truesight"))
		and (not NPC.HasModifier(me, "modifier_gem_active"))
end

function H.is_manual_paused(now)
	local pause = ui.manual_pause:Get() or 0
	if pause <= 0 then return false end
	return (now - state.last_manual_t) < pause
end

function H.get_fountain_pos(me)
	local my_team = Entity.GetTeamNum(me)
	local fc = state.fountain_cache
	if fc and fc.team == my_team and fc.pos then
		return fc.pos
	end
	local now = H.now()
	if not fc or fc.team ~= my_team or (now - (fc.at or 0)) >= 2.0 then
		local found = nil
		for _, u in ipairs(NPCs.GetAll() or {}) do
			if u and Entity.IsAlive(u) and Entity.GetTeamNum(u) == my_team then
				local un = NPC.GetUnitName(u)
				if un and (un == "dota_fountain" or un:find("fountain", 1, true)) then
					local up = Entity.GetAbsOrigin(u)
					if up then
						found = H.copy_vec(up)
						break
					end
				end
			end
		end
		state.fountain_cache = { team = my_team, pos = found, at = now }
		if found then return found end
	end
	if my_team == Enum.TeamNum.TEAM_RADIANT then
		return K.FOUNTAIN_RADIANT
	end
	return K.FOUNTAIN_DIRE
end

-- ============================================================================
-- Primal Beast Ability & Modifier Inspection
-- ============================================================================
function H.get_aoe_bonus(me)
	if NPC.GetModifierProperty and Enum.ModifierFunction and Enum.ModifierFunction.MODIFIER_PROPERTY_AOE_BONUS_CONSTANT then
		return NPC.GetModifierProperty(me, Enum.ModifierFunction.MODIFIER_PROPERTY_AOE_BONUS_CONSTANT) or 0
	end
	return 0
end

function H.has_scepter(me)
	return (NPC.HasScepter and NPC.HasScepter(me))
		or NPC.HasModifier(me, "modifier_item_ultimate_scepter")
		or NPC.HasModifier(me, "modifier_item_ultimate_scepter_consumed")
		or (NPC.GetItem(me, "item_ultimate_scepter", true) ~= nil)
end

function H.has_shard(me)
	if NPC.HasShard and NPC.HasShard(me) then return true end
	local rt = NPC.GetAbility(me, K.SPELLS.rock_throw.ability)
	return rt ~= nil and Ability.GetLevel(rt) > 0 and not Ability.IsHidden(rt)
end

function H.has_uproar_dispel_talent(me)
	local uproar = NPC.GetAbility(me, K.SPELLS.uproar.ability)
	if uproar and (Ability.GetLevelSpecialValueFor(uproar, "should_dispell") or 0) > 0 then
		return true
	end
	local tal = NPC.GetAbility(me, "special_bonus_unique_primal_beast_roar_dispells")
	return tal ~= nil and (Ability.GetLevel(tal) or 0) > 0
end

function H.get_uproar_stacks(me)
	local m = NPC.GetModifier(me, K.MODS.uproar)
	if m then
		return Modifier.GetStackCount(m) or 0
	end
	local mods = NPC.GetModifiers(me)
	if mods then
		for i = 1, #mods do
			local nm = Modifier.GetName(mods[i]) or ""
			if nm:find("uproar", 1, true) and not nm:find("roared", 1, true) and not nm:find("slow", 1, true) then
				return Modifier.GetStackCount(mods[i]) or 0
			end
		end
	end
	return 0
end

function H.is_roared(me)
	if NPC.HasModifier(me, K.MODS.roared_self) then return true end
	local mods = NPC.GetModifiers(me)
	if mods then
		for i = 1, #mods do
			local nm = Modifier.GetName(mods[i]) or ""
			if nm:find("primal_beast_roar", 1, true) then
				return true
			end
		end
	end
	return false
end

function H.is_trampling(me)
	return NPC.HasModifier(me, K.MODS.trample)
end

function H.ult_blocked_by_trample(me)
	if not (ui.trample_no_ult ~= nil and ui.trample_no_ult:Get()) then return false end
	return H.is_trampling(me) or ((H.now() - (state.trample_cast_at or 0)) < 0.35)
end

function H.trample_remaining(me, now)
	local m = NPC.GetModifier(me, K.MODS.trample)
	if not m then return 0 end
	local dt = Modifier.GetDieTime(m) or 0
	if dt > 0 then return math.max(0, dt - (now or H.now())) end
	return math.max(0, 5.5 - ((now or H.now()) - (state.trample_started_at or 0)))
end

function H.get_onslaught_phase(me)
	local mw = NPC.GetModifier(me, K.MODS.onslaught_windup)
	if mw then return "windup", mw end
	local mc = NPC.GetModifier(me, K.MODS.onslaught_charge)
	if mc then return "charge", mc end
	return nil, nil
end

function H.onslaught_ready_now(me)
	local ent, def = H.get_action_entity(me, "onslaught")
	if not ent or not def then return false end
	if Ability.GetLevel(ent) <= 0 or Ability.IsHidden(ent) or not Ability.IsActivated(ent) then return false end
	if Ability.GetCooldown(ent) > 0.05 then return false end
	if (Ability.GetManaCost(ent) or 0) > (NPC.GetMana(me) or 0) then return false end
	if NPC.IsSilenced(me) or H.is_rooted_or_leashed(me) then return false end
	return true
end

-- True when the post-Pulverize Onslaught stun extension is enabled and Q will be ready to cast after the channel.
function H.combo_ult_q_armed(me)
	return ui.combo_ult_q_extend ~= nil and ui.combo_ult_q_extend:Get()
		and ui.combo_abilities:Get(K.SPELLS.onslaught.menu)
		and H.onslaught_ready_now(me)
end

function H.pulverize_ready_in_combo(me)
	if not ui.combo_abilities:Get(K.SPELLS.pulverize.menu) then return false end
	local ult = H.get_action_entity(me, "pulverize")
	if not ult or Ability.GetLevel(ult) <= 0 or Ability.IsHidden(ult) or not Ability.IsActivated(ult) then return false end
	if Ability.GetCooldown(ult) > 0.05 then return false end
	if (Ability.GetManaCost(ult) or 0) > (NPC.GetMana(me) or 0) then return false end
	return true
end

function H.is_pulverizing(me)
	if not me then return false end
	if NPC.HasModifier(me, K.MODS.pulverize_self) then return true end
	if NPC.IsChannellingAbility and NPC.IsChannellingAbility(me) then
		local ca = NPC.GetChannellingAbility and NPC.GetChannellingAbility(me) or nil
		if ca and Ability.GetName(ca) == K.SPELLS.pulverize.ability then
			return true
		end
	end
	if state.pending_cast and state.pending_cast.id == "pulverize" and H.now() < state.pending_cast.until_at then
		return true
	end
	return false
end

function H.get_pulverize_remaining(me, now)
	if not me then return 99 end
	local t = now or H.now()
	local m = NPC.GetModifier(me, K.MODS.pulverize_self)
	if m then
		local dt = Modifier.GetDieTime and (Modifier.GetDieTime(m) or 0) or 0
		if dt > 0 then return math.max(0, dt - t) end
	end
	if NPC.IsChannellingAbility and NPC.IsChannellingAbility(me) then
		local ca = NPC.GetChannellingAbility and NPC.GetChannellingAbility(me) or nil
		if ca and Ability.GetName(ca) == K.SPELLS.pulverize.ability and Ability.GetChannelStartTime and Ability.GetChannelTime then
			local st = Ability.GetChannelStartTime(ca) or 0
			local tot = Ability.GetChannelTime(ca) or 0
			if st > 0 and tot > 0 then
				return math.max(0, (st + tot) - t)
			end
		end
	end
	return 99
end

function H.is_hero_channelling(me)
	if not me or not NPC.IsChannellingAbility(me) then return false end
	return true
end

function H.get_trample_radius(me, tr_ab)
	local ab = tr_ab or NPC.GetAbility(me, K.SPELLS.trample.ability)
	local base_r = (ab and Ability.GetLevelSpecialValueFor(ab, "effect_radius")) or 200
	if base_r <= 0 then base_r = 200 end
	return base_r + H.get_aoe_bonus(me)
end

function H.get_onslaught_stats(me, q_ab)
	local ab = q_ab or NPC.GetAbility(me, K.SPELLS.onslaught.ability)
	local spd = (ab and Ability.GetLevelSpecialValueFor(ab, "charge_speed")) or 1200
	if spd <= 0 then spd = 1200 end
	local max_ct = (ab and Ability.GetLevelSpecialValueFor(ab, "max_charge_time")) or 1.7
	if max_ct <= 0 then max_ct = 1.7 end
	local cup_t = (ab and Ability.GetLevelSpecialValueFor(ab, "chargeup_time")) or 2.2
	if cup_t <= 0 then cup_t = 2.2 end
	local max_d = (ab and Ability.GetLevelSpecialValueFor(ab, "max_distance")) or 2000
	if max_d <= 0 then max_d = 2000 end
	local base_p = (ab and Ability.GetLevelSpecialValueFor(ab, "base_power")) or 0.05
	if base_p <= 0 then base_p = 0.05 end
	local kb_r = (ab and Ability.GetLevelSpecialValueFor(ab, "knockback_radius")) or 190
	if kb_r <= 0 then kb_r = 190 end
	local kb_dmg = (ab and Ability.GetLevelSpecialValueFor(ab, "knockback_damage")) or 170
	if kb_dmg <= 0 then
		local lvl = ab and (Ability.GetLevel(ab) or 1) or 1
		local tbl = { 75, 170, 265, 360 }
		kb_dmg = tbl[lvl] or 170
	end
	return spd, max_ct, cup_t, max_d, base_p, kb_r, kb_dmg
end

function H.get_rock_stats(me, rt_ab)
	local ab = rt_ab or NPC.GetAbility(me, K.SPELLS.rock_throw.ability)
	local def_min = K.SPELLS.rock_throw.min_range or 550
	local min_r = (ab and Ability.GetLevelSpecialValueFor(ab, "min_range")) or def_min
	if min_r <= 0 then min_r = def_min end
	local max_r = (ab and Ability.GetCastRange(ab)) or 1800
	if max_r <= 0 then max_r = 1800 end
	local imp_r = ((ab and Ability.GetLevelSpecialValueFor(ab, "impact_radius")) or 225) + H.get_aoe_bonus(me)
	local min_t = (ab and Ability.GetLevelSpecialValueFor(ab, "min_travel_time")) or 0.65
	if min_t <= 0 then min_t = 0.65 end
	local max_t = (ab and Ability.GetLevelSpecialValueFor(ab, "max_travel_time")) or 1.75
	if max_t <= 0 then max_t = 1.75 end
	local base_dmg = (ab and Ability.GetLevelSpecialValueFor(ab, "base_damage")) or 300
	if base_dmg <= 0 then base_dmg = 300 end
	local str_pct = (ab and Ability.GetLevelSpecialValueFor(ab, "damage_str_pct")) or 100
	local str = (Hero and Hero.GetStrengthTotal and Hero.GetStrengthTotal(me)) or 0
	return min_r, max_r, imp_r, min_t, max_t, base_dmg + str * (str_pct / 100.0)
end

function H.rock_throw_bounds(min_r, max_r, imp_r)
	local lo = min_r - imp_r + 50
	local hi = max_r + imp_r - 50
	return lo, hi, min_r + 12, max_r - 12, imp_r - 35
end

function H.clamp_rock_throw_aim(mp, target_pos, min_r, max_r, imp_r)
	local _, _, clamp_min, clamp_max, max_err = H.rock_throw_bounds(min_r, max_r, imp_r)
	local d = H.dist2d(mp, target_pos)
	local aim = target_pos
	if d < clamp_min then
		aim = H.extend2d(mp, target_pos, clamp_min)
	elseif d > clamp_max then
		aim = H.extend2d(mp, target_pos, clamp_max)
	end
	return aim, d, H.dist2d(aim, target_pos) <= max_err, H.clamp(d, clamp_min, clamp_max)
end

function H.get_uproar_radius(me, up_ab)
	local ab = up_ab or NPC.GetAbility(me, K.SPELLS.uproar.ability)
	local r = (ab and Ability.GetLevelSpecialValueFor(ab, "radius")) or 900
	if r <= 0 then r = 900 end
	return r + H.get_aoe_bonus(me)
end

-- ============================================================================
-- Item & Cast Engine
-- ============================================================================
function H.find_item_by_menu(menu_name)
	local id = K.ITEM_BY_MENU[menu_name]
	if id then return id, K.ITEMS[id] end
	return nil, nil
end

function H.is_hud_item_enabled(id, kind)
	local def = K.ITEMS[id]
	if not def then return false end
	if kind == "blink" or id == "blink" then
		return ui.items_enable:Get() and ui.combo_blink_mode:Get() > 0
	elseif kind == "neu_off" then
		return ui.neutrals_enable:Get() and ui.neutral_off:Get(def.menu)
	elseif kind == "neu_def" then
		return ui.neutrals_enable:Get() and ui.neutral_def:Get(def.menu)
	elseif def.neutral then
		return ui.neutrals_enable:Get() and (ui.neutral_off:Get(def.menu) or ui.neutral_def:Get(def.menu))
	elseif kind == "def" or id == "bkb" or id == "phase_boots" or id == "blade_mail" or id == "lotus"
		or id == "bloodstone" or id == "pipe" or id == "crimson" or id == "manta" or id == "glimmer" or id == "solar" then
		return ui.items_enable:Get() and ui.self_items:Get(def.menu)
	end
	return ui.items_enable:Get() and ui.items:Get(def.menu)
end

function H.toggle_hud_item(id, kind)
	local def = K.ITEMS[id]
	if not def then return end
	if kind == "blink" or id == "blink" then
		if not ui.items_enable:Get() or ui.combo_blink_mode:Get() == 0 then
			if not ui.items_enable:Get() then ui.items_enable:Set(true) end
			if ui.combo_blink_mode:Get() == 0 then
				ui.combo_blink_mode:Set(state.last_blink_mode or 2)
			end
		else
			state.last_blink_mode = ui.combo_blink_mode:Get()
			ui.combo_blink_mode:Set(0)
		end
	elseif kind == "neu_off" then
		if not ui.neutrals_enable:Get() then
			ui.neutrals_enable:Set(true)
			ui.neutral_off:Set(def.menu, true)
		else
			ui.neutral_off:Set(def.menu, not ui.neutral_off:Get(def.menu))
		end
	elseif kind == "neu_def" then
		if not ui.neutrals_enable:Get() then
			ui.neutrals_enable:Set(true)
			ui.neutral_def:Set(def.menu, true)
		else
			ui.neutral_def:Set(def.menu, not ui.neutral_def:Get(def.menu))
		end
	elseif kind == "def" then
		if not ui.items_enable:Get() then
			ui.items_enable:Set(true)
			ui.self_items:Set(def.menu, true)
		else
			ui.self_items:Set(def.menu, not ui.self_items:Get(def.menu))
		end
	else
		if not ui.items_enable:Get() then
			ui.items_enable:Set(true)
			ui.items:Set(def.menu, true)
		else
			ui.items:Set(def.menu, not ui.items:Get(def.menu))
		end
	end
	R.inv_badge_cache_at = -1
	if ui.refresh_disabled then ui.refresh_disabled() end
	H.dbg("Toggled HUD item: " .. tostring(id))
end

function H.get_action_entity(me, id)
	if K.SPELLS[id] then
		local def = K.SPELLS[id]
		return NPC.GetAbility(me, def.ability), def, id
	elseif K.ITEMS[id] then
		local def = K.ITEMS[id]
		for i = 1, #def.names do
			local it = NPC.GetItem(me, def.names[i], true)
			if it and Item.IsItemEnabled(it) then
				return it, def, id
			end
		end
		if def.match_pats then
			for slot = 0, 5 do
				local it = NPC.GetItemByIndex(me, slot)
				if it and Item.IsItemEnabled(it) then
					local nn = (Ability.GetName(it) or ""):lower()
					for pi = 1, #def.match_pats do
						if nn:find(def.match_pats[pi], 1, true) then
							return it, def, id
						end
					end
				end
			end
		end
		if def.neutral then
			local neu = NPC.GetItemByIndex(me, 16)
			if neu and Item.IsItemEnabled(neu) then
				local nn = Ability.GetName(neu)
				for i = 1, #def.names do
					if nn == def.names[i] then
						return neu, def, id
					end
				end
			end
		end
		return nil, def, id
	end
	return nil, nil, id
end

function H.can_cast_action(me, id, allow_ignore_channel)
	local ent, def = H.get_action_entity(me, id)
	if not ent or not def then return false, nil, def end
	local now = H.now()
	if state.item_cast_cd and (state.item_cast_cd[ent] or 0) > now then
		return false, ent, def
	end
	local mana = NPC.GetMana(me)
	local cycloned = H.is_self_cycloned(me)
	if H.is_hard_disabled(me, cycloned) then
		return false, ent, def
	end
	if cycloned then
		return false, ent, def
	end

	local pulv_active = H.is_pulverizing(me)
	if pulv_active and (not K.IGNORE_CHANNEL_ACTIONS[id] or not allow_ignore_channel) then
		return false, ent, def
	end

	local ons_phase = H.get_onslaught_phase(me)
	if ons_phase ~= nil and id ~= "release" and id ~= "trample" and id ~= "uproar" and id ~= "phase_boots" and id ~= "shiva" and id ~= "blade_mail" then
		return false, ent, def
	end

	if K.SPELLS[id] then
		if id ~= "release" and Ability.GetLevel(ent) <= 0 then return false, ent, def end
		if (id == "onslaught") and H.is_rooted_or_leashed(me) then return false, ent, def end
		if id ~= "release" and Ability.IsHidden(ent) then return false, ent, def end
		if not Ability.IsActivated(ent) then return false, ent, def end
		if id ~= "release" and Ability.IsInAbilityPhase and Ability.IsInAbilityPhase(ent) then return false, ent, def end
		if id == "uproar" and H.get_uproar_stacks(me) <= 0 then return false, ent, def end
		if Ability.GetCooldown(ent) > 0.05 then return false, ent, def end
		if mana < Ability.GetManaCost(ent) then return false, ent, def end
		if NPC.IsSilenced(me) then return false, ent, def end
		return true, ent, def
	else
		if Item.RequiresCharges(ent) and Item.GetCurrentCharges(ent) <= 0 then
			return false, ent, def
		end
		if Ability.GetCooldown(ent) > 0.05 then return false, ent, def end
		if mana < Ability.GetManaCost(ent) then return false, ent, def end
		if (id == "blink" or id == "fallen_sky" or id == "flicker" or id == "harpoon") and H.is_rooted_or_leashed(me) then
			return false, ent, def
		end
		if NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_MUTED) then
			return false, ent, def
		end
		if not (pulv_active and K.IGNORE_CHANNEL_ACTIONS[id]) then
			if not Ability.IsCastable(ent, mana) then return false, ent, def end
		end
		return true, ent, def
	end
end

function H.get_blink_max_range(me, ent)
	local bonus = (me and NPC.GetCastRangeBonus and NPC.GetCastRangeBonus(me)) or 0
	local br = (ent and Ability.GetLevelSpecialValueFor(ent, "blink_range")) or 0
	if br > 0 then return br + bonus end
	local an = (ent and Ability.GetName(ent)) or ""
	if an == "item_arcane_blink" then return 1400 + bonus end
	local r = (ent and Ability.GetCastRange(ent)) or 0
	if r > 200 and r <= 3000 then
		if bonus > 0 and r <= 1205 then return r + bonus end
		return r
	end
	return 1200 + bonus
end

function H.spell_cast_range(me, ent, def, id)
	if id == "blink" then
		return H.get_blink_max_range(me, ent)
	elseif id == "shiva" then
		local br = ent and Ability.GetLevelSpecialValueFor(ent, "blast_radius") or 0
		if br > 0 then return br + H.get_aoe_bonus(me) end
		return (def and def.range or 840) + H.get_aoe_bonus(me)
	elseif id == "pulverize" then
		local r = ent and Ability.GetCastRange(ent) or 200
		if r <= 0 then r = 200 end
		return r + ((me and NPC.GetCastRangeBonus and NPC.GetCastRangeBonus(me)) or 0)
	elseif id == "rock_throw" then
		local r = ent and Ability.GetCastRange(ent) or 1800
		if r <= 0 then r = 1800 end
		return r + ((me and NPC.GetCastRangeBonus and NPC.GetCastRangeBonus(me)) or 0)
	end
	local r = ent and Ability.GetCastRange(ent) or 0
	if r <= 0 then r = def and def.range or 0 end
	return r
end

function H.is_blink_ready(me)
	if not ui.items_enable:Get() or ui.combo_blink_mode:Get() == 0 then return false, nil end
	if H.is_rooted_or_leashed(me) then return false, nil end
	local ok, ent = H.can_cast_action(me, "blink", false)
	return ok == true, ent
end

function H.spell_amp(me)
	local base = (NPC.GetBaseSpellAmp and NPC.GetBaseSpellAmp(me)) or 0
	if base > 1.0 then base = base / 100.0 end
	local mod_amp = 0
	if NPC.GetModifierProperty and Enum.ModifierFunction and Enum.ModifierFunction.MODIFIER_PROPERTY_SPELL_AMPLIFY_PERCENTAGE then
		mod_amp = mod_amp + (NPC.GetModifierProperty(me, Enum.ModifierFunction.MODIFIER_PROPERTY_SPELL_AMPLIFY_PERCENTAGE) or 0)
	end
	if NPC.GetModifierPropertyHighest and Enum.ModifierFunction and Enum.ModifierFunction.MODIFIER_PROPERTY_SPELL_AMPLIFY_PERCENTAGE_UNIQUE then
		mod_amp = mod_amp + (NPC.GetModifierPropertyHighest(me, Enum.ModifierFunction.MODIFIER_PROPERTY_SPELL_AMPLIFY_PERCENTAGE_UNIQUE) or 0)
	end
	local pct = (mod_amp ~= 0) and (mod_amp / 100.0) or base
	return H.clamp(pct, 0, 2.5)
end

function H.magic_damage_to(me, target, raw_dmg)
	if raw_dmg <= 0 then return 0 end
	local amp = H.spell_amp(me)
	local mult = NPC.GetMagicalArmorDamageMultiplier(target) or 0.75
	local dmg = raw_dmg * (1.0 + amp) * mult
	if NPC.HasModifier(target, "modifier_item_ethereal_blade_ethereal") or NPC.HasModifier(target, "modifier_ghost_state") then
		dmg = dmg * 1.30
	end
	local barriers = NPC.GetBarriers and NPC.GetBarriers(target) or nil
	if type(barriers) == "table" then
		local absorb = 0
		if barriers.magic and barriers.magic.current then absorb = absorb + barriers.magic.current end
		if barriers.all and barriers.all.current then absorb = absorb + barriers.all.current end
		dmg = math.max(0, dmg - absorb)
	end
	return dmg
end

function H.phys_damage_to(me, target, raw_dmg, is_spell)
	if raw_dmg <= 0 then return 0 end
	local mult = (NPC.GetArmorDamageMultiplier and NPC.GetArmorDamageMultiplier(target)) or 0.70
	local amp = is_spell and (1.0 + H.spell_amp(me)) or 1.0
	local dmg = raw_dmg * amp * mult
	local barriers = NPC.GetBarriers and NPC.GetBarriers(target) or nil
	if type(barriers) == "table" then
		local absorb = 0
		if barriers.physical and barriers.physical.current then absorb = absorb + barriers.physical.current end
		if barriers.all and barriers.all.current then absorb = absorb + barriers.all.current end
		dmg = math.max(0, dmg - absorb)
	end
	return dmg
end

function H.cast_order(me, id, target, pos, fast, queue)
	local q = (queue == true)
	local ef = (not q) and (fast == true)
	local max_q = ef and 7 or 5
	if H.queue_len() >= max_q then return false end
	local ent, def = H.get_action_entity(me, id)
	if not ent or not def then return false end
	local now = H.now()
	local fwd = H.get_forward(me)

	if def.target == "self" then
		Ability.CastTarget(ent, me, q, false, ef, K.ORDER_ID)
		state.item_cast_cd[ent] = now + 0.16
		return true, ent, Entity.GetAbsOrigin(me)
	elseif def.target == "none" then
		Ability.CastNoTarget(ent, q, false, ef, K.ORDER_ID)
		if id == "refresher" then
			state.item_cast_cd = {}
		elseif id == "release" then
			state.onslaught_last_release_at = now
			state.onslaught_release_try_at = now
			state.item_cast_cd[ent] = now + 0.25
		elseif id == "trample" then
			state.trample_started_at = now
			state.trample_cast_at = now
			state.item_cast_cd[ent] = now + 0.22
		elseif id == "uproar" then
			state.uproar_last_cast_at = now
			state.item_cast_cd[ent] = now + 0.22
		else
			state.item_cast_cd[ent] = now + 0.16
		end
		return true, ent, Entity.GetAbsOrigin(me)
	elseif def.target == "enemy" then
		if not target or not Entity.IsEntity(target) then return false end
		Ability.CastTarget(ent, target, q, false, ef, K.ORDER_ID)
		if id == "pulverize" then
			state.pulverize_started_at = now
			state.item_cast_cd[ent] = now + 0.55
		else
			state.item_cast_cd[ent] = now + 0.16
		end
		return true, ent, Entity.GetAbsOrigin(target)
	elseif pos then
		if K.ITEMS[id] and H.has_behavior(ent, Enum.AbilityBehavior.DOTA_ABILITY_BEHAVIOR_NO_TARGET) then
			Ability.CastNoTarget(ent, q, false, ef, K.ORDER_ID)
			state.item_cast_cd[ent] = now + 0.16
			return true, ent, Entity.GetAbsOrigin(me)
		end

		local cast_pos = H.copy_vec(pos)
		local mp = Entity.GetAbsOrigin(me)
		if id == "blink" then
			local cr = H.get_blink_max_range(me, ent)
			local max_d = math.max(200, cr - 18)
			if mp and H.dist2d(mp, cast_pos) > max_d then
				cast_pos = H.extend2d(mp, cast_pos, max_d, fwd)
			end
		elseif id == "onslaught" then
			if mp and H.dist2d(mp, cast_pos) < 80 then
				cast_pos = H.extend2d(mp, cast_pos, 450, fwd)
			end
			state.onslaught_aim_pos = H.copy_vec(cast_pos)
		elseif id == "rock_throw" then
			local min_r, max_r = H.get_rock_stats(me, ent)
			if mp then
				local d = H.dist2d(mp, cast_pos)
				if d < min_r then return false end
				if d > max_r - 12 then
					cast_pos = H.extend2d(mp, cast_pos, max_r - 12, fwd)
				end
			end
			state.rock_throw_last_at = now
		elseif def.target == "point" then
			local cr = H.spell_cast_range(me, ent, def, id)
			local max_d = math.max(150, cr - 15)
			if mp and cr > 0 and H.dist2d(mp, cast_pos) > max_d then
				cast_pos = H.extend2d(mp, cast_pos, max_d, fwd)
			end
		end

		Ability.CastPosition(ent, cast_pos, q, false, ef, K.ORDER_ID, false)
		if K.ITEMS[id] then
			state.item_cast_cd[ent] = now + 0.16
		elseif id == "onslaught" then
			state.item_cast_cd[ent] = now + (q and 0.12 or 0.50)
		elseif id == "rock_throw" then
			state.item_cast_cd[ent] = now + 0.55
		end
		if id == "blood_grenade" and target then
			state.grenade_target_cd[target] = now + 1.4
		end
		return true, ent, cast_pos
	end
	return false
end

function H.begin_pending_cast(me, id, ent, target, pos, now)
	if K.INSTANT_SELF_ITEMS[id] or id == "trample" or id == "uproar" or id == "release" then
		return
	end
	local valid_ent = ent ~= nil and Entity.IsAbility(ent)
	local cd = valid_ent and Ability.GetCooldown(ent) or 0
	local cp = (valid_ent and Ability.GetCastPoint(ent)) or (K.SPELLS[id] and K.SPELLS[id].delay) or 0.05
	local turn_t = 0
	if pos then
		turn_t = (NPC.GetTimeToFacePosition and NPC.GetTimeToFacePosition(me, pos)) or 0
	end

	local wait_cap
	if id == "pulverize" then
		wait_cap = math.min(0.60, cp + turn_t + H.ping() + 0.20)
	elseif id == "onslaught" then
		wait_cap = math.min(0.45, math.max(0.28, 0.25 + turn_t + H.ping() + 0.04))
	elseif id == "rock_throw" then
		wait_cap = math.min(0.55, cp + turn_t + H.ping() + 0.20)
	else
		wait_cap = math.min(0.40, math.max(0.14, cp + turn_t + H.ping() + 0.06))
	end

	if id == "hex" and target then
		state.hex_flight = { target = target, hex_end = now + 2.8, expire_at = now + 0.35 }
	elseif (id == "eul" or id == "wind_waker") and target and not H.same_entity(target, me) then
		state.eul_flight = { target = target, lift_end = now + 2.5, expire_at = now + 0.35 }
	elseif (id == "atos" or id == "gleipnir") and target then
		state.atos_flight = { target = target, until_at = now + 0.45 }
	end

	state.last_attack_at = 0
	state.last_atk_target = nil
	state.pending_cast = {
		id = id,
		ent = ent,
		cd = cd,
		started_at = now,
		until_at = now + wait_cap,
		target = target,
		pos = pos and H.copy_vec(pos) or nil,
		start_pos = H.copy_vec(Entity.GetAbsOrigin(me)),
	}
end

function H.tick_pending_cast(me, now)
	if state.pending_linken then
		local pl = state.pending_linken
		local valid_l = pl.ent ~= nil and Entity.IsAbility(pl.ent)
		local sec_l = (valid_l and Ability.SecondsSinceLastUse) and (Ability.SecondsSinceLastUse(pl.ent) or -1) or -1
		local popped = (not valid_l) or (Ability.GetCooldown(pl.ent) > pl.cd + 0.01) or (sec_l >= 0 and sec_l <= 0.30)
		local tgt_linken = false
		if pl.target and Entity.IsEntity(pl.target) and Entity.IsAlive(pl.target) and not Entity.IsDormant(pl.target) then
			tgt_linken = NPC.IsLinkensProtected(pl.target) or NPC.HasModifier(pl.target, "modifier_item_sphere_target")
		end
		if now >= pl.until_at or (not tgt_linken) or (popped and now >= (pl.started_at + H.ping() + 0.06)) then
			state.pending_linken = nil
		else
			return true
		end
	end

	local pc = state.pending_cast
	if not pc then return false end
	if now < pc.started_at - 0.1 or now >= pc.until_at then
		state.pending_cast = nil
		return false
	end

	local ent = pc.ent
	local valid_ent = ent ~= nil and Entity.IsAbility(ent)

	if pc.id == "onslaught" then
		if H.get_onslaught_phase(me) ~= nil then
			state.pending_cast = nil
			return false
		end
		return true
	end

	if pc.id == "pulverize" then
		if NPC.HasModifier(me, K.MODS.pulverize_self) then
			state.pending_cast = nil
			return false
		end
	end

	local blink_moved = (pc.id == "blink") and pc.start_pos and Entity.GetAbsOrigin(me)
		and H.dist2d(Entity.GetAbsOrigin(me), pc.start_pos) > 120
	local sec_used = (valid_ent and Ability.SecondsSinceLastUse) and (Ability.SecondsSinceLastUse(ent) or -1) or -1
	local fired = (not valid_ent)
		or (Ability.GetCooldown(ent) > pc.cd + 0.01)
		or (sec_used >= 0 and sec_used <= 0.25 and (now - pc.started_at) >= 0.03)
		or blink_moved
		or ((pc.id == "eul" or pc.id == "wind_waker") and H.same_entity(pc.target, me) and H.is_self_cycloned(me))
	if fired then
		state.pending_cast = nil
		return false
	end

	if valid_ent and Ability.IsInAbilityPhase(ent) then
		return true
	end
	return true
end

-- ============================================================================
-- Enemy State & Real Velocity Tracker
-- ============================================================================
function H.is_real_enemy_hero(unit)
	if not unit or not Entity.IsEntity(unit) or not Entity.IsNPC(unit) then return false end
	if NPC.IsIllusion(unit) then return false end
	if Entity.IsHero(unit) then return true end
	local uname = NPC.GetUnitName(unit) or ""
	return uname:find("target_dummy", 1, true) ~= nil
end

function H.is_target_type_allowed(unit)
	if not unit or not Entity.IsEntity(unit) or not Entity.IsNPC(unit) then return false end
	local is_hero = NPC.IsHero(unit)
	local is_illu = NPC.IsIllusion(unit)
	local is_meepo = NPC.IsMeepoClone(unit)
	local uname = NPC.GetUnitName(unit) or ""
	local is_bear = uname:find("lone_druid_bear", 1, true) ~= nil or uname:find("spirit_bear", 1, true) ~= nil
	local is_dummy = uname:find("target_dummy", 1, true) ~= nil
	local is_tempest = NPC.HasModifier(unit, "modifier_arc_warden_tempest_double")

	if is_dummy then return true end
	if is_illu and not is_tempest then return ui.target_works_on:Get("Illusions") end
	if is_meepo or is_tempest then return ui.target_works_on:Get("Clones") end
	if is_bear then return ui.target_works_on:Get("Spirit Bear") end
	return is_hero
end

local function decode_cc_bits(raw_es)
	if type(raw_es) ~= "number" or raw_es ~= raw_es or raw_es == math.huge or raw_es == -math.huge
		or not Enum or not Enum.ModifierState then
		return false, false, false
	end
	local st_bit = Enum.ModifierState.MODIFIER_STATE_STUNNED
	local hx_bit = Enum.ModifierState.MODIFIER_STATE_HEXED
	local rt_bit = Enum.ModifierState.MODIFIER_STATE_ROOTED
	if type(st_bit) ~= "number" or type(hx_bit) ~= "number" or type(rt_bit) ~= "number" then
		return false, false, false
	end
	local n = math.floor(raw_es)
	if bit and type(bit.band) == "function" and type(bit.rshift) == "function" then
		return bit.band(bit.rshift(n, st_bit), 1) ~= 0,
			bit.band(bit.rshift(n, hx_bit), 1) ~= 0,
			bit.band(bit.rshift(n, rt_bit), 1) ~= 0
	end
	return ((n >> st_bit) & 1) ~= 0,
		((n >> hx_bit) & 1) ~= 0,
		((n >> rt_bit) & 1) ~= 0
end

function H.target_pos(unit, tr)
	if unit and Entity.IsEntity(unit) and Entity.IsAlive(unit) and not Entity.IsDormant(unit) then
		local p = Entity.GetAbsOrigin(unit)
		if p then return p end
	end
	return tr and tr.pos or nil
end

function H.update_enemies(me, now)
	local my_team = Entity.GetTeamNum(me)
	local seen = {}
	local units = {}
	local unit_seen = {}

	for _, h in ipairs(Heroes.GetAll() or {}) do
		if h and not H.same_entity(h, me) and Entity.GetTeamNum(h) ~= my_team then
			units[#units + 1] = h
			unit_seen[h] = true
		end
	end

	if (now - (state.cached_extra_at or 0)) >= 0.25 or now < (state.cached_extra_at or 0) then
		state.cached_extra_at = now
		local extras = {}
		local want_bear = ui.target_works_on:Get("Spirit Bear")
		for _, u in ipairs(NPCs.GetAll() or {}) do
			if u and not unit_seen[u] and not H.same_entity(u, me) and Entity.GetTeamNum(u) ~= my_team and Entity.IsAlive(u) then
				local un = NPC.GetUnitName(u) or ""
				if un:find("target_dummy", 1, true)
					or (want_bear and (un:find("lone_druid_bear", 1, true) or un:find("spirit_bear", 1, true))) then
					extras[#extras + 1] = u
				end
			end
		end
		state.cached_extra_units = extras
	end
	for i = 1, #(state.cached_extra_units or {}) do
		local eu = state.cached_extra_units[i]
		if eu and Entity.IsEntity(eu) and not unit_seen[eu] then
			units[#units + 1] = eu
			unit_seen[eu] = true
		end
	end

	for i = 1, #units do
		local u = units[i]
		if u and Entity.IsEntity(u) and not H.same_entity(u, me) and Entity.GetTeamNum(u) ~= my_team
			and not (NPC.IsWaitingToSpawn and NPC.IsWaitingToSpawn(u))
			and H.is_target_type_allowed(u) then
			seen[u] = true
			local tr = state.enemies[u]
			if not tr then
				tr = { vx = 0, vy = 0, last_t = now, zigzag_until = 0 }
				state.enemies[u] = tr
			end

			tr.alive = Entity.IsAlive(u)
			tr.dormant = Entity.IsDormant(u)

			if tr.alive and not tr.dormant then
				local pos = Entity.GetAbsOrigin(u)
				if pos then
					local dt = now - (tr.last_t or now)
					if tr.pos and dt >= 0.02 and dt <= 0.35 then
						local nvx = (pos.x - tr.pos.x) / dt
						local nvy = (pos.y - tr.pos.y) / dt
						local speed = math.sqrt(nvx * nvx + nvy * nvy)
						if speed > 1400 then
							tr.vx, tr.vy = 0, 0
						else
							local old_spd = math.sqrt((tr.vx or 0) * (tr.vx or 0) + (tr.vy or 0) * (tr.vy or 0))
							if old_spd > 120 and speed > 120 then
								local dot = (tr.vx * nvx + tr.vy * nvy) / (old_spd * speed)
								if dot < 0.35 then tr.zigzag_until = now + 0.55 end
							end
							tr.vx = (tr.vx or 0) * 0.35 + nvx * 0.65
							tr.vy = (tr.vy or 0) * 0.35 + nvy * 0.65
						end
					elseif not NPC.IsRunning(u) then
						tr.vx, tr.vy = 0, 0
					end
					tr.pos = H.copy_vec(pos)
					tr.last_seen = now
					tr.last_t = now
				end

				tr.ms = NPC.GetMoveSpeed(u) or 300
				tr.invuln = NPC.HasState(u, Enum.ModifierState.MODIFIER_STATE_INVULNERABLE)
				tr.out_of_game = NPC.HasState(u, Enum.ModifierState.MODIFIER_STATE_OUT_OF_GAME)
				tr.untargetable = NPC.HasState(u, Enum.ModifierState.MODIFIER_STATE_UNTARGETABLE)
					or NPC.HasState(u, Enum.ModifierState.MODIFIER_STATE_UNTARGETABLE_ENEMY)
				tr.immune = NPC.HasState(u, Enum.ModifierState.MODIFIER_STATE_DEBUFF_IMMUNE)
					or NPC.HasState(u, Enum.ModifierState.MODIFIER_STATE_MAGIC_IMMUNE)
				tr.linken = NPC.IsLinkensProtected(u) or NPC.HasModifier(u, "modifier_item_sphere_target")
				tr.silenced = NPC.IsSilenced(u)
				tr.rooted = NPC.HasState(u, Enum.ModifierState.MODIFIER_STATE_ROOTED)
				tr.stunned = NPC.IsStunned(u)
				tr.nightmared = NPC.HasState(u, Enum.ModifierState.MODIFIER_STATE_NIGHTMARED)
				tr.pulverized = NPC.HasModifier(u, K.MODS.pulverize_target)

				local cyclone_end, hard_end, cc_end, reflect_end, bkb_end, tp_rem = 0, 0, 0, 0, 0, 0
				local is_hex, lotus, channel_tp, channel_spell = false, false, false, false
				local mods = NPC.GetModifiers(u)
				if mods then
					for m_i = 1, #mods do
						local m = mods[m_i]
						local mname = Modifier.GetName(m) or ""
						local die_t = Modifier.GetDieTime(m) or 0
						if mname == "modifier_teleporting" then
							channel_tp = true
							if die_t > now then tp_rem = math.max(tp_rem, die_t - now) end
						end
						if K.CYCLONE_MODS[mname] and die_t > cyclone_end then cyclone_end = die_t end
						if K.REFLECT_MODS[mname] then
							lotus = true
							if die_t > reflect_end then reflect_end = die_t end
						end
						if mname == "modifier_black_king_bar_immune" and die_t > bkb_end then
							bkb_end = die_t
						end
						local raw_es = Modifier.GetState and Modifier.GetState(m)
						if type(raw_es) == "number" and raw_es ~= 0 then
							local m_stun, m_hex, m_root = decode_cc_bits(raw_es)
							if m_hex then is_hex = true end
							if (m_stun or m_hex) and die_t > hard_end then hard_end = die_t end
							if (m_stun or m_hex or m_root) and die_t > cc_end then cc_end = die_t end
						end
					end
				end

				if NPC.IsChannellingAbility(u) then
					local ch_ab = NPC.GetChannellingAbility and NPC.GetChannellingAbility(u) or nil
					local ch_nm = ch_ab and Ability.GetName(ch_ab) or ""
					if K.TP_CHANNEL_ABILITIES[ch_nm] then
						channel_tp = true
					else
						channel_spell = true
					end
				end
				if NPC.IsMirrorProtected and NPC.IsMirrorProtected(u) then
					lotus = true
					reflect_end = math.max(reflect_end, now + 0.5)
				end
				if tr.immune and bkb_end <= now and Entity.IsEntity(u) and type(NPC.GetStatesDuration) == "function" and K.IMMUNE_STATE_MAP then
					local st_d = NPC.GetStatesDuration(u, K.IMMUNE_STATE_MAP)
					if type(st_d) == "table" and Enum and Enum.ModifierState then
						local d1 = st_d[Enum.ModifierState.MODIFIER_STATE_DEBUFF_IMMUNE] or 0
						local d2 = st_d[Enum.ModifierState.MODIFIER_STATE_MAGIC_IMMUNE] or 0
						local max_imm = math.max(type(d1) == "number" and d1 or 0, type(d2) == "number" and d2 or 0)
						if max_imm > 0 then bkb_end = now + max_imm end
					end
				end
				if (tr.stunned or is_hex or tr.nightmared) and not tr.invuln and not tr.out_of_game and hard_end <= now then
					hard_end = now + 0.45
					if cc_end < hard_end then cc_end = hard_end end
				elseif tr.rooted and not tr.invuln and not tr.out_of_game and cc_end <= now then
					cc_end = now + 0.45
				end

				tr.cyclone_end = cyclone_end
				tr.hard_disable_end = hard_end
				tr.cc_end = cc_end
				tr.reflect_end = reflect_end
				tr.bkb_end = bkb_end
				tr.is_hex = is_hex
				tr.lotus = lotus
				tr.channel_tp = channel_tp
				tr.channel_spell = channel_spell
				tr.tp_rem = tp_rem
				tr.fog_tp_until = 0
				tr.fog_tp_fired_at = 0
				if (not tr.int_scan_at) or now < tr.int_scan_at or (now - tr.int_scan_at) >= 0.15 then
					tr.int_scan_at = now
					local has_int, int_r = H.scan_enemy_interrupts(u, tr)
					tr.has_ready_interrupt = has_int
					tr.interrupt_range = int_r
				end
			elseif tr.alive and tr.dormant then
				if tr.channel_tp then
					local rem = (tr.tp_rem and tr.tp_rem > 0) and math.min(tr.tp_rem, 3.0) or 2.8
					tr.fog_tp_until = math.max(tr.fog_tp_until or 0, now + rem)
					tr.channel_tp = false
				end
			else
				tr.fog_tp_until = 0
				tr.channel_tp = false
				tr.channel_spell = false
			end
		end
	end
	for h in pairs(state.enemies) do
		if not seen[h] then state.enemies[h] = nil end
	end
end

function H.is_target_valid_for_combo(me, unit, now)
	if not unit or not Entity.IsEntity(unit) or not Entity.IsAlive(unit) then return false end
	local tr = state.enemies[unit]
	if not tr then return false end
	if not tr.dormant then
		return not tr.untargetable
	end
	local fog_t = ui.fog_combo_time:Get() or 0
	return fog_t > 0 and tr.pos ~= nil and ((now - (tr.last_seen or 0)) <= fog_t)
end

function H.predict_enemy_pos(target, dt, now)
	local tr = state.enemies[target]
	local pos = H.target_pos(target, tr)
	if not pos or dt <= 0 then return pos end
	if tr and (tr.stunned or tr.rooted or tr.invuln or tr.out_of_game or tr.pulverized or (tr.cyclone_end or 0) > now) then
		return pos
	end
	local vx, vy = tr and (tr.vx or 0) or 0, tr and (tr.vy or 0) or 0
	local spd = math.sqrt(vx * vx + vy * vy)
	if spd < 25 then
		local fwd = (not (tr and tr.dormant) and Entity.IsNPC(target) and NPC.IsRunning(target))
			and H.get_forward(target) or nil
		if fwd then
			local ms = NPC.GetMoveSpeed(target) or 300
			vx, vy = fwd.x * ms, fwd.y * ms
		else
			return pos
		end
	end
	local pred = Vector(pos.x + vx * dt, pos.y + vy * dt, pos.z)
	pred.z = H.ground_z(pred.x, pred.y, pos.z)
	return H.clamp_traversable(pos, pred)
end

function H.cluster_aim(me, target, base_pos, aoe_rad, max_shift_ratio)
	if not base_pos or not target then return base_pos end
	if not ui.aoe_cluster:Get() then return base_pos end
	local tp = H.target_pos(target, state.enemies[target])
	if not tp then return base_pos end
	local sr = max_shift_ratio or 0.45
	local best = base_pos
	local best_d = math.huge
	for h, htr in pairs(state.enemies) do
		if h ~= target and htr and htr.alive and not htr.dormant and not htr.invuln and not htr.out_of_game
			and H.is_real_enemy_hero(h) and htr.pos then
			local d2 = H.dist2d(base_pos, htr.pos)
			if d2 <= aoe_rad * 1.75 and d2 < best_d then
				local mid = Vector((base_pos.x + htr.pos.x) * 0.5, (base_pos.y + htr.pos.y) * 0.5, base_pos.z)
				if H.dist2d(mid, base_pos) <= aoe_rad * sr and H.dist2d(mid, tp) <= aoe_rad * (sr + 0.12) then
					mid.z = H.ground_z(mid.x, mid.y, base_pos.z)
					best = mid
					best_d = d2
				end
			end
		end
	end
	return best
end

function H.select_target(me, combo_active, now)
	local style = ui.target_style:Get()
	local radius = ui.target_radius:Get() or 1400
	local mp = Entity.GetAbsOrigin(me)
	local eff_rad = radius
	if H.is_blink_ready(me) then eff_rad = math.max(eff_rad, 1650) end
	local q_ab = H.get_action_entity(me, "onslaught")
	if q_ab and Ability.GetLevel(q_ab) > 0 and Ability.GetCooldown(q_ab) <= 0.15 then
		eff_rad = math.max(eff_rad, 1850)
	end

	if combo_active and style == 0 and state.locked_target then
		local l_tr = state.enemies[state.locked_target]
		local lpos = l_tr and H.target_pos(state.locked_target, l_tr) or nil
		local l_max = math.max(eff_rad + 450, 2100)
		if H.is_target_valid_for_combo(me, state.locked_target, now) and mp and lpos and H.dist2d(mp, lpos) <= l_max then
			state.preview_target = state.locked_target
			return state.locked_target
		end
		state.locked_target = nil
	end

	local cursor = Input.GetWorldCursorPos()
	local unsafe_tgt = ui.target_unsafe:Get()
	local best, best_score = nil, math.huge
	for h, tr in pairs(state.enemies) do
		if H.is_target_valid_for_combo(me, h, now) then
			local hp = H.target_pos(h, tr)
			if hp and mp then
				local d_hero = H.dist2d(mp, hp)
				if d_hero <= eff_rad then
					local d_cur = cursor and H.dist2d(cursor, hp) or d_hero
					if unsafe_tgt or d_cur <= radius then
						local score = (unsafe_tgt or not cursor) and d_hero or d_cur
						if not NPC.IsIllusion(h) then score = score * 0.85 end
						if tr.dormant then score = score + 220 end
						if score < best_score then
							best_score = score
							best = h
						end
					end
				end
			end
		end
	end

	state.preview_target = best
	if combo_active then
		state.locked_target = best
	else
		state.locked_target = nil
	end
	return best
end

-- ============================================================================
-- Primal Beast Core Abuses:
-- 1) Trample 140u Step-Distance Orbit / Zig-Zag + Phase / Shiva / Wind Waker
-- 2) Smart Onslaught Prediction, Steering & Early Release
-- 3) Smart Uproar 5-Stack + Aghanim Scepter Break + Dispel
-- 4) Pre-Pulverize Buffs + Channel Lockout + Shard Rock Throw Chain
-- ============================================================================
function H.update_onslaught_tracker(me, now)
	local phase, mod = H.get_onslaught_phase(me)
	if phase == "windup" then
		H.clear_onslaught_cliff_state()
		if state.onslaught_windup_at <= 0 then
			local ct = mod and Modifier.GetCreationTime and Modifier.GetCreationTime(mod) or 0
			state.onslaught_windup_at = (ct > 0 and ct <= now) and ct or now
		end
		state.onslaught_charge_at = 0
	elseif phase == "charge" then
		state.onslaught_release_try_at = 0
		if state.onslaught_charge_at <= 0 then
			local ct = mod and Modifier.GetCreationTime and Modifier.GetCreationTime(mod) or 0
			state.onslaught_charge_at = (ct > 0 and ct <= now) and ct or now
		end
	else
		state.onslaught_windup_at = 0
		state.onslaught_charge_at = 0
		state.onslaught_release_try_at = 0
		state.onslaught_pred_pos = nil
		state.onslaught_last_steer_pos = nil
		H.clear_onslaught_cliff_state()
	end

	if H.is_trampling(me) then
		local mp = Entity.GetAbsOrigin(me)
		if state.trample_started_at <= 0 then
			state.trample_started_at = now
			state.trample_steps_est = 0
			state.trample_last_pos = mp and H.copy_vec(mp) or nil
		elseif mp and state.trample_last_pos then
			local moved = H.dist2d(mp, state.trample_last_pos)
			if moved >= 140 and moved < 1800 then
				local procs = math.floor(moved / 140)
				state.trample_steps_est = (state.trample_steps_est or 0) + procs
				state.trample_last_pos = H.extend2d(state.trample_last_pos, mp, procs * 140)
			elseif moved >= 1800 then
				state.trample_last_pos = H.copy_vec(mp)
			end
		end
	else
		state.trample_started_at = 0
		state.trample_steps_est = 0
		state.trample_last_pos = nil
		state.trample_last_wp = nil
	end
end

function H.get_onslaught_reach(me, now)
	local q_ab = H.get_action_entity(me, "onslaught")
	local spd, max_ct, cup_t, max_d, base_p, kb_r, kb_dmg = H.get_onslaught_stats(me, q_ab)
	local start_t = state.onslaught_windup_at or 0
	if start_t <= 0 then
		return 0, base_p, kb_dmg * base_p, spd, max_ct, cup_t, max_d, kb_r
	end
	local elapsed = math.max(0, now - start_t)
	local frac = H.clamp(base_p + (1.0 - base_p) * (elapsed / math.max(0.1, max_ct)), base_p, 1.0)
	local reach = max_d * frac
	return elapsed, frac, kb_dmg * frac, spd, max_ct, cup_t, reach, kb_r
end

function H.get_onslaught_release_floor(me)
	local floor_cd = 0.36
	local rel_ent = H.get_action_entity(me, "release")
	if rel_ent and Ability.GetLevelSpecialValueFor then
		local kv_cd = Ability.GetLevelSpecialValueFor(rel_ent, "AbilityCooldown") or 0
		if kv_cd > 0 and kv_cd < 2.0 then
			floor_cd = math.max(floor_cd, kv_cd + 0.06)
		end
	end
	return floor_cd
end

function H.check_onslaught_release_fuse(me, now, elapsed)
	local try_at = state.onslaught_release_try_at or 0
	if try_at <= 0 or (now - try_at) < 0.10 then
		return false
	end
	state.onslaught_last_release_at = 0
	state.onslaught_release_try_at = 0
	local rel_ent = H.get_action_entity(me, "release")
	if rel_ent and state.item_cast_cd then
		state.item_cast_cd[rel_ent] = 0
	end
	H.dbg(string.format("Onslaught Release Fuse: still in windup after 0.10s (t=%.2fs), retrying", elapsed or 0))
	return true
end

function H.clear_onslaught_cliff_state()
	state.onslaught_hit_units = {}
	state.onslaught_hit_at = 0
	state.onslaught_hit_target = nil
	state.onslaught_follow_cliff_until = 0
	state.onslaught_cliff_steer_until = 0
	state.onslaught_cliff_steer_offset = nil
	state.onslaught_cliff_braked = false
end

function H.issue_onslaught_stop(me)
	local pl = Players.GetLocal()
	if not pl then return false end
	Player.PrepareUnitOrders(pl, Enum.UnitOrder.DOTA_UNIT_ORDER_STOP, nil, Vector(0, 0, 0), nil, Enum.PlayerOrderIssuer.DOTA_ORDER_ISSUER_PASSED_UNIT_ONLY, me, false, false, false, true, K.ORDER_ID, false)
	return true
end

function H.is_cliff_point(ref_z, x, y)
	local gz = H.ground_z(x, y, ref_z)
	local dz = gz - ref_z
	local blocked = GridNav and type(GridNav.IsTraversable) == "function"
		and (not GridNav.IsTraversable(Vector(x, y, gz)))
	return (blocked or math.abs(dz) >= 95), dz, blocked, gz
end

function H.scan_dir_cliff(from_pos, ref_z, dx, dy, max_d, step_d)
	local res = { has_cliff = false, down_traversable = false }
	local st = step_d or 50
	local md = max_d or 260
	for d = st, md, st do
		local is_c, dz, blocked = H.is_cliff_point(ref_z, from_pos.x + dx * d, from_pos.y + dy * d)
		if is_c then
			res.has_cliff = true
		end
		if dz <= -95 and not blocked then
			res.down_traversable = true
		end
	end
	return res
end

function H.has_safe_second_hero_ahead(me, mp, mp_gz, fwd, now)
	for u, htr in pairs(state.enemies) do
		if htr.alive and not htr.dormant and htr.pos and not htr.invuln and not htr.out_of_game
			and not (state.onslaught_hit_units and state.onslaught_hit_units[u]) then
			local d = H.dist2d(mp, htr.pos)
			if d > 25 and d <= 450 then
				local ux, uy, ulen = H.norm2d(htr.pos.x - mp.x, htr.pos.y - mp.y)
				if ulen > 1 and (fwd.x * ux + fwd.y * uy) >= 0.45 then
					local scan = H.scan_dir_cliff(mp, mp_gz, ux, uy, math.min(450, d), 55)
					if not scan.has_cliff then
						return u
					end
				end
			end
		end
	end
	return nil
end

function H.detect_onslaught_charge_hit(me, mp, kb_r, now)
	local charge_t = state.onslaught_charge_at or now
	for u, htr in pairs(state.enemies) do
		if htr.alive and not htr.dormant and htr.pos and not htr.invuln and not htr.out_of_game
			and not (state.onslaught_hit_units and state.onslaught_hit_units[u]) then
			local d = H.dist2d(mp, htr.pos)
			if d <= (kb_r + 140) then
				local mods = NPC.GetModifiers(u)
				if mods then
					for i = 1, #mods do
						local m = mods[i]
						local nm = Modifier.GetName(m) or ""
						local ct = Modifier.GetCreationTime and Modifier.GetCreationTime(m) or 0
						if ct >= (charge_t - 0.05) and (now - ct) <= 0.16 then
							if nm == "modifier_knockback" or nm:find("onslaught", 1, true) then
								return u, htr
							elseif nm == "modifier_stunned" and Modifier.GetAbility then
								local mab = Modifier.GetAbility(m)
								if mab and Ability.GetName(mab) == K.SPELLS.onslaught.ability then
									return u, htr
								end
							end
						end
					end
				end
			end
			if d <= (kb_r + 28) and not htr.immune then
				return u, htr
			end
		end
	end
	return nil, nil
end

function H.process_onslaught_cliffbrake(me, mp, fwd, kb_r, now)
	if state.onslaught_cliff_braked or not (ui.onslaught_cliffbrake and ui.onslaught_cliffbrake:Get()) then
		return false
	end
	local mp_gz = H.ground_z(mp.x, mp.y, mp.z)

	if (state.onslaught_follow_cliff_until or 0) > 0 and state.onslaught_hit_target then
		local hit_el = now - (state.onslaught_hit_at or now)
		if now > state.onslaught_follow_cliff_until then
			state.onslaught_follow_cliff_until = 0
		elseif hit_el >= 0.18 then
			local htr = state.enemies[state.onslaught_hit_target]
			if htr and htr.pos then
				local tgt_gz = H.ground_z(htr.pos.x, htr.pos.y, htr.pos.z)
				if math.abs(mp_gz - tgt_gz) < 80 then
					if not H.has_safe_second_hero_ahead(me, mp, mp_gz, fwd, now) and H.issue_onslaught_stop(me) then
						state.onslaught_cliff_braked = true
						state.onslaught_follow_cliff_until = 0
						H.dbg(string.format("Onslaught CliffBrake: leveled downhill (z_gap=%.0f)", math.abs(mp_gz - tgt_gz)))
						return true
					end
				end
			end
		end
	end

	local hit_u, hit_tr = H.detect_onslaught_charge_hit(me, mp, kb_r, now)
	if not hit_u or not hit_tr or not hit_tr.pos then
		return false
	end

	state.onslaught_hit_units = state.onslaught_hit_units or {}
	state.onslaught_hit_units[hit_u] = now
	state.onslaught_hit_at = now
	state.onslaught_hit_target = hit_u

	-- Direction-based knockback vector (do NOT rely on tr.vx/tr.vy which zeroes > 1400 u/s)
	local kx, ky, klen = H.norm2d(hit_tr.pos.x - mp.x, hit_tr.pos.y - mp.y)
	if klen < 10 then
		kx, ky = fwd.x, fwd.y
	end

	-- Side cliff check at impact -> steer 65 units toward the safe side
	local lx, ly = -fwd.y, fwd.x
	local rx, ry = fwd.y, -fwd.x
	local left_cliff = H.is_cliff_point(mp_gz, mp.x + fwd.x * 90 + lx * 140, mp.y + fwd.y * 90 + ly * 140)
		or H.is_cliff_point(mp_gz, mp.x + lx * 145, mp.y + ly * 145)
	local right_cliff = H.is_cliff_point(mp_gz, mp.x + fwd.x * 90 + rx * 140, mp.y + fwd.y * 90 + ry * 140)
		or H.is_cliff_point(mp_gz, mp.x + rx * 145, mp.y + ry * 145)
	if left_cliff and not right_cliff then
		state.onslaught_cliff_steer_offset = { x = rx * 65, y = ry * 65 }
		state.onslaught_cliff_steer_until = now + 0.30
	elseif right_cliff and not left_cliff then
		state.onslaught_cliff_steer_offset = { x = lx * 65, y = ly * 65 }
		state.onslaught_cliff_steer_until = now + 0.30
	end

	local kb_scan = H.scan_dir_cliff(mp, mp_gz, kx, ky, 260, 50)
	local fwd_scan = H.scan_dir_cliff(mp, mp_gz, fwd.x, fwd.y, 260, 50)
	local land_gz = H.ground_z(hit_tr.pos.x + kx * 200, hit_tr.pos.y + ky * 200, mp_gz)
	local hit_gz = H.ground_z(hit_tr.pos.x, hit_tr.pos.y, mp_gz)
	local kb_goes_down = ((mp_gz - land_gz) >= 80) or ((mp_gz - hit_gz) >= 80) or kb_scan.down_traversable

	if kb_goes_down then
		state.onslaught_follow_cliff_until = now + 0.90
		H.dbg("Onslaught CliffBrake: knockback downhill, holding brake 0.90s (0.18s obs)")
	elseif kb_scan.has_cliff or fwd_scan.has_cliff then
		if H.has_safe_second_hero_ahead(me, mp, mp_gz, fwd, now) then
			H.dbg("Onslaught CliffBrake: 2nd hero ahead <= 450u, continuing charge")
		elseif H.issue_onslaught_stop(me) then
			state.onslaught_cliff_braked = true
			H.dbg("Onslaught CliffBrake: cliff/impassable drop at knockback, stopping")
			return true
		end
	end
	return false
end

function H.onslaught_multi_line_aim(me, mp, target, base_pred, raw_p, kb_r, spd, is_charge, now)
	if not (ui.onslaught_multi_line and ui.onslaught_multi_line:Get()) then
		return base_pred, false
	end
	if not mp or not base_pred or not target then
		return base_pred, false
	end

	local bx, by, base_len = H.norm2d(base_pred.x - mp.x, base_pred.y - mp.y)
	if base_len < 10 then
		return base_pred, false
	end
	local px, py = -by, bx
	local corr_r = kb_r or 190

	local cands = {}
	local left_cnt, right_cnt = 0, 0
	for h, htr in pairs(state.enemies) do
		if not H.same_entity(h, target) and H.is_real_enemy_hero(h)
			and htr.alive and not htr.dormant and htr.pos and not htr.invuln and not htr.out_of_game then
			local d_h = H.dist2d(mp, htr.pos)
			local t_h = math.min(0.60, (d_h / math.max(1, spd or 1200)) * 0.70)
			local h_pos = H.predict_enemy_pos(h, t_h, now) or htr.pos
			local along = (h_pos.x - mp.x) * bx + (h_pos.y - mp.y) * by
			local side = (h_pos.x - mp.x) * px + (h_pos.y - mp.y) * py
			local rel_along = along - base_len
			if along > 0 and rel_along >= -120 and rel_along <= 900 and math.abs(side) <= 250 then
				cands[#cands + 1] = { pos = h_pos, along = along, side = side }
				if side > 10 then
					left_cnt = left_cnt + 1
				elseif side < -10 then
					right_cnt = right_cnt + 1
				end
			end
		end
	end

	if #cands == 0 then
		return base_pred, false
	end

	local ref_z = H.ground_z(base_pred.x, base_pred.y, mp.z)
	local cliff_ahead = H.scan_dir_cliff(base_pred, ref_z, bx, by, 260, 60).has_cliff

	local function eval_corridor(ux, uy, allow_ext)
		local ppx, ppy = -uy, ux
		local hits = 1 -- locked target
		local max_t = base_len
		local base_reach_limit = base_len + 95

		-- Pass 1: determine achievable extension along (ux, uy) if not cliff_ahead
		local ext_end = base_len
		if allow_ext then
			for i = 1, #cands do
				local cp = cands[i].pos
				local ct = (cp.x - mp.x) * ux + (cp.y - mp.y) * uy
				local cperp = math.abs((cp.x - mp.x) * ppx + (cp.y - mp.y) * ppy)
				if ct >= -60 and ct <= 1900 and cperp <= corr_r then
					if ct > max_t then
						max_t = ct
					end
				end
			end
			if max_t > base_len then
				ext_end = math.min(1900, math.max(base_len, max_t + 230))
			end
		end

		local reach_limit = allow_ext and math.max(base_reach_limit, ext_end) or base_reach_limit
		for i = 1, #cands do
			local cp = cands[i].pos
			local ct = (cp.x - mp.x) * ux + (cp.y - mp.y) * uy
			local cperp = math.abs((cp.x - mp.x) * ppx + (cp.y - mp.y) * ppy)
			if ct >= -60 and ct <= reach_limit and cperp <= corr_r then
				hits = hits + 1
			end
		end
		return hits, ext_end
	end

	-- Baseline hits on original line (without extension or sideways shift)
	local orig_hits = eval_corridor(bx, by, false)

	local best_hits = orig_hits
	local best_ux, best_uy = bx, by
	local best_end = base_len

	-- Try unshifted (allows forward extension without unnecessary sideways wobble)
	if not cliff_ahead then
		local h0, end0 = eval_corridor(bx, by, true)
		if h0 > best_hits then
			best_hits = h0
			best_ux, best_uy = bx, by
			best_end = end0
		end
	end

	-- Try sideways shift toward the side with more heroes (hard rule: locked target stays <= 120u from new line)
	local max_shift = (ui.onslaught_multi_shift and ui.onslaught_multi_shift:Get()) or 80
	if max_shift >= 5 then
		local try_signs = {}
		if left_cnt > right_cnt then
			try_signs = { 1 }
		elseif right_cnt > left_cnt then
			try_signs = { -1 }
		else
			try_signs = { 1, -1 }
		end
		for _, sign in ipairs(try_signs) do
			local try_s = sign * max_shift
			while math.abs(try_s) >= 5 do
				local end_x = mp.x + bx * base_len + px * try_s
				local end_y = mp.y + by * base_len + py * try_s
				local cx, cy, clen = H.norm2d(end_x - mp.x, end_y - mp.y)
				if clen > 1 then
					local lock_perp = math.abs((base_pred.x - mp.x) * (-cy) + (base_pred.y - mp.y) * cx)
					local raw_ok = true
					if raw_p then
						local raw_base_perp = math.abs((raw_p.x - mp.x) * px + (raw_p.y - mp.y) * py)
						if raw_base_perp <= 120 then
							local raw_new_perp = math.abs((raw_p.x - mp.x) * (-cy) + (raw_p.y - mp.y) * cx)
							if raw_new_perp > 120 then raw_ok = false end
						end
					end
					if lock_perp <= 120 and raw_ok then
						local hs, ends = eval_corridor(cx, cy, not cliff_ahead)
						if hs > best_hits then
							best_hits = hs
							best_ux, best_uy = cx, cy
							best_end = ends
						end
						break
					end
				end
				try_s = try_s * 0.5
			end
		end
	end

	-- Change aim only if the number of corridor targets strictly increased
	if best_hits <= orig_hits then
		return base_pred, false
	end

	local aim_dist = is_charge and math.max(math.min(base_len, 180), best_end - 450) or best_end
	local ax = mp.x + best_ux * aim_dist
	local ay = mp.y + best_uy * aim_dist
	return Vector(ax, ay, H.ground_z(ax, ay, base_pred.z)), true
end

function H.try_trample_boosters(me, target, dist, now, allow_windwaker)
	if ui.trample_auto_phase:Get() and (now - (state.trample_phase_at or 0)) >= 0.25 then
		local ok_pb, pb = H.can_cast_action(me, "phase_boots", true)
		if ok_pb and pb then
			local sent, sent_ent = H.cast_order(me, "phase_boots", nil, nil, true)
			if sent then
				state.trample_phase_at = now
				H.dbg("Trample Booster: Phase Boots activated")
				return true
			end
		end
	end
	if ui.trample_auto_shiva:Get() and dist <= 780 then
		local ok_sh, sh = H.can_cast_action(me, "shiva", true)
		if ok_sh and sh then
			local sent = H.cast_order(me, "shiva", nil, nil, true)
			if sent then
				H.dbg("Trample Booster: Shiva's Guard activated")
				return true
			end
		end
	end
	if allow_windwaker and ui.trample_windwaker:Get() and H.hp_pct(me) <= (ui.trample_windwaker_hp:Get() or 45)
		and dist <= 360 and (now - (state.trample_ww_at or 0)) >= 0.40 then
		local ok_ww, ww = H.can_cast_action(me, "wind_waker", false)
		if ok_ww and ww then
			local sent = H.cast_order(me, "wind_waker", me, Entity.GetAbsOrigin(me), true)
			if sent then
				state.trample_ww_at = now
				H.dbg("Trample Air-Walk: Self Wind Waker activated")
				return true
			end
		end
	end
	return false
end

function H.compute_trample_waypoint(me, mp, target_pos, trample_rad, now)
	local style = ui.trample_style:Get() -- 0=Smooth Tangent Orbit, 1=Wide Zig-Zag, 2=Direct Follow
	local d = H.dist2d(mp, target_pos)
	local safe_r = math.max(90, trample_rad - 30)

	if style == 2 or d > (safe_r + 25) then
		-- Close gap onto predicted target intercept cleanly without extra turns
		return H.find_traversable_near(mp, target_pos, d + 40)
	end

	local sgn = state.trample_sign or 1
	local ax, ay, alen = H.norm2d(mp.x - target_pos.x, mp.y - target_pos.y)
	if alen < 10 then
		local fwd = H.get_forward(me)
		ax, ay = fwd and fwd.x or 1, fwd and fwd.y or 0
	end
	local px, py = -ay * sgn, ax * sgn

	local wp
	if style == 0 then
		-- Smooth Continuous Tangent Orbit: steps along ~62 deg arc at ~105-128u radius so hero never decelerates/reverses
		local orbit_r = H.clamp(trample_rad * 0.56, 92, 128)
		local ca, sa = 0.46, 0.89 -- cos/sin(~62.5 deg) continuous forward tangential lead
		local nx = ax * ca + px * sa
		local ny = ay * ca + py * sa
		wp = Vector(target_pos.x + nx * orbit_r, target_pos.y + ny * orbit_r, target_pos.z)
		wp.z = H.ground_z(wp.x, wp.y, mp.z)
		if GridNav and type(GridNav.IsTraversable) == "function" and not GridNav.IsTraversable(wp) then
			sgn = -sgn
			state.trample_sign = sgn
			px, py = -ay * sgn, ax * sgn
			nx = ax * ca + px * sa
			ny = ay * ca + py * sa
			wp = Vector(target_pos.x + nx * orbit_r, target_pos.y + ny * orbit_r, target_pos.z)
			wp.z = H.ground_z(wp.x, wp.y, mp.z)
			if not GridNav.IsTraversable(wp) then
				wp = H.find_traversable_near(mp, wp, orbit_r)
			end
		end
	else
		-- Wide Zig-Zag: holds each flank long enough to cover full 140u step before crossing target
		local flip_dt = H.clamp((ui.trample_step_interval and ui.trample_step_interval:Get()) or 0.38, 0.22, 0.65)
		local near_wp = state.trample_last_wp and H.dist2d(mp, state.trample_last_wp) <= 48
		if near_wp or (now - (state.trample_flip_at or 0)) >= flip_dt then
			sgn = -sgn
			state.trample_sign = sgn
			state.trample_flip_at = now
			px, py = -ay * sgn, ax * sgn
		end
		local lat = H.clamp(trample_rad * 0.72, 118, 155)
		local pull = -safe_r * 0.14
		wp = Vector(target_pos.x + px * lat + ax * pull, target_pos.y + py * lat + ay * pull, target_pos.z)
		wp.z = H.ground_z(wp.x, wp.y, mp.z)
		if GridNav and type(GridNav.IsTraversable) == "function" and not GridNav.IsTraversable(wp) then
			local alt_wp = Vector(target_pos.x - px * lat, target_pos.y - py * lat, wp.z)
			if GridNav.IsTraversable(alt_wp) then
				state.trample_sign = -sgn
				state.trample_flip_at = now
				wp = alt_wp
			else
				wp = H.find_traversable_near(mp, wp, safe_r)
			end
		end
	end

	state.trample_last_wp = H.copy_vec(wp)
	return wp
end

function H.run_trample_orbit(me, target, tr, now, allow_cast_trample, allow_windwaker)
	if H.is_pulverizing(me) then return false end
	local ons_phase = H.get_onslaught_phase(me)
	if ons_phase ~= nil then return false end

	local mp = Entity.GetAbsOrigin(me)
	if not mp then return false end

	local trample_ab = H.get_action_entity(me, "trample")
	local tr_rad = H.get_trample_radius(me, trample_ab)
	local tp = target and ((tr and H.predict_enemy_pos(target, 0.14, now)) or H.target_pos(target, tr)) or Input.GetWorldCursorPos()
	if not tp then return false end

	local d = H.dist2d(mp, tp)
	local trampling = H.is_trampling(me)

	if allow_cast_trample and (not trampling) and target and d <= (tr_rad + 220) then
		local ok_tr, ent_tr = H.can_cast_action(me, "trample", true)
		if ok_tr and ent_tr then
			local sent = H.cast_order(me, "trample", nil, nil, true)
			if sent then
				H.dbg("Trample Abuse: Activated Trample (r=" .. tostring(math.floor(tr_rad)) .. ")")
				trampling = true
			end
		end
	end

	if not trampling then return false end

	-- Pop speed & control boosters (Phase Boots / Shiva / optional Wind Waker Air-Walk)
	H.try_trample_boosters(me, target, d, now, allow_windwaker)

	if not ui.trample_orbit_enable:Get() then
		return false
	end

	if (now - (state.trample_last_move_at or 0)) >= 0.08 and H.queue_len() < 3 then
		local mp_gz = H.ground_z(mp.x, mp.y, mp.z)
		local cliff_pathfinding = ui.onslaught_cliffbrake and ui.onslaught_cliffbrake:Get() and target and tp
			and math.abs(mp_gz - H.ground_z(tp.x, tp.y, tp.z)) >= 95
		local wp = cliff_pathfinding and H.copy_vec(tp)
			or (target and H.compute_trample_waypoint(me, mp, tp, tr_rad, now) or H.find_traversable_near(mp, tp, 200))
		if wp and (not cliff_pathfinding) and ui.onslaught_cliffbrake and ui.onslaught_cliffbrake:Get()
			and math.abs(mp_gz - H.ground_z(wp.x, wp.y, mp.z)) >= 95 and tp then
			wp = H.copy_vec(tp)
		end
		if wp then
			NPC.MoveTo(me, wp, false, false, false, false, K.ORDER_ID, false)
			state.trample_last_move_at = now
			state.last_move_at = now
			return true
		end
	end
	return true
end

function H.run_smart_onslaught(me, target, tr, now, is_escape, esc_pos)
	local phase = H.get_onslaught_phase(me)
	if not phase then return false end
	if H.is_pulverizing(me) then return false end

	local mp = Entity.GetAbsOrigin(me)
	if not mp then return false end

	local elapsed, frac, est_dmg, spd, max_ct, cup_t, reach, kb_r = H.get_onslaught_reach(me, now)
	local fwd = H.get_forward(me) or Vector(1, 0, 0)

	if is_escape then
		local aim_pt = esc_pos or H.get_fountain_pos(me)
		local raw_q = ui.escape_onslaught_quick and ui.escape_onslaught_quick:Get()
		local quick_t = math.max(0.00, (raw_q ~= nil) and raw_q or 0.55)
		local instant_mode = (quick_t <= 0.01)
		local eff_quick_t = instant_mode and 0.10 or quick_t
		local chaser_close = false
		if phase == "windup" then
			H.check_onslaught_release_fuse(me, now, elapsed)
			if eff_quick_t < H.get_onslaught_release_floor(me) then
				local try_at = state.onslaught_release_try_at or 0
				if try_at > 0 and (now - try_at) >= 0.07 then
					state.onslaught_last_release_at = 0
					state.onslaught_release_try_at = 0
					local r_ent = H.get_action_entity(me, "release")
					if r_ent and state.item_cast_cd then state.item_cast_cd[r_ent] = 0 end
				end
			end
			for _, htr in pairs(state.enemies) do
				if htr.alive and not htr.dormant and htr.pos and H.dist2d(mp, htr.pos) <= 340 then
					chaser_close = true
					break
				end
			end
		end
		local want_esc_rel = (phase == "windup") and (elapsed >= (cup_t - 0.16) or elapsed >= max_ct
			or ((instant_mode or chaser_close) and elapsed >= eff_quick_t))
		local skip_windup_steer = false
		if want_esc_rel and aim_pt then
			local adx, ady, al = H.norm2d(aim_pt.x - mp.x, aim_pt.y - mp.y)
			local adot = (al > 1) and (fwd.x * adx + fwd.y * ady) or 1.0
			if adot >= 0.50 then
				skip_windup_steer = true
			end
		end
		if aim_pt and (not skip_windup_steer) and ui.onslaught_steer:Get() and (now - (state.onslaught_last_steer_at or 0)) >= 0.07 and H.queue_len() < 3 then
			local steer = (phase == "charge") and H.extend2d(mp, aim_pt, 450, fwd) or aim_pt
			local same_steer = state.onslaught_last_steer_pos and H.dist2d(steer, state.onslaught_last_steer_pos) < 35 and (now - (state.onslaught_last_steer_at or 0)) < 0.35
			if not same_steer then
				NPC.MoveTo(me, steer, false, false, false, false, K.ORDER_ID, false)
				state.onslaught_last_steer_at = now
				state.onslaught_last_steer_pos = H.copy_vec(steer)
			end
			state.onslaught_aim_pos = H.copy_vec(aim_pt)
		end
		if want_esc_rel then
			local ok_rel, rel_ent = H.can_cast_action(me, "release", true)
			if ok_rel and rel_ent then
				if H.cast_order(me, "release", nil, nil, true) then
					H.dbg("Escape Onslaught: Released at " .. string.format("%.2fs (reach=%.0f)", elapsed, reach))
					return true
				end
			end
		end
		return true
	end

	-- Combat steering & auto-release
	local tgt = target
	local ttr = tr
	if not tgt or not ttr or not H.target_pos(tgt, ttr) then
		-- Find nearest valid hero in front if current target lost
		local best_h, best_d = nil, math.huge
		for h, htr in pairs(state.enemies) do
			if htr.alive and not htr.dormant and htr.pos and not htr.invuln and not htr.out_of_game then
				local hd = H.dist2d(mp, htr.pos)
				if hd <= 2000 and hd < best_d then
					best_d = hd
					best_h = h
					ttr = htr
				end
			end
		end
		tgt = best_h
	end

	local pred = nil
	local is_fog_aim = false
	if tgt and ttr then
		local raw_p = H.target_pos(tgt, ttr)
		if raw_p then
			local d_raw = H.dist2d(mp, raw_p)
			local t_fly = d_raw / math.max(1, spd)
			local base_pred = H.predict_enemy_pos(tgt, math.min(0.9, t_fly * 0.85), now) or raw_p
			local multi_used = false
			if not state.combo_ult_q_active then
				pred, multi_used = H.onslaught_multi_line_aim(me, mp, tgt, base_pred, raw_p, kb_r, spd, phase == "charge", now)
			end
			if not multi_used then
				pred = H.cluster_aim(me, tgt, base_pred, kb_r, 0.35)
			end
		end
	elseif esc_pos then
		pred = H.copy_vec(esc_pos)
		is_fog_aim = true
	else
		pred = Input.GetWorldCursorPos() or (mp + fwd:Scaled(650))
	end
	state.onslaught_pred_pos = pred and H.copy_vec(pred) or nil

	-- Safe Cancel if target became invulnerable / out of game during windup
	if phase == "windup" and ui.onslaught_cancel_danger:Get() and tgt and ttr
		and (ttr.invuln or ttr.out_of_game) and elapsed >= 0.12 then
		if H.issue_onslaught_stop(me) then
			H.dbg("Onslaught: Safe cancel (target invuln/banished)")
			return true
		end
	end

	if phase == "charge" and H.process_onslaught_cliffbrake(me, mp, fwd, kb_r, now) then
		return true
	end

	if phase == "windup" then
		H.check_onslaught_release_fuse(me, now, elapsed)
	end

	-- Post-Pulverize chain-stun release (0.10s threshold with 0.07s queue-safe retry)
	if phase == "windup" and state.combo_ult_q_active then
		local rel_floor = 0.10
		local raw_tp = (tgt and ttr) and H.target_pos(tgt, ttr) or nil
		local dist_q = raw_tp and H.dist2d(mp, raw_tp) or 0
		if elapsed >= rel_floor and dist_q <= math.max(340, reach + kb_r) then
			local try_at = state.onslaught_release_try_at or 0
			if try_at > 0 and (now - try_at) >= 0.07 then
				state.onslaught_last_release_at = 0
				state.onslaught_release_try_at = 0
				local r_ent = H.get_action_entity(me, "release")
				if r_ent and state.item_cast_cd then state.item_cast_cd[r_ent] = 0 end
			end
			if (now - (state.onslaught_last_release_at or 0)) >= 0.07 then
				local ok_rel, rel_ent = H.can_cast_action(me, "release", true)
				if ok_rel and rel_ent and H.cast_order(me, "release", nil, nil, true) then
					state.combo_ult_q_pending = false
					state.combo_ult_q_queued = false
					state.combo_ult_q_until = now + 0.30
					H.dbg(string.format("Chain-Stun Instant Release: t=%.2fs dist=%.0f", elapsed, dist_q))
					return true
				end
			end
			return true
		end
	end

	-- Steer during windup (70 deg/s) and active charge (50 deg/s)
	if pred and ui.onslaught_steer:Get() and (now - (state.onslaught_last_steer_at or 0)) >= 0.06 and H.queue_len() < 3 then
		local steer_src = pred
		if phase == "charge" and state.onslaught_cliff_steer_offset and now <= (state.onslaught_cliff_steer_until or 0) then
			steer_src = Vector(pred.x + state.onslaught_cliff_steer_offset.x, pred.y + state.onslaught_cliff_steer_offset.y, pred.z)
		end
		local steer_pt = (phase == "charge") and H.extend2d(mp, steer_src, 450, fwd) or steer_src
		local same_steer = state.onslaught_last_steer_pos and H.dist2d(steer_pt, state.onslaught_last_steer_pos) < 35 and (now - (state.onslaught_last_steer_at or 0)) < 0.35
		if not same_steer then
			NPC.MoveTo(me, steer_pt, false, false, false, false, K.ORDER_ID, false)
			state.onslaught_last_steer_at = now
			state.onslaught_last_steer_pos = H.copy_vec(steer_pt)
		end
		state.onslaught_aim_pos = H.copy_vec(pred)
	end

	-- Pop Trample during active charge cleanly at full 1200 u/s! (suppressed during post-Pulverize stun extend, or pre-Pulverize when Trample blocks ult)
	if phase == "charge" and (tgt or is_fog_aim) and pred and H.dist2d(mp, pred) <= 1250 then
		local block_ov_for_ult = (not is_escape) and (ui.combo_key:IsDown() or (ui.combo_q_key and ui.combo_q_key:IsDown()))
			and ui.trample_no_ult ~= nil and ui.trample_no_ult:Get() and H.pulverize_ready_in_combo(me)
		local want_ov = (ui.combo_trample_overlap:Get() or ui.onslaught_overlap_trample:Get())
			and (not state.combo_ult_q_active) and (not block_ov_for_ult)
		if want_ov and not H.is_trampling(me) then
			local ok_tr, tr_ent = H.can_cast_action(me, "trample", true)
			if ok_tr and tr_ent then
				if H.cast_order(me, "trample", nil, nil, true) then
					H.dbg("Onslaught + Trample overlap (charge)")
				end
			end
		end
	end

	if phase == "windup" and ui.onslaught_auto_release:Get() and pred then
		local dist_p = H.dist2d(mp, pred)
		local nx, ny, nl = H.norm2d(pred.x - mp.x, pred.y - mp.y)
		local dot = (nl > 1) and (fwd.x * nx + fwd.y * ny) or 1.0
		local aligned = dot >= 0.94 -- ~20 deg cone

		local target_channeling = is_fog_aim or (ttr ~= nil and (ttr.channel_tp or ttr.channel_spell))
		local target_hp = (tgt and Entity.IsEntity(tgt) and not (ttr and ttr.dormant)) and Entity.GetHealth(tgt) or 99999
		local lethal = (tgt ~= nil) and (H.phys_damage_to(me, tgt, est_dmg, true) >= target_hp * 0.95)
		local rel_floor = H.get_onslaught_release_floor(me)
		local min_c = math.max((ui.onslaught_min_charge and ui.onslaught_min_charge:Get()) or 0.45, rel_floor)
		local urgent = target_channeling or lethal
		local chain_stun_hit = state.combo_ult_q_active and elapsed >= 0.10
			and dist_p <= math.max(260, reach + kb_r - 20)
			and (dist_p <= 130 or dot >= 0.80 or elapsed >= 0.10)

		local guaranteed_reach = reach >= (dist_p + 95)
		local should_release = false
		if chain_stun_hit then
			should_release = true
		elseif elapsed >= (cup_t - 0.16) then
			should_release = true
		elseif elapsed >= rel_floor and aligned and guaranteed_reach and (elapsed >= min_c or urgent or elapsed >= max_ct) then
			should_release = true
		elseif elapsed >= rel_floor and aligned and elapsed >= max_ct and dist_p <= (reach + kb_r) then
			should_release = true
		end

		if should_release and (now - (state.onslaught_last_release_at or 0)) >= 0.18 then
			-- Release first; Trample activates immediately on frame 1 of charge so windup is never interrupted,
			-- and if Trample overlap is on and close enough we can still trigger on charge!
			local ok_rel, rel_ent = H.can_cast_action(me, "release", true)
			if ok_rel and rel_ent then
				if H.cast_order(me, "release", nil, nil, true) then
					H.dbg(string.format("Onslaught Auto-Release: t=%.2fs reach=%.0f dist=%.0f dot=%.2f", elapsed, reach, dist_p, dot))
					return true
				end
			end
		end
	end

	return true
end

function H.run_smart_uproar(me, now, in_combo, pre_burst)
	if not ui.auto_uproar:Get() then return false end
	if H.get_onslaught_phase(me) ~= nil then return false end
	if (now - (state.uproar_last_cast_at or 0)) < 0.25 then return false end

	local stacks = H.get_uproar_stacks(me)
	if stacks <= 0 then return false end

	local ok_up, uproar = H.can_cast_action(me, "uproar", true)
	if not ok_up or not uproar then return false end

	local mp = Entity.GetAbsOrigin(me)
	if not mp then return false end

	-- 1. Dispel talent check (root / leash / slow / DoT debuffs)
	if ui.uproar_dispel:Get() and H.has_uproar_dispel_talent(me) then
		if H.is_rooted_or_leashed(me) or H.has_any_mod(me, K.PASSIVE_DISPEL_MODS) then
			if H.cast_order(me, "uproar", nil, nil, true) then
				H.dbg("Smart Uproar: Auto-Dispel (" .. tostring(stacks) .. " stacks)")
				return true
			end
		end
	end

	local up_r = H.get_uproar_radius(me, uproar)
	local aoe_b = H.get_aoe_bonus(me)
	local scep = H.has_scepter(me)
	local max_wave_r = 1400 + aoe_b
	local combat_r = in_combo and math.min(up_r - 120, 760) or math.min(up_r - 240, 620)
	local trampling_or_ult = H.is_trampling(me) or H.is_pulverizing(me)

	local nearby_close = 0
	local nearby_scepter = 0
	local break_prio_near = false
	for h, tr in pairs(state.enemies) do
		if tr.alive and not tr.dormant and tr.pos and not tr.invuln and not tr.out_of_game and H.is_real_enemy_hero(h) then
			local hd = H.dist2d(mp, tr.pos)
			if hd <= combat_r or (trampling_or_ult and hd <= (up_r - 120)) or (hd <= (up_r - 150) and NPC.IsAttacking(h)) then
				nearby_close = nearby_close + 1
			end
			if scep and hd <= (max_wave_r - 120) and not tr.immune then
				local t_wave = H.clamp(hd / 500.0, 0.20, 2.20)
				local pred = H.predict_enemy_pos(h, t_wave, now) or tr.pos
				if pred and H.dist2d(mp, pred) <= (max_wave_r - 90) then
					nearby_scepter = nearby_scepter + 1
					local un = NPC.GetUnitName(h) or ""
					if K.SCEPTER_BREAK_TARGETS[un] then
						break_prio_near = true
					end
				end
			end
		end
	end

	if nearby_close == 0 and nearby_scepter == 0 then return false end

	-- 2. Survival Armor trigger
	local hp_pct = H.hp_pct(me)
	if stacks >= 2 and (nearby_close > 0 or nearby_scepter > 0) and hp_pct <= (ui.uproar_save_hp:Get() or 40) then
		if H.cast_order(me, "uproar", nil, nil, true) then
			H.dbg("Smart Uproar: Survival Armor (" .. tostring(stacks) .. " stacks, hp=" .. string.format("%.0f%%", hp_pct) .. ")")
			return true
		end
	end

	-- 3. Pre-Pulverize / Pre-Trample burst steroid
	local pre_min = ui.uproar_pre_combo_stacks:Get() or 2
	if pre_burst and stacks >= pre_min and (nearby_close > 0 or nearby_scepter > 0) then
		if H.cast_order(me, "uproar", nil, nil, true) then
			H.dbg("Smart Uproar: Pre-Burst Steroid (" .. tostring(stacks) .. " stacks)")
			return true
		end
	end

	-- 4. Aghanim Scepter Break Wave abuse
	local min_st = ui.uproar_min_stacks:Get() or 5
	if scep and ui.uproar_scepter_break:Get() and break_prio_near and stacks >= math.min(min_st, 4) then
		if H.cast_order(me, "uproar", nil, nil, true) then
			H.dbg("Smart Uproar: Aghanim Scepter Break Wave (" .. tostring(stacks) .. " stacks)")
			return true
		end
	end

	-- 5. Max-Stack Burst
	if stacks >= min_st and (nearby_close > 0 or nearby_scepter > 0) then
		if H.cast_order(me, "uproar", nil, nil, true) then
			H.dbg("Smart Uproar: Stack Threshold (" .. tostring(stacks) .. " stacks)")
			return true
		end
	end

	return false
end

-- ============================================================================
-- Self / Neutral / Shield / Linken / Wand Helpers
-- ============================================================================
function H.shield_blocks_action(me, id, ent, def, target, tr, now)
	if not target or not tr or not def then return false end
	if def.target == "enemy" then
		if ui.shield_smart:Get() then
			local cp = (ent and Ability.GetCastPoint(ent)) or 0.05
			local turn_t = (not tr.dormant and NPC.GetTimeToFace) and (NPC.GetTimeToFace(me, target) or 0) or 0
			if (tr.reflect_end or 0) > now + math.max(0, cp + turn_t - 0.05) then
				return true
			end
		elseif tr.lotus then
			return true
		end
	end
	if not def.pierce and tr.immune then
		if ui.shield_smart:Get() and (tr.bkb_end or 0) > now then
			local ttl = (def.delay or 0.05) + H.ping()
			if (tr.bkb_end - now) <= ttl - 0.06 then
				return false
			end
		end
		return true
	end
	return false
end

function H.is_linken_breaker_enabled(id)
	local d = K.ITEMS[id]
	if d then return ui.linkens:Get(d.menu) end
	return false
end

function H.is_protected_from_linken(id)
	return id == "pulverize" or id == "hex" or id == "abyssal" or id == "bloodthorn"
		or id == "orchid" or id == "nullifier" or id == "eul" or id == "wind_waker"
end

function H.pick_linken_breaker(me, target, tr, now)
	if not ui.items_enable:Get() or not target or not tr or tr.dormant then return nil end
	local mp = Entity.GetAbsOrigin(me)
	local tp = H.target_pos(target, tr)
	if not mp or not tp then return nil end
	local dist = H.dist2d(mp, tp)
	for _, menu_name in ipairs(ui.linkens:ListEnabled() or {}) do
		local id, def = H.find_item_by_menu(menu_name)
		if id and def then
			local ok, ent = H.can_cast_action(me, id, false)
			if ok and ent and not H.shield_blocks_action(me, id, ent, def, target, tr, now) then
				if dist <= H.spell_cast_range(me, ent, def, id) + 10 then
					return id
				end
			end
		end
	end
	return nil
end

function H.try_linken_break(me, target, tr, now)
	if not target or not tr or not tr.linken or tr.dormant then return false end
	local bid = H.pick_linken_breaker(me, target, tr, now)
	if not bid then return false end
	local sent, sent_ent = H.cast_order(me, bid, target, tr.pos, true)
	if sent then
		local spd = K.LINKEN_PROJ_SPEED[bid]
		local mp = Entity.GetAbsOrigin(me)
		local d = (mp and tr.pos) and H.dist2d(mp, tr.pos) or 400
		local wait_t = spd and math.min(0.75, (d / spd) + 0.14 + H.ping()) or (0.14 + H.ping())
		state.pending_linken = {
			ent = sent_ent,
			cd = sent_ent and Ability.GetCooldown(sent_ent) or 0,
			target = target,
			started_at = now,
			until_at = now + wait_t,
		}
		H.dbg("Linken Breaker: " .. tostring(bid))
		return true
	end
	return false
end

function H.has_any_item(me, names)
	for i = 1, #names do
		local it = NPC.GetItem(me, names[i], true)
		if it and Item.IsItemEnabled(it) then
			return true, it
		end
	end
	return false, nil
end

function H.get_sustain_tank_bonus(me)
	local bkb_hp_shift = 0
	if H.has_any_item(me, { "item_eternal_shroud" }) then
		bkb_hp_shift = bkb_hp_shift - 6
	end
	if H.has_any_item(me, { "item_kaya_and_sange", "item_sange_and_yasha" }) then
		bkb_hp_shift = bkb_hp_shift - 5
	end
	return bkb_hp_shift
end

function H.try_self_items(me, now, in_combo)
	if not ui.items_enable:Get() then return false end
	if (not in_combo) and not ui.self_items_outside:Get() then return false end
	if (now - (state.last_self_item_at or 0)) < 0.14 then return false end
	if H.queue_len() >= 4 then return false end
	if H.is_self_cycloned(me) then return false end
	if (not in_combo) and H.is_stealth_protected(me, now) then return false end

	local mp = Entity.GetAbsOrigin(me)
	if not mp then return false end
	local hp_pct = H.hp_pct(me)
	local pulv = H.is_pulverizing(me)
	local nearby = 0
	local closest_d = math.huge
	local enemy_attacking_me = false
	for h, tr in pairs(state.enemies) do
		if tr.alive and not tr.dormant and tr.pos then
			local hd = H.dist2d(mp, tr.pos)
			if hd <= 950 then
				nearby = nearby + 1
				if hd < closest_d then closest_d = hd end
				if hd <= 700 and (NPC.IsAttacking(h) or tr.channel_spell) then
					enemy_attacking_me = true
				end
			end
		end
	end

	local silenced_or_rooted = NPC.IsSilenced(me) or H.is_rooted_or_leashed(me)
	if nearby == 0 and not silenced_or_rooted then return false end

	local bkb_hp_thr = math.max(15, (ui.bkb_hp:Get() or 50) + H.get_sustain_tank_bonus(me))
	for _, menu_name in ipairs(ui.self_items:ListEnabled() or {}) do
		local id = H.find_item_by_menu(menu_name)
		if id and H.is_hud_item_enabled(id, "def") then
			local ok, ent = H.can_cast_action(me, id, pulv)
			if ok and ent then
				local fire = false
				if id == "bkb" then
					local need_bkb = (in_combo and (nearby >= ui.bkb_enemies:Get() or hp_pct <= bkb_hp_thr))
						or ((not in_combo) and nearby > 0 and hp_pct <= math.min(40, bkb_hp_thr))
					fire = need_bkb
						and not NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_DEBUFF_IMMUNE)
						and not NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_MAGIC_IMMUNE)
				elseif id == "phase_boots" then
					fire = (in_combo and nearby > 0 and closest_d <= 850) or H.is_trampling(me)
				elseif id == "blade_mail" then
					fire = ((not in_combo) or ui.combo_pre_blademail:Get())
						and H.should_cast_blademail(me, mp, now)
				elseif id == "lotus" then
					fire = (silenced_or_rooted or ((in_combo or hp_pct <= bkb_hp_thr + 20) and nearby > 0))
						and not NPC.HasModifier(me, "modifier_item_lotus_orb_active")
				elseif id == "bloodstone" then
					fire = (not NPC.HasModifier(me, "modifier_item_bloodstone_active"))
						and nearby > 0 and ((in_combo and (hp_pct <= 90 or nearby >= 2)) or hp_pct <= bkb_hp_thr + 15)
				elseif id == "pipe" then
					fire = (not NPC.HasModifier(me, "modifier_item_pipe_barrier"))
						and nearby > 0 and ((in_combo and closest_d <= 850) or hp_pct <= bkb_hp_thr + 20)
				elseif id == "crimson" then
					fire = (not NPC.HasModifier(me, "modifier_item_crimson_guard_extra"))
						and nearby > 0 and ((in_combo and closest_d <= 850) or enemy_attacking_me or hp_pct <= bkb_hp_thr + 20)
				elseif id == "manta" then
					fire = silenced_or_rooted or (nearby > 0 and hp_pct <= bkb_hp_thr)
				elseif id == "glimmer" then
					fire = (not NPC.HasModifier(me, "modifier_item_glimmer_cape_fade"))
						and not NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_INVISIBLE)
						and nearby > 0 and hp_pct <= bkb_hp_thr
				elseif id == "solar" then
					fire = in_combo and nearby > 0 and not NPC.HasModifier(me, "modifier_item_solar_crest_armor_addition")
				end
				if fire then
					local sent, sent_ent = H.cast_order(me, id, me, mp, true)
					if sent then
						H.mark_auto_order_tick()
						state.last_self_item_at = now
						H.begin_pending_cast(me, id, sent_ent, me, mp, now)
						H.dbg("Self item: " .. id)
						return true
					end
				end
			end
		end
	end
	return false
end

function H.try_neutral_saves(me, in_combo, now)
	if not ui.neutrals_enable:Get() then return false end
	if (now - (state.last_neutral_save_at or 0)) < 0.35 then return false end
	if H.queue_len() >= 3 then return false end
	if H.is_pulverizing(me) or H.is_self_cycloned(me) or H.is_hard_disabled(me, false)
		or NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_MUTED) then
		return false
	end
	if (not in_combo) and H.is_stealth_protected(me, now) then return false end

	local mp = Entity.GetAbsOrigin(me)
	if not mp then return false end
	local hp_pct = H.hp_pct(me)
	local mana_pct = H.mp_pct(me)
	local save_hp = ui.neutral_save_hp:Get() or 45

	local nearby, closest_enemy, closest_d, enemy_attacking_me = 0, nil, math.huge, false
	for h, tr in pairs(state.enemies) do
		if tr.alive and not tr.dormant and tr.pos then
			local hd = H.dist2d(mp, tr.pos)
			if hd <= 850 then
				nearby = nearby + 1
				if hd < closest_d then closest_d = hd; closest_enemy = h end
				if hd <= 650 and NPC.IsAttacking(h) then enemy_attacking_me = true end
			end
		end
	end

	for _, menu_name in ipairs(ui.neutral_def:ListEnabled() or {}) do
		local id = H.find_item_by_menu(menu_name)
		if id and H.is_hud_item_enabled(id, "neu_def") then
			local ok, ent = H.can_cast_action(me, id, false)
			if ok and ent then
				local fire, tgt, pos = false, me, mp
				if id == "minotaur_horn" then
					fire = nearby > 0 and (nearby >= ui.bkb_enemies:Get() or hp_pct <= save_hp)
						and not NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_DEBUFF_IMMUNE)
				elseif id == "psychic_headband" and closest_enemy and closest_d <= 340 then
					local ctr = state.enemies[closest_enemy]
					if ctr and not ctr.immune and not ctr.invuln and not ctr.lotus and not ctr.linken and hp_pct <= save_hp then
						fire, tgt, pos = true, closest_enemy, ctr.pos
					end
				elseif id == "idol_of_screeauk" then
					fire = nearby > 0 and (hp_pct <= save_hp + 20 or enemy_attacking_me)
				elseif id == "ash_legion_shield" then
					fire = nearby > 0 and hp_pct <= save_hp + 25
				elseif id == "metamorphic_mandible" then
					fire = nearby > 0 and hp_pct <= save_hp
				elseif id == "seeds_of_serenity" then
					fire = (nearby > 0 and hp_pct <= save_hp + 15) or hp_pct <= math.min(50, save_hp)
					tgt = nil
				elseif id == "polliwog_charm" then
					fire = (nearby > 0 and hp_pct <= save_hp + 20) or hp_pct <= math.min(55, save_hp)
				elseif id == "mana_draught" then
					fire = (not in_combo) and (not NPC.IsAttacking(me)) and mana_pct <= 55
				elseif id == "flicker" then
					fire = (NPC.IsSilenced(me) or (nearby > 0 and closest_d <= 450 and hp_pct <= save_hp))
						and not H.is_rooted_or_leashed(me)
				end
				if fire then
					local sent, sent_ent = H.cast_order(me, id, tgt, pos, true)
					if sent then
						H.mark_auto_order_tick()
						state.last_neutral_save_at = now
						H.begin_pending_cast(me, id, sent_ent, tgt, pos, now)
						return true
					end
				end
			end
		end
	end
	return false
end

function H.run_auto_wand_faerie(me, now)
	if not ui.auto_wand_faerie or not ui.auto_wand_faerie:Get() then return false end
	if (now - (state.last_wand_at or 0)) < 0.30 then return false end
	if H.is_hard_disabled(me, false) or H.is_self_cycloned(me) or NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_MUTED) then
		return false
	end
	local hp_pct = H.hp_pct(me)
	local thr = ui.wand_hp_pct and ui.wand_hp_pct:Get() or 22
	if hp_pct > thr then return false end

	local mp = Entity.GetAbsOrigin(me)
	local near_enemy = false
	if mp then
		for _, tr in pairs(state.enemies) do
			if tr.alive and not tr.dormant and tr.pos and H.dist2d(mp, tr.pos) <= 950 then
				near_enemy = true
				break
			end
		end
	end
	if not near_enemy then return false end

	local wand_names = { "item_holy_locket", "item_magic_wand", "item_magic_stick", "item_faerie_fire" }
	for i = 1, #wand_names do
		local it = NPC.GetItem(me, wand_names[i], true)
		if it and Item.IsItemEnabled(it) and (Ability.GetCooldown(it) or 0) <= 0.05 then
			local ch = Item.RequiresCharges(it) and (Item.GetCurrentCharges(it) or 0) or 1
			if ch > 0 then
				Ability.CastNoTarget(it, false, false, true, K.ORDER_ID)
				state.last_wand_at = now
				H.dbg("Auto Wand/Faerie: " .. wand_names[i])
				return true
			end
		end
	end
	return false
end

function H.pick_smart_item(me, target, dist, tr, now, pre_ult_only)
	if (not ui.items_enable:Get() and not ui.neutrals_enable:Get()) or not target or not tr then return nil end
	if tr.invuln or tr.out_of_game then return nil end

	local cc_rem = math.max(0, (tr.cc_end or 0) - now)
	local hard_rem = math.max(0, (tr.hard_disable_end or 0) - now)
	if state.hex_flight and state.hex_flight.target == target and now < state.hex_flight.expire_at then
		local r = math.max(0, state.hex_flight.hex_end - now)
		cc_rem = math.max(cc_rem, r)
		hard_rem = math.max(hard_rem, r)
	end
	local air_rem = math.max(0, (tr.cyclone_end or 0) - now)
	if state.eul_flight and state.eul_flight.target == target and now < state.eul_flight.expire_at then
		air_rem = math.max(air_rem, math.max(0, state.eul_flight.lift_end - now))
	end
	if state.atos_flight and state.atos_flight.target == target and now < state.atos_flight.until_at then
		cc_rem = math.max(cc_rem, (state.atos_flight.until_at - now) + 1.5)
	end
	if air_rem > 0.25 then return nil end

	local has_breaker = (not tr.linken) or (H.pick_linken_breaker(me, target, tr, now) ~= nil)
	if ui.items_enable:Get() then
		for _, menu_name in ipairs(ui.items:ListEnabled() or {}) do
			local id, def = H.find_item_by_menu(menu_name)
			if id and def and H.is_hud_item_enabled(id, "off") and id ~= "refresher" and id ~= "blink" then
				if (not pre_ult_only) or K.PRE_SPELL_ITEMS[id] then
					local ok, ent = H.can_cast_action(me, id, false)
					if ok and ent and not H.shield_blocks_action(me, id, ent, def, target, tr, now)
						and not (def.target == "enemy" and tr.dormant) then
						local r = H.spell_cast_range(me, ent, def, id)
						local max_r = (def.target == "point") and (r + (def.aoe_edge or 0)) or ((def.target == "none") and r or (r + 15))
						if dist <= max_r then
							local item_ok = true
							if id == "shiva" and pre_ult_only and not ui.combo_pre_shiva:Get() then
								item_ok = false
							elseif (id == "hex" or id == "abyssal") and ui.hex_no_overlap:Get() and hard_rem > 0.35 then
								item_ok = false
							elseif (id == "eul" or id == "wind_waker") and not tr.channel_spell and not tr.channel_tp then
								item_ok = false
							elseif (id == "atos" or id == "gleipnir") and cc_rem > 0.35 then
								item_ok = false
							elseif (id == "orchid" or id == "bloodthorn") and not tr.dormant
								and (NPC.HasModifier(target, "modifier_bloodthorn_debuff") or NPC.HasModifier(target, "modifier_orchid_malevolence_debuff")) then
								item_ok = false
							elseif id == "nullifier" and not tr.dormant and NPC.HasModifier(target, "modifier_item_nullifier_mute") then
								item_ok = false
							elseif (id == "vessel" or id == "urn") and not tr.dormant
								and (NPC.HasModifier(target, "modifier_item_spirit_vessel_damage") or NPC.HasModifier(target, "modifier_item_urn_damage")) then
								item_ok = false
							elseif id == "halberd" and not tr.dormant and NPC.HasModifier(target, "modifier_heavens_halberd_debuff") then
								item_ok = false
							elseif id == "veil" and not tr.dormant and NPC.HasModifier(target, "modifier_item_veil_of_discord_debuff") then
								item_ok = false
							elseif id == "blood_grenade" and ((state.grenade_target_cd[target] or 0) > now or (not tr.dormant and NPC.HasModifier(target, "modifier_item_blood_grenade_debuff"))) then
								item_ok = false
							elseif id == "harpoon" and dist <= 260 then
								item_ok = false
							elseif id == "force_staff" or id == "hurricane_pike" or id == "caduceus" then
								item_ok = false -- reserved for Linken breaking / Escape
							end

							if item_ok and tr.linken and def.target == "enemy" and not has_breaker
								and H.is_protected_from_linken(id) and not H.is_linken_breaker_enabled(id) then
								item_ok = false
							end
							if item_ok then
								return id, ent, def
							end
						end
					end
				end
			end
		end
	end

	if ui.neutrals_enable:Get() and not pre_ult_only then
		for _, menu_name in ipairs(ui.neutral_off:ListEnabled() or {}) do
			local id, def = H.find_item_by_menu(menu_name)
			if id and def and H.is_hud_item_enabled(id, "neu_off") then
				local ok, ent = H.can_cast_action(me, id, false)
				if ok and ent and not H.shield_blocks_action(me, id, ent, def, target, tr, now)
					and not (def.target == "enemy" and tr.dormant) then
					local r = H.spell_cast_range(me, ent, def, id)
					local max_r = (def.target == "point") and (r + (def.aoe_edge or 0)) or ((def.target == "none") and r or (r + 15))
					if dist <= max_r then
						local ok_n = true
						if id == "fallen_sky" and ui.fallen_sky_ctrl:Get() and cc_rem < 0.8 and hard_rem < 0.8 and not tr.pulverized then
							ok_n = false
						end
						if ok_n then
							return id, ent, def
						end
					end
				end
			end
		end
	end

	return nil
end

function H.should_cast_refresher(me, target, tr, dist, now)
	if not ui.items_enable:Get() or not H.is_hud_item_enabled("refresher", "off") then return false end
	if not target or not tr or tr.dormant or tr.invuln or tr.out_of_game then return false end
	if dist > 750 or Entity.GetHealth(target) <= 320 then return false end
	local ok_ref, ref = H.can_cast_action(me, "refresher", false)
	if not ok_ref or not ref then return false end
	local ref_cost = Ability.GetManaCost(ref) or 325
	if NPC.GetMana(me) < (ref_cost + 160) then return false end

	local keys = { "pulverize", "trample", "onslaught", "rock_throw", "bkb", "shiva", "hex", "abyssal" }
	local on_cd = 0
	for i = 1, #keys do
		local ent = H.get_action_entity(me, keys[i])
		if ent and Ability.GetCooldown(ent) > 2.5 then
			on_cd = on_cd + 1
		end
	end
	local ult = H.get_action_entity(me, "pulverize")
	local ult_cd = ult and Ability.GetCooldown(ult) > 4.0
	return ult_cd and on_cd >= (ui.refresher_min_cd:Get() or 2)
end

-- ============================================================================
-- Hit & Run / Melee Attack & Chase
-- ============================================================================
function H.try_attack_or_move(me, target, tr, now)
	if H.is_pulverizing(me) or H.get_onslaught_phase(me) ~= nil or state.pending_cast then return end
	if H.queue_len() >= 2 then return end

	local mp = Entity.GetAbsOrigin(me)
	if not mp then return end

	if not target or not tr or not H.target_pos(target, tr) then
		if ui.no_target_mode:Get() == 0 and (now - state.last_move_at) >= 0.14 then
			local cp = Input.GetWorldCursorPos()
			if cp and (not state.last_move_pos or H.dist2d(cp, state.last_move_pos) > 30 or (now - state.last_move_at) >= 0.40) then
				NPC.MoveTo(me, cp, false, false, false, false, K.ORDER_ID, false)
				state.last_move_at = now
				state.last_move_pos = H.copy_vec(cp)
			end
		end
		return
	end

	-- Suppress right-clicks while Trample is active so 0.6s attack swing never stalls 140u Trample procs!
	if H.is_trampling(me) and ui.trample_no_attack:Get() then
		if H.run_trample_orbit(me, target, tr, now, false, true) then
			return
		end
	end

	local tp = H.target_pos(target, tr)
	local d = H.dist2d(mp, tp)
	local atk_r = (NPC.GetAttackRange(me) or 150) + (NPC.GetAttackRangeBonus(me) or 0)
	local ms = ui.move_style:Get() -- 0=To Target, 1=To Cursor, 2=Stand Still

	if ui.attack_in_combo:Get() and not tr.dormant and not tr.invuln and not tr.out_of_game and not tr.nightmared
		and not NPC.HasState(target, Enum.ModifierState.MODIFIER_STATE_ATTACK_IMMUNE)
		and not NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_DISARMED) then
		local chase_r = (ms == 0) and (atk_r + 170) or (atk_r + 50)
		if d <= chase_r then
			local pl = Players.GetLocal()
			local atk_cd = (NPC.GetSecondsPerAttack and NPC.GetSecondsPerAttack(me, false)) or 1.1
			local since_cmd = now - (state.last_attack_at or 0)
			local since_launch = now - (state.last_atk_launch_at or 0)
			local attacking_now = (NPC.IsAttacking(me) == true)
			local target_changed = (state.last_atk_target ~= target)

			if ui.hitrun:Get() then
				local atk_pt = H.clamp(atk_cd * 0.35, 0.25, 0.55)
				local ready = since_launch >= math.max(0.25, atk_cd - atk_pt)
				local atk_pending = (state.last_attack_at or 0) > (state.last_atk_launch_at or 0)
				if atk_pending and not target_changed and (attacking_now or since_cmd < atk_cd * 0.75) then
					return
				end
				if ready and pl and (not attacking_now or target_changed or since_cmd >= 0.65) and since_cmd >= 0.18 then
					Player.AttackTarget(pl, me, target, false, false, false, K.ORDER_ID, false)
					state.last_attack_at = now
					state.last_atk_target = target
					return
				end
				if (not ready) and (not atk_pending) and since_launch >= 0.03 and (now - state.last_move_at) >= 0.10 then
					local dst = (ms == 1 and Input.GetWorldCursorPos()) or H.predict_enemy_pos(target, 0.15, now) or tp
					if ms ~= 2 and dst then
						NPC.MoveTo(me, dst, false, false, false, false, K.ORDER_ID, false)
						state.last_move_at = now
					end
					return
				end
			else
				if pl and (not attacking_now or target_changed) and since_cmd >= 0.22 then
					Player.AttackTarget(pl, me, target, false, false, false, K.ORDER_ID, false)
					state.last_attack_at = now
					state.last_atk_target = target
					return
				end
			end
		end
	end

	if ms == 2 or (now - state.last_move_at) < 0.12 then return end
	local dst = (ms == 1) and Input.GetWorldCursorPos() or (H.predict_enemy_pos(target, 0.15, now) or tp)
	if dst then
		local keep_pct = (ui.hitrun:Get() and ui.keep_distance:Get()) or 0
		if ms == 0 and keep_pct > 0 then
			local stop_r = math.max(90, atk_r * (keep_pct / 100.0))
			if d <= stop_r then return end
		end
		NPC.MoveTo(me, dst, false, false, false, false, K.ORDER_ID, false)
		state.last_move_at = now
		state.last_move_pos = H.copy_vec(dst)
	end
end

-- ============================================================================
-- Main Combo Engine (Initiation -> Pre-Pulverize -> Pulverize -> Onslaught Stun Extend -> Trample -> Rock Throw)
-- ============================================================================
function H.is_interrupt_threat_ability(ab, name)
	if not ab or not name or name == "" then return false end
	if K.BKB_PIERCE_INTERRUPTS[name] then return false end
	if K.INTERRUPT_THREAT_SPELLS[name] then return true end
	if Ability.IsPassive and Ability.IsPassive(ab) then return false end
	if Ability.GetLevelSpecialValueFor then
		local stun_v = Ability.GetLevelSpecialValueFor(ab, "stun_duration") or 0
		if stun_v > 0 then return true end
		for _, fld in ipairs({ "hex_duration", "lift_duration", "sleep_duration", "fear_duration", "cyclone_duration", "knockback_duration", "taunt_duration" }) do
			if (Ability.GetLevelSpecialValueFor(ab, fld) or 0) > 0 then
				return true
			end
		end
	end
	return false
end

function H.scan_enemy_interrupts(u, tr)
	if not u or not Entity.IsEntity(u) or not H.is_real_enemy_hero(u) then return false, 0 end
	local mana = NPC.GetMana(u) or 0
	local silenced = tr and tr.silenced or NPC.IsSilenced(u)
	local muted = NPC.HasState(u, Enum.ModifierState.MODIFIER_STATE_MUTED)
	local cr_bonus = (NPC.GetCastRangeBonus and NPC.GetCastRangeBonus(u)) or 0
	local has_int, max_r = false, 0

	if not silenced then
		for i = 0, 10 do
			local ab = NPC.GetAbilityByIndex(u, i)
			if ab and (Ability.GetLevel(ab) or 0) > 0 and Ability.IsActivated(ab) and not Ability.IsHidden(ab) then
				local cd = Ability.GetCooldown(ab) or 0
				local mc = Ability.GetManaCost(ab) or 0
				if cd <= 0.4 and mana >= mc then
					local nm = Ability.GetName(ab)
					if H.is_interrupt_threat_ability(ab, nm) then
						local cr = Ability.GetCastRange(ab) or 0
						local eff = (cr > 0) and (cr + cr_bonus + 260) or 750
						if eff > 1800 then eff = 1800 end
						if eff < 650 then eff = 650 end
						has_int = true
						if eff > max_r then max_r = eff end
					end
				end
			end
		end
	end

	if not muted then
		for _, slot in ipairs({ 0, 1, 2, 3, 4, 5, 16 }) do
			local it = NPC.GetItemByIndex(u, slot)
			if it and Item.IsItemEnabled(it) then
				local cd = Ability.GetCooldown(it) or 0
				local mc = Ability.GetManaCost(it) or 0
				if cd <= 0.4 and mana >= mc then
					local iname = Ability.GetName(it) or ""
					if K.INTERRUPT_THREAT_ITEMS[iname] then
						local cr = Ability.GetCastRange(it) or 800
						local eff = math.min(1550, math.max(700, cr + cr_bonus + 260))
						has_int = true
						if eff > max_r then max_r = eff end
					end
				end
			end
		end
	end

	return has_int, max_r
end

function H.should_pre_bkb_for_ult(me, target, tr, center_pos, now)
	if not ui.items_enable:Get() or not ui.combo_pre_bkb:Get() then return false end
	if NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_DEBUFF_IMMUNE)
		or NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_MAGIC_IMMUNE) then
		return false
	end
	local cpos = center_pos or Entity.GetAbsOrigin(me)
	if not cpos then return false end

	local other_interrupt_threat = 0
	local total_active = 0
	for h, etr in pairs(state.enemies) do
		if etr.alive and not etr.invuln and not etr.out_of_game and H.is_real_enemy_hero(h) and etr.pos then
			local vis_ok = (not etr.dormant) or ((now - (etr.last_seen or 0)) <= 0.8)
			if vis_ok then
				local ed = H.dist2d(cpos, etr.pos)
				local hard_rem = math.max((etr.hard_disable_end or 0) - now, (etr.cyclone_end or 0) - now)
				if ed <= 1650 and hard_rem < 1.25 then
					if ed <= 1150 then
						total_active = total_active + 1
					end
					if (not target or not H.same_entity(h, target)) and etr.has_ready_interrupt then
						local reach = etr.interrupt_range or 950
						if ed <= reach then
							other_interrupt_threat = other_interrupt_threat + 1
						end
					end
				end
			end
		end
	end

	if other_interrupt_threat >= 1 then return true end
	if total_active >= 1 and H.hp_pct(me) <= (ui.bkb_hp:Get() or 50) then return true end

	if target and tr and not tr.dormant and not tr.stunned and not tr.is_hex and not tr.silenced then
		for i = 0, 10 do
			local ab = NPC.GetAbilityByIndex(target, i)
			if ab and Ability.IsInAbilityPhase and Ability.IsInAbilityPhase(ab) then
				if H.is_interrupt_threat_ability(ab, Ability.GetName(ab)) then
					return true
				end
			end
		end
	end
	return false
end

function H.get_recent_soul_ring_at(me, now)
	local best_t = state.last_soul_ring_at or -99
	local sr = NPC.GetItem(me, "item_soul_ring")
	if sr and Ability.SecondsSinceLastUse then
		local used = Ability.SecondsSinceLastUse(sr) or -1
		if used >= 0 and used <= 1.0 then
			local t = now - used
			if t > best_t then best_t = t end
		end
	end
	local mods = NPC.GetModifiers(me)
	if mods then
		for i = 1, #mods do
			local m = mods[i]
			if Modifier.GetName(m) == "modifier_item_soul_ring_buff" and Modifier.GetCreationTime then
				local ct = Modifier.GetCreationTime(m) or 0
				if ct > 0 and ct <= now and ct > best_t then
					best_t = ct
				end
			end
		end
	end
	return best_t
end

function H.update_self_hp_history(me, now)
	local hp_p = H.hp_pct(me)
	local sr_t = H.get_recent_soul_ring_at(me, now)
	local hist = state.self_hp_hist
	if type(hist) ~= "table" then
		hist = {}
		state.self_hp_hist = hist
	end
	if sr_t > (state.soul_ring_rebased_at or -99) and (now - sr_t) <= 0.30 then
		for i = 1, #hist do
			if hist[i].t <= (sr_t + 0.05) and hist[i].hp > hp_p then
				hist[i].hp = hp_p
			end
		end
		state.soul_ring_rebased_at = sr_t
	end
	if #hist == 0 or (now - hist[#hist].t) >= 0.03 then
		hist[#hist + 1] = { t = now, hp = hp_p }
	end
	while #hist > 0 and (now - hist[1].t) > 0.62 do
		table.remove(hist, 1)
	end
end

function H.should_cast_blademail(me, center_pos, now)
	if not me or NPC.HasModifier(me, "modifier_item_blade_mail_reflect") then
		return false
	end
	local sr_t = H.get_recent_soul_ring_at(me, now)
	if sr_t > 0 and (now - sr_t) >= 0 and (now - sr_t) < 0.20 then
		return false
	end
	local cpos = center_pos or Entity.GetAbsOrigin(me)
	if not cpos then return false end

	local has_free_enemy = false
	local direct_threat = false
	for h, etr in pairs(state.enemies) do
		if H.is_real_enemy_hero(h) and etr.alive and not etr.dormant and etr.pos
			and not etr.invuln and not etr.out_of_game then
			local free = (not etr.stunned) and (not etr.is_hex)
				and ((etr.hard_disable_end or 0) <= now)
				and (not etr.rooted) and (not H.is_leashed(h))
				and ((etr.cc_end or 0) <= now)
				and ((etr.cyclone_end or 0) <= now)
				and (not etr.nightmared) and (not etr.pulverized)
			if free then
				local hd = H.dist2d(cpos, etr.pos)
				if hd <= 950 then
					has_free_enemy = true
				end
				if hd <= 700 and not direct_threat then
					if state.enemy_atk_on_me and (now - (state.enemy_atk_on_me[h] or -99)) <= 0.45 then
						direct_threat = true
					elseif NPC.IsAttacking(h) then
						local h_fwd = H.get_forward(h)
						if not h_fwd or hd <= 160 then
							direct_threat = true
						else
							local tx, ty, tlen = H.norm2d(cpos.x - etr.pos.x, cpos.y - etr.pos.y)
							if tlen > 1 and (h_fwd.x * tx + h_fwd.y * ty) >= 0.45 then
								direct_threat = true
							end
						end
					elseif etr.channel_spell then
						direct_threat = true
					elseif Ability.IsInAbilityPhase then
						for i = 0, 10 do
							local ab = NPC.GetAbilityByIndex(h, i)
							if ab and Ability.IsInAbilityPhase(ab) then
								local ab_nm = Ability.GetName(ab) or ""
								if not K.TP_CHANNEL_ABILITIES[ab_nm] then
									direct_threat = true
									break
								end
							end
						end
					end
				end
			end
		end
	end

	if not has_free_enemy then
		return false
	end

	local cur_hp = H.hp_pct(me)
	if direct_threat or cur_hp <= 60 then
		return true
	end

	local hist = state.self_hp_hist
	if type(hist) == "table" and #hist > 0 then
		local max_hp = cur_hp
		for i = 1, #hist do
			if (now - hist[i].t) <= 0.60 and hist[i].hp > max_hp then
				max_hp = hist[i].hp
			end
		end
		if (max_hp - cur_hp) >= 8.0 then
			return true
		end
	end
	return false
end

function H.control_units(me, target, now)
	if not ui.unit_control:Get() or not ui.unit_attack:Get() or not target then return end
	if now - (state.last_unit_order_at or 0) < 0.30 or H.queue_len() >= 2 then return end
	local tr = state.enemies[target]
	if not tr or tr.dormant or tr.invuln or tr.out_of_game or tr.nightmared then return end
	local pl = Players.GetLocal()
	if not pl then return end
	local allow_illus = ui.unit_types:Get("Illusions")
	local allow_summons = ui.unit_types:Get("Summons")
	if not allow_illus and not allow_summons then return end

	local my_team = Entity.GetTeamNum(me)
	local ordered = false
	for _, u in ipairs(NPCs.GetAll() or {}) do
		if u and not H.same_entity(u, me) and Entity.IsAlive(u) and not Entity.IsDormant(u)
			and Entity.GetTeamNum(u) == my_team and not NPC.IsStructure(u) and not NPC.IsCourier(u) then
			local owner = Entity.GetOwner(u) or (Entity.RecursiveGetOwner and Entity.RecursiveGetOwner(u))
			if H.same_entity(owner, me) or H.same_entity(owner, pl) then
				local is_illu = NPC.IsIllusion(u)
				local is_summon = (not is_illu) and (not Entity.IsHero(u))
				if (is_illu and allow_illus) or (is_summon and allow_summons) then
					Player.AttackTarget(pl, u, target, false, false, false, K.ORDER_ID, false)
					ordered = true
				end
			end
		end
	end
	if ordered then
		state.last_unit_order_at = now
	end
end

function H.run_combo(me, target, now)
	local tr = target and state.enemies[target] or nil

	-- Post-Pulverize chain-stun release once windup passes release sub-ability 0.3s AbilityCooldown floor
	if (state.combo_ult_q_active or state.combo_ult_q_queued) and (not H.is_pulverizing(me))
		and H.get_onslaught_phase(me) == "windup" then
		local elapsed_r = H.get_onslaught_reach(me, now)
		if elapsed_r >= 0.10 then
			H.check_onslaught_release_fuse(me, now, elapsed_r)
			local try_at = state.onslaught_release_try_at or 0
			if try_at > 0 and (now - try_at) >= 0.07 then
				state.onslaught_last_release_at = 0
				state.onslaught_release_try_at = 0
				local r_ent = H.get_action_entity(me, "release")
				if r_ent and state.item_cast_cd then state.item_cast_cd[r_ent] = 0 end
			end
			local ok_rel, rel_ent = H.can_cast_action(me, "release", true)
			if ok_rel and rel_ent and (not Ability.IsHidden(rel_ent)) then
				local mp_r = Entity.GetAbsOrigin(me)
				local tp_r = (target and tr) and H.target_pos(target, tr) or nil
				if (not mp_r) or (not tp_r) or H.dist2d(mp_r, tp_r) <= 340 then
					if H.cast_order(me, "release", nil, nil, true) then
						state.pending_cast = nil
						state.combo_ult_q_pending = false
						state.combo_ult_q_queued = false
						state.combo_ult_q_active = true
						state.combo_ult_q_until = now + 0.30
						H.dbg(string.format("Combo Ult Chain-Stun: Release (t=%.2fs)", elapsed_r))
						return
					end
				end
			end
		end
	end

	if H.tick_pending_cast(me, now) then return end

	-- Track Pulverize channel start/end inside combo for the post-ult Onslaught stun extension
	local pulv_self = NPC.HasModifier(me, K.MODS.pulverize_self)
	if not pulv_self and NPC.IsChannellingAbility and NPC.IsChannellingAbility(me) then
		local ca = NPC.GetChannellingAbility and NPC.GetChannellingAbility(me) or nil
		pulv_self = ca ~= nil and Ability.GetName(ca) == K.SPELLS.pulverize.ability
	end
	if pulv_self then
		if not state.combo_ult_channel then
			state.combo_ult_chan_at = now
			state.combo_ult_q_queued = false
			state.combo_ult_q_active = false
		end
		state.combo_ult_channel = true
		state.combo_ult_q_pending = false
		state.combo_ult_q_target = target or state.combo_ult_q_target
		state.combo_post_ult_trample = false
	elseif state.combo_ult_channel then
		state.combo_ult_channel = false
		state.combo_ult_ended_at = now
		local q_on = ui.combo_ult_q_extend ~= nil and ui.combo_ult_q_extend:Get()
			and ui.combo_abilities:Get(K.SPELLS.onslaught.menu)
		state.combo_ult_q_pending = (q_on and (target ~= nil or state.combo_ult_q_target ~= nil)) and true or false
		state.combo_ult_q_target = q_on and (target or state.combo_ult_q_target) or nil
		state.combo_ult_q_active = state.combo_ult_q_pending
		state.combo_ult_q_until = state.combo_ult_q_pending and (now + 1.5) or 0
		if not q_on then
			state.combo_ult_q_queued = false
		end
		state.combo_post_ult_trample = (ui.combo_abilities:Get(K.SPELLS.trample.menu) and not H.is_trampling(me)) and true or false
	end
	if state.combo_ult_q_active and (not state.combo_ult_q_pending) and (not state.combo_ult_q_queued)
		and now > (state.combo_ult_q_until or 0)
		and H.get_onslaught_phase(me) == nil
		and not (state.pending_cast and state.pending_cast.id == "onslaught") then
		state.combo_ult_q_active = false
	end

	-- 1. If Onslaught is already active (windup or charge), run Smart Onslaught steering & auto-release!
	if H.get_onslaught_phase(me) ~= nil then
		state.combo_ult_q_pending = false
		state.combo_ult_q_queued = false
		if state.combo_ult_q_active and H.get_onslaught_phase(me) == "charge" then
			state.combo_ult_q_until = now + 0.05
		end
		if target then H.control_units(me, target, now) end
		H.run_smart_onslaught(me, target, tr, now, false, nil)
		return
	end

	-- 2. If Pulverize channel is active, Shift-queue Onslaught once >=0.25s into channel (works for all durations & lvl 25 talent)
	if H.is_pulverizing(me) then
		if target then H.control_units(me, target, now) end
		if target and tr and tr.alive and not tr.dormant and not tr.invuln and not tr.out_of_game and not tr.immune
			and ui.combo_ult_q_extend ~= nil and ui.combo_ult_q_extend:Get()
			and ui.combo_abilities:Get(K.SPELLS.onslaught.menu) then
			local in_chan = NPC.HasModifier(me, K.MODS.pulverize_self) or (NPC.IsChannellingAbility and NPC.IsChannellingAbility(me))
			local chan_el = now - (state.combo_ult_chan_at or now)
			if in_chan and (not state.combo_ult_q_queued) and chan_el >= 0.25 then
				local q_ent = H.get_action_entity(me, "onslaught")
				if q_ent and Ability.GetLevel(q_ent) > 0 and not Ability.IsHidden(q_ent) and Ability.IsActivated(q_ent)
					and (Ability.GetCooldown(q_ent) or 0) <= 0.05
					and (NPC.GetMana(me) or 0) >= (Ability.GetManaCost(q_ent) or 0)
					and not NPC.IsSilenced(me) and not H.is_rooted_or_leashed(me) then
					local aim = H.target_pos(target, tr)
					local mp_p = Entity.GetAbsOrigin(me)
					if aim and mp_p then
						if H.dist2d(mp_p, aim) < 120 then
							aim = H.extend2d(mp_p, aim, 450, H.get_forward(me))
						end
						if H.cast_order(me, "onslaught", nil, aim, false, true) then
							state.combo_ult_q_queued = true
							state.combo_ult_q_target = target
							state.combo_ult_q_active = true
							state.combo_ult_q_until = now + 5.0
							state.onslaught_auto_target = target
							state.onslaught_auto_until = now + 5.0
							H.mark_auto_order_tick()
							H.dbg(string.format("Combo Ult: Shift-queued Onslaught (el=%.2fs)", chan_el))
							return
						end
					end
				end
			end
		end
		if ui.protect_pulverize:Get() then
			if state.combo_ult_q_queued then
				return
			end
			if ui.combo_abilities:Get(K.SPELLS.uproar.menu) then
				H.run_smart_uproar(me, now, true, true)
			end
			H.try_self_items(me, now, true)
			return
		end
	end

	if not target or not tr then
		H.try_attack_or_move(me, nil, nil, now)
		return
	end

	H.control_units(me, target, now)

	local mp = Entity.GetAbsOrigin(me)
	local tp = H.target_pos(target, tr)
	if not mp or not tp then return end
	local dist = H.dist2d(mp, tp)

	-- 2b. Post-Pulverize Onslaught stun extension: wait briefly for Shift-queued Onslaught, fallback to direct cast if needed
	if state.combo_ult_q_pending then
		local q_enabled = ui.combo_ult_q_extend ~= nil and ui.combo_ult_q_extend:Get()
			and ui.combo_abilities:Get(K.SPELLS.onslaught.menu)
		local expired = (now - (state.combo_ult_ended_at or 0)) > 0.85
		local tgt_ok = H.same_entity(state.combo_ult_q_target, target)
			and tr.alive and not tr.dormant and not tr.invuln and not tr.out_of_game and not tr.immune
		if (not q_enabled) or expired or (not tgt_ok) then
			state.combo_ult_q_pending = false
			state.combo_ult_q_queued = false
			state.combo_ult_q_active = false
		elseif state.combo_ult_q_queued and (now - (state.combo_ult_ended_at or 0)) < (H.ping() + 0.16) then
			return
		else
			state.combo_ult_q_queued = false
			local ok_q, q_ent = H.can_cast_action(me, "onslaught", false)
			if ok_q and q_ent then
				local aim = tp
				if ui.aoe_cluster and ui.aoe_cluster:Get() then
					aim = H.cluster_aim(me, target, tp, 190, 0.25) or tp
				end
				if H.dist2d(mp, aim) < 120 then
					aim = H.extend2d(mp, aim, 450, H.get_forward(me))
				end
				local sent, sent_ent, used_pos = H.cast_order(me, "onslaught", nil, aim, true)
				if sent then
					H.begin_pending_cast(me, "onslaught", sent_ent, target, used_pos, now)
					state.combo_ult_q_pending = false
					state.combo_ult_q_active = true
					state.combo_ult_q_until = now + 1.5
					state.onslaught_auto_target = target
					state.onslaught_auto_until = now + 2.5
					H.mark_auto_order_tick()
					H.dbg("Combo Post-Ult Onslaught stun extend (fallback)")
					return
				end
			elseif q_ent and Ability.GetCooldown(q_ent) > 0.5 then
				state.combo_ult_q_pending = false
				state.combo_ult_q_active = false
				state.combo_ult_q_until = 0
			end
		end
	end

	local ok_ult, ult_ent = false, nil
	if ui.combo_abilities:Get(K.SPELLS.pulverize.menu) and not H.ult_blocked_by_trample(me) then
		ok_ult, ult_ent = H.can_cast_action(me, "pulverize", false)
	end
	local ult_range = ok_ult and ult_ent and H.spell_cast_range(me, ult_ent, K.SPELLS.pulverize, "pulverize") or 200
	local ult_allowed_target = ok_ult and ((not tr.immune) or ui.combo_bkb_pierce_ult:Get())

	local opener_onslaught = state.combo_force_q_opener or (ui.combo_opener and ui.combo_opener:Get() == 1)
	local blink_mode = state.combo_force_q_opener and 0 or ui.combo_blink_mode:Get() -- 0=Off, 1=Engage, 2=Smart
	local ok_blink, blink_ent = H.is_blink_ready(me)
	local blink_avail = (ok_blink == true) and (blink_ent ~= nil) and (blink_mode > 0)
	local blink_range = blink_avail and H.get_blink_max_range(me, blink_ent) or 0
	local blink_can_reach = blink_avail and (dist <= (blink_range + ult_range + 220))

	-- Keep defensive & speed items active in combat
	H.try_self_items(me, now, true)
	H.try_neutral_saves(me, true, now)

	-- Smart Uproar (stack burst / Aghanim Break / pre-combo steroid)
	if ui.combo_abilities:Get(K.SPELLS.uproar.menu) then
		local pre_burst = dist <= 650
		if H.run_smart_uproar(me, now, true, pre_burst) then return end
	end

	if tr.invuln or tr.out_of_game then
		H.try_attack_or_move(me, target, tr, now)
		return
	end

	-- 2c. Activate Trample right after Pulverize finishes (or right after post-ult Onslaught stun extend finishes)
	if state.combo_post_ult_trample then
		if H.is_trampling(me) or (now - (state.combo_ult_ended_at or 0)) > 4.0 or not ui.combo_abilities:Get(K.SPELLS.trample.menu) then
			state.combo_post_ult_trample = false
		elseif (not state.combo_ult_q_pending) and (not state.combo_ult_q_active) and H.get_onslaught_phase(me) == nil then
			if dist <= 650 and not (ui.trample_no_ult:Get() and H.should_cast_refresher(me, target, tr, dist, now)) then
				local ok_tr, tr_ent = H.can_cast_action(me, "trample", false)
				if ok_tr and tr_ent then
					if H.cast_order(me, "trample", nil, nil, true) then
						state.combo_post_ult_trample = false
						H.mark_auto_order_tick()
						H.dbg("Combo Post-Pulverize Trample")
					end
				elseif tr_ent and Ability.GetCooldown(tr_ent) > 0.5 then
					state.combo_post_ult_trample = false
				end
			end
		end
	end

	-- 3. Gap-Close A: Onslaught (Q)
	--    Pulverize First (default): saves Q for post-ult chain stun when Blink/Ult can reach; uses Q as engage only if Blink can't reach or Pulverize is on CD.
	--    Onslaught First: checks Q before Blink to initiate with Onslaught first.
	local ons_mode = ui.combo_onslaught_mode:Get() -- 0=Off, 1=Gap-Close, 2=Always
	local skip_ons_for_bkb_ult = ult_allowed_target and tr.immune and dist <= 450
	local trampling_now = H.is_trampling(me)
	local trample_q_allow = (not trampling_now) or ((not ult_allowed_target or ons_mode == 2) and dist >= 360)
	if (now >= (state.onslaught_manual_cancel_until or 0)) and ons_mode > 0 and (not skip_ons_for_bkb_ult) and (not tr.immune) and ui.combo_abilities:Get(K.SPELLS.onslaught.menu)
		and trample_q_allow and not tr.pulverized then
		local ok_q, q_ent = H.can_cast_action(me, "onslaught", false)
		if ok_q and q_ent then
			local want_q = false
			if opener_onslaught then
				if ons_mode == 2 then
					want_q = (dist <= 1850)
				else
					local thr = ult_allowed_target and 280 or 240
					want_q = (dist >= thr and dist <= 1900)
				end
			else
				if ult_allowed_target then
					if (not blink_can_reach) and dist <= 1900 then
						if ons_mode == 2 then
							want_q = (dist > (ult_range + 80))
						else
							want_q = (dist >= math.max(360, ult_range + 160))
						end
					end
				else
					if ons_mode == 2 then
						want_q = (dist <= 1850)
					else
						want_q = (dist >= 240 and dist <= 1900)
					end
				end
			end
			if want_q then
				local base_pred = H.predict_enemy_pos(target, 0.35, now) or tp
				local pred, multi_used = H.onslaught_multi_line_aim(me, mp, target, base_pred, tp, 190, 1200, false, now)
				if not multi_used then
					pred = H.cluster_aim(me, target, base_pred, 190, 0.35) or base_pred
				end
				local sent, sent_ent, used_pos = H.cast_order(me, "onslaught", nil, pred, true)
				if sent then
					H.begin_pending_cast(me, "onslaught", sent_ent, target, used_pos, now)
					H.dbg("Combo Onslaught initiated (opener=" .. (opener_onslaught and "Q" or "R") .. ", d=" .. tostring(math.floor(dist)) .. ")")
					return
				end
			end
		end
	end

	-- 4. Gap-Close B: Blink Dagger / Overwhelming Blink (supports Edge Clamp, Cluster Offset & Smart mode)
	if ok_blink and blink_ent and blink_mode > 0 then
		local b_range = H.get_blink_max_range(me, blink_ent)
		local smart_can_skip = (blink_mode == 2) and (not ok_ult) and (not H.can_cast_action(me, "trample", false)) and dist <= 520
		local need_blink = (not smart_can_skip) and ((blink_mode == 1 and dist > 260) or (blink_mode == 2 and dist > 330))
		local max_engage_d = b_range + ult_range + 220
		if need_blink and dist <= max_engage_d then
			local pred = H.predict_enemy_pos(target, 0.12 + H.ping(), now) or tp
			local desired = pred
			if blink_mode == 2 and ui.aoe_cluster:Get() then
				local cl = H.cluster_aim(me, target, pred, math.min(500, ult_range + 260), 0.45)
				if cl and H.dist2d(cl, pred) <= (ult_range + 25) then
					desired = cl
				end
			else
				desired = H.extend2d(pred, mp, 95)
			end
			if H.dist2d(mp, desired) > (b_range - 15) then
				desired = H.extend2d(mp, desired, b_range - 15)
			end
			local land_pt = H.find_traversable_near(mp, desired, b_range - 15)
			if land_pt and H.dist2d(mp, land_pt) <= (b_range - 10) and H.dist2d(land_pt, pred) <= (ult_range + 260) then
				if H.should_pre_bkb_for_ult(me, target, tr, land_pt, now) then
					local ok_bkb, bkb = H.can_cast_action(me, "bkb", false)
					if ok_bkb and bkb then
						H.cast_order(me, "bkb", nil, nil, true)
					end
				end
				local sent, sent_ent, used_pos = H.cast_order(me, "blink", nil, land_pt, true)
				if sent then
					H.begin_pending_cast(me, "blink", sent_ent, target, used_pos, now)
					H.dbg("Combo Blink engage (mode=" .. tostring(blink_mode) .. ", d=" .. tostring(math.floor(dist)) .. ")")
					return
				end
			end
		end
	end

	-- 5. Harpoon pull before Onslaught/Pulverize when in mid-range (300..700u)
	if ui.items_enable:Get() and H.is_hud_item_enabled("harpoon", "off") and dist >= 300 and dist <= 700
		and not tr.immune and not tr.linken and not tr.lotus and not tr.dormant then
		local ok_hp, hp_ent = H.can_cast_action(me, "harpoon", false)
		if ok_hp and hp_ent then
			local sent, sent_ent = H.cast_order(me, "harpoon", target, tp, true)
			if sent then
				H.begin_pending_cast(me, "harpoon", sent_ent, target, tp, now)
				H.dbg("Combo Harpoon pull")
				return
			end
		end
	end

	-- 6. Linken's Sphere breaker if target is protected and we want to Pulverize / Hex / Bloodthorn
	if tr.linken and not tr.dormant and dist <= 900 then
		if H.try_linken_break(me, target, tr, now) then
			return
		end
	end

	-- 7. Pre-Pulverize Offensive Control / Amps (Hex, Abyssal, Bloodthorn, Orchid, Shiva [if pre-shiva on], Veil, Nullifier)
	local picked_id = H.pick_smart_item(me, target, dist, tr, now, true)
	if picked_id then
		local tgt_arg = (K.ITEMS[picked_id].target == "enemy") and target or nil
		local pos_arg = (K.ITEMS[picked_id].target == "point") and (H.predict_enemy_pos(target, 0.15, now) or tp) or tp
		if picked_id == "fallen_sky" and ui.aoe_cluster:Get() then
			pos_arg = H.cluster_aim(me, target, pos_arg, 260, 0.45)
		end
		local sent, sent_ent, used_pos = H.cast_order(me, picked_id, tgt_arg, pos_arg, true)
		if sent then
			H.begin_pending_cast(me, picked_id, sent_ent, target, used_pos, now)
			H.dbg("Combo Pre-Ult Item: " .. picked_id)
			if not K.INSTANT_SELF_ITEMS[picked_id] then
				return
			end
		end
	end

	-- 8. Pre-Pulverize Buffs + Pulverize! (Fires buffs 1 server tick BEFORE Pulverize so channel never drops them)
	if ult_allowed_target and dist <= (ult_range + 45) and not tr.dormant and not tr.linken
		and not H.shield_blocks_action(me, "pulverize", ult_ent, K.SPELLS.pulverize, target, tr, now) then
		local fired_pre = false
		if H.should_pre_bkb_for_ult(me, target, tr, mp, now) then
			local ok_b, b_ent = H.can_cast_action(me, "bkb", false)
			if ok_b and b_ent and H.cast_order(me, "bkb", nil, nil, true) then
				H.dbg("Combo Pre-Pulverize BKB")
				fired_pre = true
			end
		end
		if ui.items_enable:Get() and ui.combo_pre_blademail:Get()
			and H.should_cast_blademail(me, mp, now) then
			local ok_bm, bm_ent = H.can_cast_action(me, "blade_mail", false)
			if ok_bm and bm_ent and H.cast_order(me, "blade_mail", nil, nil, true) then
				H.dbg("Combo Pre-Pulverize Blade Mail")
				fired_pre = true
			end
		end
		if ui.items_enable:Get() and ui.combo_pre_shiva:Get() then
			local ok_sh, sh_ent = H.can_cast_action(me, "shiva", false)
			if ok_sh and sh_ent and H.cast_order(me, "shiva", nil, nil, true) then
				H.dbg("Combo Pre-Pulverize Shiva")
				fired_pre = true
			end
		end
		if fired_pre then
			H.mark_auto_order_tick()
			return
		end

		local sent, sent_ent = H.cast_order(me, "pulverize", target, tp, true)
		if sent then
			H.begin_pending_cast(me, "pulverize", sent_ent, target, tp, now)
			H.dbg("Combo Pulverize cast!")
			return
		end
	end

	-- 9. Shard Rock Throw Chain Stun (supports near-range splash >= min_r - imp_r + 50, cluster shift & max range)
	if ui.combo_rock_chain:Get() and ui.combo_abilities:Get(K.SPELLS.rock_throw.menu) and H.has_shard(me) and not tr.immune then
		local ok_rt, rt_ent = H.can_cast_action(me, "rock_throw", false)
		if ok_rt and rt_ent then
			local min_r, max_r, imp_r, min_t, max_t = H.get_rock_stats(me, rt_ent)
			local t_est = min_t + (max_t - min_t) * H.clamp((dist - min_r) / math.max(1, max_r - min_r), 0, 1)
			local pred_rt = H.predict_enemy_pos(target, 0.25 + t_est + H.ping(), now) or tp
			local shifted = H.cluster_aim(me, target, pred_rt, imp_r, 0.40) or pred_rt
			local lo_r, hi_r, _, _, max_err = H.rock_throw_bounds(min_r, max_r, imp_r)
			local aim, d_rt = H.clamp_rock_throw_aim(mp, shifted, min_r, max_r, imp_r)
			local hard_rem = math.max(0, (tr.hard_disable_end or 0) - now)
			if d_rt >= lo_r and d_rt <= hi_r and hard_rem <= (0.25 + t_est + 0.18) then
				if H.dist2d(aim, pred_rt) <= max_err then
					local sent, sent_ent, used_pos = H.cast_order(me, "rock_throw", nil, aim, true)
					if sent then
						H.begin_pending_cast(me, "rock_throw", sent_ent, target, used_pos, now)
						H.dbg(string.format("Combo Shard Rock Throw (d=%.0f, eta=%.2fs)", d_rt, t_est))
						return
					end
				end
			end
		end
	end

	-- 10. Secondary Offensive / Neutral Items
	local sec_id = H.pick_smart_item(me, target, dist, tr, now, false)
	if sec_id then
		local tgt_arg = (K.ITEMS[sec_id].target == "enemy") and target or nil
		local pos_arg = (K.ITEMS[sec_id].target == "point") and (H.predict_enemy_pos(target, 0.18, now) or tp) or tp
		if sec_id == "fallen_sky" and ui.aoe_cluster:Get() then
			pos_arg = H.cluster_aim(me, target, pos_arg, 260, 0.45)
		end
		local sent, sent_ent, used_pos = H.cast_order(me, sec_id, tgt_arg, pos_arg, true)
		if sent then
			H.begin_pending_cast(me, sec_id, sent_ent, target, used_pos, now)
			H.dbg("Combo Item: " .. sec_id)
			if not K.INSTANT_SELF_ITEMS[sec_id] then return end
		end
	end

	-- 11. Refresher Orb (Round 2 when Pulverize + core tools are on CD)
	if H.should_cast_refresher(me, target, tr, dist, now) then
		local sent = H.cast_order(me, "refresher", nil, nil, true)
		if sent then
			H.dbg("Combo Refresher Orb!")
			return
		end
	end

	-- 12. Trample + 140u Step-Distance Orbit Abuse
	-- If Pulverize is ready and Trample blocks it (trample_no_ult), or post-ult Onslaught is pending/active, hold Trample so combo runs Ult -> Onslaught -> Trample
	local hold_trample_for_ult = ok_ult and ui.trample_no_ult:Get() and ult_allowed_target
		and not tr.dormant and not tr.invuln and not tr.out_of_game and not tr.linken
		and not H.shield_blocks_action(me, "pulverize", ult_ent, K.SPELLS.pulverize, target, tr, now)
	local hold_trample_for_q = state.combo_ult_q_pending or state.combo_ult_q_active or state.combo_ult_q_queued
	if ui.combo_abilities:Get(K.SPELLS.trample.menu) and not hold_trample_for_ult and not hold_trample_for_q then
		if H.run_trample_orbit(me, target, tr, now, true, true) then
			return
		end
	elseif H.is_trampling(me) and not hold_trample_for_q then
		if H.run_trample_orbit(me, target, tr, now, false, true) then
			return
		end
	end

	-- 13. Pullback on Cooldown -> Fallback Melee Attack / Chase
	if (not hold_trample_for_q) and (not state.combo_post_ult_trample)
		and H.try_combo_pullback(me, target, tr, mp, tp, dist, now) then
		return
	end
	H.try_attack_or_move(me, target, tr, now)
end

function H.is_point_under_enemy_tower(me, pt)
	if not me or not pt or not Towers or type(Towers.GetAll) ~= "function" then return false end
	for _, tw in ipairs(Towers.GetAll() or {}) do
		if tw and Entity.IsEntity(tw) and Entity.IsAlive(tw) and not Entity.IsSameTeam(me, tw) then
			local twp = Entity.GetAbsOrigin(tw)
			if twp and H.dist2d(pt, twp) <= 860 then
				return true
			end
		end
	end
	return false
end

function H.try_combo_pullback(me, target, tr, mp, tp, dist, now)
	if not (ui.combo_pullback and ui.combo_pullback:Get()) or not target or not tr or not mp or not tp then
		state.pullback_active = false
		return false
	end
	if H.is_pulverizing(me) or H.get_onslaught_phase(me) ~= nil or H.is_trampling(me) then
		state.pullback_active = false
		return false
	end
	if (not state.combo_force_q_opener) and H.is_blink_ready(me) then
		state.pullback_active = false
		return false
	end

	for _, id in ipairs({ "pulverize", "onslaught", "trample" }) do
		local ab = H.get_action_entity(me, id)
		if (not ab) or Ability.GetLevel(ab) <= 0 or (Ability.GetCooldown(ab) or 0) <= 1.0 then
			state.pullback_active = false
			return false
		end
	end

	if H.hp_pct(target) <= 30 or H.can_burst_kill_now(me, target, tr) then
		state.pullback_active = false
		return false
	end
	local atk_r = (NPC.GetAttackRange(me) or 150) + (NPC.GetAttackRangeBonus(me) or 0)
	local me_dmg = (NPC.GetTrueDamage and NPC.GetTrueDamage(me)) or (NPC.GetMinDamage and NPC.GetMinDamage(me)) or 70
	if dist <= (atk_r + 140) and Entity.GetHealth(target) <= H.phys_damage_to(me, target, me_dmg * 2.0, false) then
		state.pullback_active = false
		return false
	end

	-- Respect manual orders / S key immediately (1.5s window) without letting fallback attack overwrite
	if now < (state.pullback_manual_until or 0) then
		state.pullback_active = false
		return true
	end

	state.pullback_active = true
	if dist >= 660 then
		return true
	end

	if (now - (state.pullback_last_move_at or 0)) < 0.12 or H.queue_len() >= 3 then
		return true
	end

	local fpos = H.get_fountain_pos(me)
	local fwd = H.get_forward(me) or Vector(1, 0, 0)
	local ax, ay, alen = H.norm2d(mp.x - tp.x, mp.y - tp.y)
	if alen < 5 then
		ax, ay = -fwd.x, -fwd.y
	end
	local fx, fy, flen = H.norm2d(fpos.x - mp.x, fpos.y - mp.y)
	if flen < 5 then
		fx, fy = ax, ay
	end

	local step_d = H.clamp(700 - dist, 280, 700)
	local function build_retreat(w_away, w_fount)
		local bx, by, blen = H.norm2d(ax * w_away + fx * w_fount, ay * w_away + fy * w_fount)
		if blen < 0.01 then bx, by = ax, ay end
		local raw = Vector(mp.x + bx * step_d, mp.y + by * step_d, H.ground_z(mp.x + bx * step_d, mp.y + by * step_d, mp.z))
		if H.dist2d(raw, tp) < 500 then
			raw = H.extend2d(tp, raw, 700)
		end
		return H.find_traversable_near(mp, raw, 760)
	end

	local dst = build_retreat(0.55, 0.45)
	if dst and H.is_point_under_enemy_tower(me, dst) and not H.is_point_under_enemy_tower(me, mp) then
		local alt_fount = build_retreat(0.20, 0.80)
		if alt_fount and H.dist2d(alt_fount, tp) >= 500 and not H.is_point_under_enemy_tower(me, alt_fount) then
			dst = alt_fount
		else
			local alt_away = build_retreat(1.0, 0.0)
			if alt_away and H.dist2d(alt_away, tp) >= 500 and not H.is_point_under_enemy_tower(me, alt_away) then
				dst = alt_away
			end
		end
	end

	if dst and H.dist2d(dst, tp) >= 500 then
		NPC.MoveTo(me, dst, false, false, false, false, K.ORDER_ID, false)
		state.pullback_last_move_at = now
		state.last_move_at = now
	end
	return true
end

-- ============================================================================
-- Escape & Wave Clear / Jungle Farm Engines
-- ============================================================================
function H.get_escape_target_pos(me)
	local mp = Entity.GetAbsOrigin(me)
	local mode = ui.escape_dir:Get()
	if mode == 1 then
		return Input.GetWorldCursorPos() or H.get_fountain_pos(me)
	elseif mode == 2 and mp then
		local sx, sy, cnt = 0, 0, 0
		for _, tr in pairs(state.enemies) do
			if tr.alive and not tr.dormant and tr.pos and H.dist2d(mp, tr.pos) <= 1400 then
				sx = sx + (mp.x - tr.pos.x)
				sy = sy + (mp.y - tr.pos.y)
				cnt = cnt + 1
			end
		end
		if cnt > 0 then
			local dx, dy, len = H.norm2d(sx, sy)
			if len > 0.001 then
				return Vector(mp.x + dx * 1500, mp.y + dy * 1500, mp.z)
			end
		end
	end
	return H.get_fountain_pos(me)
end

function H.is_escape_item_enabled(id)
	local d = K.ITEMS[id]
	if not d or not ui.escape_items then return false end
	return ui.escape_items:Get(d.menu) == true
end

function H.run_escape(me, now)
	if H.tick_pending_cast(me, now) then return true end
	if H.is_pulverizing(me) then return true end

	local mp = Entity.GetAbsOrigin(me)
	if not mp then return true end
	local esc_pos = H.get_escape_target_pos(me) or H.get_fountain_pos(me)
	local fwd = H.get_forward(me) or Vector(1, 0, 0)
	local hp_pct = H.hp_pct(me)

	if H.get_onslaught_phase(me) ~= nil then
		if H.is_escape_item_enabled("phase_boots") then
			local ok_pb, pb = H.can_cast_action(me, "phase_boots", true)
			if ok_pb and pb then
				H.cast_order(me, "phase_boots", nil, nil, true)
			end
		end
		return H.run_smart_onslaught(me, nil, nil, now, true, esc_pos)
	end

	local near_danger, closest_enemy, closest_d = false, nil, math.huge
	for h, tr in pairs(state.enemies) do
		if tr.alive and not tr.dormant and tr.pos then
			local hd = H.dist2d(mp, tr.pos)
			if hd <= 1150 then
				near_danger = true
				if hd < closest_d then closest_d = hd; closest_enemy = h end
			end
		end
	end

	-- 1. Dispel Silence / Root / Leash immediately
	local silenced = NPC.IsSilenced(me)
	local rooted_me = H.is_rooted_or_leashed(me)
	if silenced or rooted_me then
		for _, id in ipairs({ "bkb", "lotus", "manta", "disperser", "minotaur_horn", "flicker" }) do
			if H.is_escape_item_enabled(id) or (K.ITEMS[id] and K.ITEMS[id].neutral and ui.neutrals_enable:Get() and H.is_hud_item_enabled(id, "neu_def")) then
				local ok, ent = H.can_cast_action(me, id, false)
				if ok and ent then
					local tgt = (K.ITEMS[id].target == "self" or K.ITEMS[id].target == "enemy") and me or nil
					local sent, sent_ent = H.cast_order(me, id, tgt, mp, true)
					if sent then
						H.begin_pending_cast(me, id, sent_ent, tgt, mp, now)
						H.dbg("Escape Dispel: " .. id)
						return true
					end
				end
			end
		end
		if rooted_me and ui.uproar_dispel:Get() and H.has_uproar_dispel_talent(me) and H.get_uproar_stacks(me) >= 1 then
			local ok_u, u_ent = H.can_cast_action(me, "uproar", true)
			if ok_u and u_ent and H.cast_order(me, "uproar", nil, nil, true) then
				H.dbg("Escape Uproar Dispel")
				return true
			end
		end
	end

	local invis = H.is_stealth_protected(me, now)
	if (not invis) and not rooted_me then
		-- 2. Instant Blinks (Blink Dagger / Fallen Sky / Flicker)
		if H.is_escape_item_enabled("blink") then
			local ok_b, b_ent = H.can_cast_action(me, "blink", false)
			if ok_b and b_ent then
				local br = H.get_blink_max_range(me, b_ent) - 20
				local b_pt = H.find_traversable_near(mp, H.extend2d(mp, esc_pos, br, fwd), br)
				local sent, sent_ent, used_pos = H.cast_order(me, "blink", nil, b_pt, true)
				if sent then
					state.escape_blinked_at = now
					H.begin_pending_cast(me, "blink", sent_ent, nil, used_pos, now)
					H.dbg("Escape Blink")
					return true
				end
			end
		end

		if H.is_escape_item_enabled("fallen_sky") then
			local ok_fs, fs_ent = H.can_cast_action(me, "fallen_sky", false)
			if ok_fs and fs_ent then
				local fs_pt = H.find_traversable_near(mp, H.extend2d(mp, esc_pos, 1180, fwd), 1180)
				local sent, sent_ent, used_pos = H.cast_order(me, "fallen_sky", nil, fs_pt, true)
				if sent then
					H.begin_pending_cast(me, "fallen_sky", sent_ent, nil, used_pos, now)
					H.dbg("Escape Fallen Sky")
					return true
				end
			end
		end

		if H.is_escape_item_enabled("flicker") and (near_danger or hp_pct <= 75) then
			local ok_fl, fl_ent = H.can_cast_action(me, "flicker", false)
			if ok_fl and fl_ent then
				local sent, sent_ent = H.cast_order(me, "flicker", nil, mp, true)
				if sent then
					H.begin_pending_cast(me, "flicker", sent_ent, nil, mp, now)
					H.dbg("Escape Flicker")
					return true
				end
			end
		end
	end

	-- 3. Mobility, Defensive & Neutral Escape Items (runs BEFORE Onslaught so items & neutrals always activate!)
	local seen_esc = {}
	local ordered_ids = {}
	for _, menu_name in ipairs(ui.escape_items:ListEnabled() or {}) do
		local id = H.find_item_by_menu(menu_name)
		if id and not seen_esc[id] then
			seen_esc[id] = true
			ordered_ids[#ordered_ids + 1] = id
		end
	end
	if ui.neutrals_enable:Get() then
		for _, menu_name in ipairs(ui.neutral_def:ListEnabled() or {}) do
			local id = H.find_item_by_menu(menu_name)
			if id and id ~= "mana_draught" and not seen_esc[id] and H.is_escape_item_enabled(id) then
				seen_esc[id] = true
				ordered_ids[#ordered_ids + 1] = id
			end
		end
	end

	local edx, edy = H.norm2d(esc_pos.x - mp.x, esc_pos.y - mp.y)
	local facing_dot = fwd.x * edx + fwd.y * edy

	for _, id in ipairs(ordered_ids) do
		local def = K.ITEMS[id]
		if def and id ~= "blink" and id ~= "fallen_sky" and id ~= "flicker" then
			local is_invis = (id == "glimmer" or id == "silver_edge" or id == "shadow_blade")
			if (not is_invis or (near_danger and not invis)) and (not invis or id == "phase_boots") then
				local ok, ent = H.can_cast_action(me, id, false)
				if ok and ent then
					local need, tgt, pos = false, nil, mp
					if id == "phase_boots" then
						need = not NPC.HasModifier(me, "modifier_item_phase_boots_active")
					elseif id == "force_staff" or id == "hurricane_pike" or id == "caduceus" then
						if not H.is_leashed(me) and (near_danger or hp_pct <= 85) then
							if facing_dot < 0.25 and hp_pct > 28 then
								if (now - state.last_move_at) >= 0.05 then
									NPC.MoveTo(me, esc_pos, false, false, false, false, K.ORDER_ID, false)
									state.last_move_at = now
								end
								return true
							end
							need, tgt = true, me
						end
					elseif id == "wind_waker" then
						need = (near_danger and (closest_d <= 700 or hp_pct <= 75)) or hp_pct <= 55
						tgt = me
					elseif id == "eul" then
						need = near_danger and closest_d <= 550 and hp_pct <= 60
						tgt = me
					elseif id == "psychic_headband" then
						if closest_enemy and closest_d <= 630 then
							local ctr = state.enemies[closest_enemy]
							if ctr and not ctr.immune and not ctr.invuln and not ctr.lotus and not ctr.linken then
								need, tgt, pos = true, closest_enemy, ctr.pos
							end
						end
					elseif id == "lotus" then
						need = (near_danger and (hp_pct <= 85 or closest_d <= 800)) or hp_pct <= 65
						tgt = me
					elseif id == "glimmer" then
						need = near_danger and not invis and (closest_d <= 950 or hp_pct <= 85)
						tgt = me
					elseif id == "disperser" then
						need = silenced or rooted_me or (near_danger and (hp_pct <= 85 or closest_d <= 850))
						tgt = me
					elseif id == "bkb" or id == "minotaur_horn" or id == "manta" then
						need = silenced or rooted_me or (near_danger and (hp_pct <= 75 or closest_d <= 750))
					elseif id == "idol_of_screeauk" then
						need = (near_danger and (hp_pct <= 85 or closest_d <= 800)) or hp_pct <= 65
					elseif is_invis then
						need = near_danger and not invis and (closest_d <= 950 or hp_pct <= 85)
					end

					if need then
						local sent, sent_ent = H.cast_order(me, id, tgt, pos, true)
						if sent then
							if is_invis then state.escape_invis_at = now end
							H.begin_pending_cast(me, id, sent_ent, tgt, pos, now)
							H.dbg("Escape Item: " .. id)
							return true
						end
					end
				end
			end
		end
	end

	-- 4. Onslaught Escape Charge
	if (not invis) and not rooted_me then
		local ok_q, q_ent = H.can_cast_action(me, "onslaught", false)
		if ok_q and q_ent then
			local aim = H.extend2d(mp, esc_pos, 950, fwd)
			local sent, sent_ent, used_pos = H.cast_order(me, "onslaught", nil, aim, true)
			if sent then
				H.begin_pending_cast(me, "onslaught", sent_ent, nil, used_pos, now)
				H.dbg("Escape Onslaught")
				return true
			end
		end
	end

	-- 5. Move toward Escape Direction
	if (now - state.last_move_at) >= 0.08 and H.queue_len() < 3 then
		NPC.MoveTo(me, esc_pos, false, false, false, false, K.ORDER_ID, false)
		state.last_move_at = now
	end
	return true
end

function H.run_wave_clear(me, now)
	if H.is_pulverizing(me) or H.get_onslaught_phase(me) ~= nil then return true end
	local mp = Entity.GetAbsOrigin(me)
	if not mp then return true end

	local my_team = Entity.GetTeamNum(me)
	local best_c, best_pos, best_cnt = nil, nil, 0
	local creeps = {}
	for _, u in ipairs(NPCs.GetAll() or {}) do
		if u and Entity.IsEntity(u) and Entity.IsAlive(u) and not Entity.IsDormant(u)
			and Entity.GetTeamNum(u) ~= my_team
			and (NPC.IsCreep(u) or (NPC.IsNeutral and NPC.IsNeutral(u)) or (NPC.IsRoshan and NPC.IsRoshan(u))) then
			local up = Entity.GetAbsOrigin(u)
			if up and H.dist2d(mp, up) <= 950 then
				creeps[#creeps + 1] = { u = u, pos = up }
			end
		end
	end

	local trample_ab = H.get_action_entity(me, "trample")
	local tr_rad = H.get_trample_radius(me, trample_ab)

	for i = 1, #creeps do
		local c = creeps[i]
		local cnt = 0
		for j = 1, #creeps do
			if H.dist2d(c.pos, creeps[j].pos) <= (tr_rad + 75) then
				cnt = cnt + 1
			end
		end
		if cnt > best_cnt or (cnt == best_cnt and best_pos and H.dist2d(mp, c.pos) < H.dist2d(mp, best_pos)) then
			best_cnt = cnt
			best_pos = c.pos
			best_c = c.u
		end
	end

	if not best_pos then
		if (now - state.last_move_at) >= 0.12 and H.queue_len() < 2 then
			local cp = Input.GetWorldCursorPos()
			if cp then
				NPC.MoveTo(me, cp, false, false, false, false, K.ORDER_ID, false)
				state.last_move_at = now
			end
		end
		return true
	end

	-- Pop Uproar when >= 4 stacks on multi-creep wave or Roshan
	local stacks = H.get_uproar_stacks(me)
	if stacks >= 4 and (best_cnt >= 3 or (NPC.IsRoshan and NPC.IsRoshan(best_c))) then
		local ok_u, u_ent = H.can_cast_action(me, "uproar", true)
		if ok_u and u_ent then
			H.cast_order(me, "uproar", nil, nil, true)
		end
	end

	local d = H.dist2d(mp, best_pos)
	if not H.is_trampling(me) and d <= (tr_rad + 140) then
		local ok_tr, tr_ent = H.can_cast_action(me, "trample", true)
		if ok_tr and tr_ent then
			H.cast_order(me, "trample", nil, nil, true)
		end
	end

	if H.is_trampling(me) then
		H.try_trample_boosters(me, best_c, d, now, false)
		if (now - (state.trample_last_move_at or 0)) >= 0.06 and H.queue_len() < 3 then
			local wp = H.compute_trample_waypoint(me, mp, best_pos, tr_rad, now)
			if wp then
				NPC.MoveTo(me, wp, false, false, false, false, K.ORDER_ID, false)
				state.trample_last_move_at = now
				state.last_move_at = now
				return true
			end
		end
		return true
	end

	local pl = Players.GetLocal()
	if pl and best_c and not NPC.IsAttacking(me) and (now - state.last_attack_at) >= 0.25 then
		Player.AttackTarget(pl, me, best_c, false, false, false, K.ORDER_ID, false)
		state.last_attack_at = now
		state.last_atk_target = best_c
	end
	return true
end

-- ============================================================================
-- Passive Automations: Auto Interrupt & Auto Killsteal
-- ============================================================================
function H.set_fog_tp_pos(rec, p)
	if not rec or not p then return false end
	if math.abs(p.x or 0) <= 1 and math.abs(p.y or 0) <= 1 then return false end
	rec.pos = H.copy_vec(p)
	rec.pos.z = H.ground_z(rec.pos.x, rec.pos.y, rec.pos.z)
	return true
end

function H.is_ally_tp_near(me, pos)
	if not pos then return false end
	for _, u in ipairs(Heroes.GetAll() or {}) do
		if u and Entity.IsEntity(u) and Entity.IsAlive(u) and not Entity.IsDormant(u)
			and Entity.IsSameTeam(me, u) and NPC.HasModifier(u, "modifier_teleporting") then
			local up = Entity.GetAbsOrigin(u)
			if up and H.dist2d(up, pos) <= 220 then
				return true
			end
		end
	end
	return false
end

function H.run_auto_interrupt(me, now)
	if not ui.auto_interrupt:Get() then return false end
	if H.is_pulverizing(me) or H.get_onslaught_phase(me) ~= nil then return false end
	if H.tick_pending_cast(me, now) or not H.can_issue_auto_order() then return false end

	local mp = Entity.GetAbsOrigin(me)
	if not mp then return false end
	local tools = ui.interrupt_tools:ListEnabled() or {}
	if #tools == 0 then return false end

	local want_tp = ui.interrupt_tp:Get()
	local want_fog_tp = want_tp and ui.interrupt_tp_fog and ui.interrupt_tp_fog:Get()
	local want_chan = ui.interrupt_channels:Get()
	local cands = {}

	for h, tr in pairs(state.enemies) do
		if tr.alive and tr.pos then
			local d = H.dist2d(mp, tr.pos)
			if d <= 2150 then
				if not tr.dormant then
					if not tr.invuln and not tr.out_of_game then
						local is_tp = want_tp and (tr.channel_tp or NPC.HasModifier(h, "modifier_teleporting"))
						local is_chan = want_chan and (tr.channel_spell or (NPC.IsChannellingAbility(h) and not NPC.HasModifier(h, "modifier_teleporting")))
						if is_tp or is_chan then
							cands[#cands + 1] = { h = h, tr = tr, d = d, is_tp_only = (is_tp and not is_chan), in_fog = false }
						end
					end
				elseif want_fog_tp and (tr.fog_tp_until or 0) > now and now >= (tr.fog_tp_fired_at or 0) then
					cands[#cands + 1] = {
						h = h,
						tr = { pos = tr.pos, tp_rem = math.max(0.1, tr.fog_tp_until - now), immune = false },
						d = d,
						is_tp_only = true,
						in_fog = true,
						enemy_tr = tr,
					}
				end
			end
		end
	end

	if want_fog_tp then
		for idx, rec in pairs(state.fog_tp_starts) do
			if (not rec) or now > (rec.end_at or 0) then
				state.fog_tp_starts[idx] = nil
			elseif rec.pos and now >= ((rec.created_at or 0) + 0.04) and now >= (rec.fired_until or 0) then
				local d = H.dist2d(mp, rec.pos)
				if d <= 2150 and not H.is_ally_tp_near(me, rec.pos) then
					local vis_dup = false
					for _, e_tr in pairs(state.enemies) do
						if e_tr.alive and not e_tr.dormant and e_tr.pos and H.dist2d(e_tr.pos, rec.pos) <= 260 then
							vis_dup = true
							break
						end
					end
					if not vis_dup then
						cands[#cands + 1] = {
							h = rec.hero,
							tr = { pos = rec.pos, tp_rem = math.max(0.1, rec.end_at - now), immune = false },
							d = d,
							is_tp_only = true,
							in_fog = true,
							fog_rec = rec,
						}
					end
				end
			end
		end
	end

	if #cands == 0 then return false end
	table.sort(cands, function(a, b)
		if a.in_fog ~= b.in_fog then return not a.in_fog end
		return a.d < b.d
	end)

	local ping = H.ping()
	for ci = 1, #cands do
		local c = cands[ci]
		local target, tr_t, dist, target_is_tp, in_fog = c.h, c.tr, c.d, c.is_tp_only, c.in_fog
		for ti = 1, #tools do
			local mname = tools[ti]
			if mname == K.SPELLS.rock_throw.menu and H.has_shard(me) and not tr_t.immune then
				local ok, rt = H.can_cast_action(me, "rock_throw", false)
				if ok and rt then
					local min_r, max_r, imp_r, min_t, max_t = H.get_rock_stats(me, rt)
					local lo_r, hi_r = H.rock_throw_bounds(min_r, max_r, imp_r)
					if dist >= lo_r and dist <= hi_r then
						local aim, _, in_splash, throw_d = H.clamp_rock_throw_aim(mp, tr_t.pos, min_r, max_r, imp_r)
						if in_splash then
							local t_est = min_t + (max_t - min_t) * H.clamp((throw_d - min_r) / math.max(1, max_r - min_r), 0, 1)
							local tp_ok = (not target_is_tp) or (not tr_t.tp_rem) or tr_t.tp_rem <= 0 or tr_t.tp_rem >= (0.25 + t_est + ping + 0.05)
							if tp_ok then
								local sent, sent_ent, used_pos = H.cast_order(me, "rock_throw", nil, aim, true)
								if sent then
									if c.fog_rec then c.fog_rec.fired_until = now + 2.5 end
									if c.enemy_tr then c.enemy_tr.fog_tp_fired_at = now + 2.5 end
									H.mark_auto_order_tick()
									H.begin_pending_cast(me, "rock_throw", sent_ent, target, used_pos, now)
									H.dbg(in_fog and "Auto Interrupt: Rock Throw (Fog TP)" or "Auto Interrupt: Rock Throw")
									return true
								end
							end
						end
					end
				end
			elseif mname == K.SPELLS.onslaught.menu and not tr_t.immune then
				local ok, q = H.can_cast_action(me, "onslaught", false)
				if ok and q and dist <= 1350 then
					local spd, max_ct, _, max_d = H.get_onslaught_stats(me, q)
					local need_t = math.max(0.18, (dist / math.max(1, max_d)) * max_ct)
					local t_fly = dist / math.max(1, spd)
					local tp_ok = (not target_is_tp) or (not tr_t.tp_rem) or tr_t.tp_rem <= 0 or tr_t.tp_rem >= (need_t + t_fly + ping + 0.06)
					if tp_ok and need_t <= 1.15 then
						local sent, sent_ent, used_pos = H.cast_order(me, "onslaught", nil, tr_t.pos, true)
						if sent then
							if c.fog_rec then c.fog_rec.fired_until = now + 2.5 end
							if c.enemy_tr then c.enemy_tr.fog_tp_fired_at = now + 2.5 end
							state.onslaught_auto_target = target
							state.onslaught_auto_pos = in_fog and H.copy_vec(tr_t.pos) or nil
							state.onslaught_auto_until = now + 2.2
							H.mark_auto_order_tick()
							H.begin_pending_cast(me, "onslaught", sent_ent, target, used_pos, now)
							H.dbg(in_fog and "Auto Interrupt: Onslaught (Fog TP)" or "Auto Interrupt: Onslaught")
							return true
						end
					end
				end
			elseif not in_fog then
				if mname == K.SPELLS.pulverize.menu and not tr_t.linken and not tr_t.lotus and not H.ult_blocked_by_trample(me) then
					local ok, ult = H.can_cast_action(me, "pulverize", false)
					if ok and ult and dist <= H.spell_cast_range(me, ult, K.SPELLS.pulverize, "pulverize") + 40 then
						local sent, sent_ent = H.cast_order(me, "pulverize", target, tr_t.pos, true)
						if sent then
							H.mark_auto_order_tick()
							H.begin_pending_cast(me, "pulverize", sent_ent, target, tr_t.pos, now)
							H.dbg("Auto Interrupt: Pulverize")
							return true
						end
					end
				elseif mname == K.ITEMS.hex.menu and not tr_t.immune and not tr_t.linken and not tr_t.lotus then
					local ok, it = H.can_cast_action(me, "hex", false)
					if ok and it and dist <= H.spell_cast_range(me, it, K.ITEMS.hex, "hex") + 25 then
						local sent, sent_ent = H.cast_order(me, "hex", target, tr_t.pos, true)
						if sent then H.mark_auto_order_tick(); H.begin_pending_cast(me, "hex", sent_ent, target, tr_t.pos, now); return true end
					end
				elseif mname == K.ITEMS.abyssal.menu and not tr_t.linken and not tr_t.lotus then
					local ok, it = H.can_cast_action(me, "abyssal", false)
					if ok and it and dist <= H.spell_cast_range(me, it, K.ITEMS.abyssal, "abyssal") + 25 then
						local sent, sent_ent = H.cast_order(me, "abyssal", target, tr_t.pos, true)
						if sent then H.mark_auto_order_tick(); H.begin_pending_cast(me, "abyssal", sent_ent, target, tr_t.pos, now); return true end
					end
				elseif mname == K.ITEMS.eul.menu and not tr_t.immune and not tr_t.linken and not tr_t.lotus then
					local id = H.can_cast_action(me, "wind_waker", false) and "wind_waker" or (H.can_cast_action(me, "eul", false) and "eul" or nil)
					if id then
						local it, def = H.get_action_entity(me, id)
						if it and dist <= H.spell_cast_range(me, it, def, id) + 25 then
							local sent, sent_ent = H.cast_order(me, id, target, tr_t.pos, true)
							if sent then H.mark_auto_order_tick(); H.begin_pending_cast(me, id, sent_ent, target, tr_t.pos, now); return true end
						end
					end
				end
			end
		end
	end
	return false
end

function H.can_burst_kill_now(me, target, tr)
	if not target or not tr or tr.dormant or tr.invuln or tr.out_of_game then return false end
	if H.has_any_mod(target, K.NO_KS_MODS) or H.has_any_mod(target, K.DMG_REDUCE_MODS) then return false end
	local hp = Entity.GetHealth(target)
	if hp <= 0 then return false end
	local mp = Entity.GetAbsOrigin(me)
	local tp = H.target_pos(target, tr)
	if not mp or not tp then return false end
	local dist = H.dist2d(mp, tp)
	local total = 0

	if H.has_shard(me) and not tr.immune then
		local ok_rt, rt = H.can_cast_action(me, "rock_throw", false)
		if ok_rt and rt then
			local min_r, max_r, imp_r, _, _, raw_rt = H.get_rock_stats(me, rt)
			local lo_r, hi_r = H.rock_throw_bounds(min_r, max_r, imp_r)
			if dist >= lo_r and dist <= hi_r then
				total = total + H.phys_damage_to(me, target, raw_rt, true)
			end
		end
	end
	if H.has_scepter(me) and not tr.immune and H.get_uproar_stacks(me) >= 1 and dist <= (1320 + H.get_aoe_bonus(me)) then
		local ok_up, up = H.can_cast_action(me, "uproar", true)
		if ok_up and up then
			total = total + H.magic_damage_to(me, target, 85)
		end
	end
	if not tr.immune then
		local ok_q, q = H.can_cast_action(me, "onslaught", false)
		if ok_q and q and dist <= 1650 then
			local _, _, _, _, base_p, _, kb_dmg = H.get_onslaught_stats(me, q)
			local est_frac = H.clamp(math.max(base_p, dist / 2000), base_p, 1.0)
			total = total + H.phys_damage_to(me, target, kb_dmg * est_frac, true)
		end
	end
	if H.is_hud_item_enabled("shiva", "off") and not tr.immune then
		local ok_sh, sh = H.can_cast_action(me, "shiva", true)
		if ok_sh and sh and dist <= 780 then
			local raw = Ability.GetLevelSpecialValueFor(sh, "blast_damage") or 225
			if raw <= 0 then raw = 225 end
			total = total + H.magic_damage_to(me, target, raw)
		end
	end
	return total >= (hp * 1.05)
end

function H.run_auto_ks(me, now)
	if not ui.auto_ks:Get() then return false end
	if H.is_pulverizing(me) or H.get_onslaught_phase(me) ~= nil then return false end
	if H.tick_pending_cast(me, now) or not H.can_issue_auto_order() then return false end

	local mp = Entity.GetAbsOrigin(me)
	if not mp then return false end
	local tools = ui.ks_tools:ListEnabled() or {}
	if #tools == 0 then return false end
	local ping = H.ping()
	local aoe_b = H.get_aoe_bonus(me)

	for h, tr in pairs(state.enemies) do
		if tr.alive and not tr.dormant and not tr.invuln and not tr.out_of_game and not tr.immune
			and tr.pos and H.is_real_enemy_hero(h)
			and not NPC.HasAegis(h) and not H.has_any_mod(h, K.NO_KS_MODS) and not H.has_any_mod(h, K.DMG_REDUCE_MODS) then
			local dist = H.dist2d(mp, tr.pos)
			if dist <= 2050 then
				local hp = Entity.GetHealth(h)
				local regen = (NPC.GetHealthRegen and NPC.GetHealthRegen(h)) or 0
				for i = 1, #tools do
					local mname = tools[i]
					if mname == K.SPELLS.rock_throw.menu and H.has_shard(me) then
						local ok, rt = H.can_cast_action(me, "rock_throw", false)
						if ok and rt then
							local min_r, max_r, imp_r, min_t, max_t, raw_rt = H.get_rock_stats(me, rt)
							local lo_r, hi_r = H.rock_throw_bounds(min_r, max_r, imp_r)
							local t_est = min_t + (max_t - min_t) * H.clamp((dist - min_r) / math.max(1, max_r - min_r), 0, 1)
							local lead_t = 0.25 + t_est + ping
							if H.phys_damage_to(me, h, raw_rt, true) >= (hp + regen * lead_t + 8) then
								local pred = H.predict_enemy_pos(h, lead_t, now) or tr.pos
								local aim, pd, in_splash = H.clamp_rock_throw_aim(mp, pred, min_r, max_r, imp_r)
								if pd >= lo_r and pd <= hi_r and in_splash then
									local sent, sent_ent, used_pos = H.cast_order(me, "rock_throw", nil, aim, true)
									if sent then H.mark_auto_order_tick(); H.begin_pending_cast(me, "rock_throw", sent_ent, h, used_pos, now); return true end
								end
							end
						end
					elseif mname == K.SPELLS.uproar.menu and H.has_scepter(me) and H.get_uproar_stacks(me) >= 1 and dist <= (1320 + aoe_b) then
						local ok_up, up = H.can_cast_action(me, "uproar", true)
						if ok_up and up then
							local t_wave = (dist / 500.0) + ping
							local pred = H.predict_enemy_pos(h, t_wave, now) or tr.pos
							if pred and H.dist2d(mp, pred) <= (1360 + aoe_b) and H.magic_damage_to(me, h, 85) >= (hp + regen * t_wave + 10) then
								local sent, sent_ent = H.cast_order(me, "uproar", nil, nil, true)
								if sent then H.mark_auto_order_tick(); H.begin_pending_cast(me, "uproar", sent_ent, h, mp, now); return true end
							end
						end
					elseif mname == K.SPELLS.pulverize.menu and not tr.linken and not tr.lotus and not H.ult_blocked_by_trample(me) then
						local ok_ult, ult = H.can_cast_action(me, "pulverize", false)
						if ok_ult and ult and dist <= H.spell_cast_range(me, ult, K.SPELLS.pulverize, "pulverize") + 40 then
							local raw_p = Ability.GetLevelSpecialValueFor(ult, "damage") or 0
							if raw_p <= 0 then
								local lv = math.max(1, Ability.GetLevel(ult) or 1)
								raw_p = 25 + 75 * lv
							end
							if H.magic_damage_to(me, h, raw_p) >= (hp + regen * (0.25 + ping) + 10) then
								local sent, sent_ent = H.cast_order(me, "pulverize", h, tr.pos, true)
								if sent then H.mark_auto_order_tick(); H.begin_pending_cast(me, "pulverize", sent_ent, h, tr.pos, now); return true end
							end
						end
					elseif mname == K.ITEMS.shiva.menu then
						local ok, sh = H.can_cast_action(me, "shiva", true)
						if ok and sh and dist <= 780 then
							local raw = Ability.GetLevelSpecialValueFor(sh, "blast_damage") or 225
							if raw <= 0 then raw = 225 end
							local t_blast = (dist / 350.0) + ping
							if H.magic_damage_to(me, h, raw) >= (hp + regen * t_blast + 8) then
								local sent, sent_ent = H.cast_order(me, "shiva", nil, nil, true)
								if sent then H.mark_auto_order_tick(); H.begin_pending_cast(me, "shiva", sent_ent, h, mp, now); return true end
							end
						end
					elseif mname == K.ITEMS.harpoon.menu and not tr.linken and not tr.lotus then
						local ok, hp_it = H.can_cast_action(me, "harpoon", false)
						if ok and hp_it and dist <= H.spell_cast_range(me, hp_it, K.ITEMS.harpoon, "harpoon") then
							local atk = (NPC.GetTrueDamage and NPC.GetTrueDamage(me)) or (NPC.GetMinDamage and NPC.GetMinDamage(me)) or 70
							local est_hp_dmg = H.phys_damage_to(me, h, 50 + atk * 0.85, false)
							if est_hp_dmg >= (hp + regen * 0.5 + 8) then
								local sent, sent_ent = H.cast_order(me, "harpoon", h, tr.pos, true)
								if sent then H.mark_auto_order_tick(); H.begin_pending_cast(me, "harpoon", sent_ent, h, tr.pos, now); return true end
							end
						end
					elseif mname == K.SPELLS.onslaught.menu then
						local ok, q = H.can_cast_action(me, "onslaught", false)
						if ok and q and dist <= 1350 then
							local spd, max_ct, _, max_d, base_p, _, kb_dmg = H.get_onslaught_stats(me, q)
							local est_frac = H.clamp(math.max(base_p, dist / math.max(1, max_d)), base_p, 1.0)
							local need_t = math.max(0.20, (dist / math.max(1, max_d)) * max_ct)
							local lead_t = need_t * 0.6 + (dist / math.max(1, spd)) * 0.5 + ping
							if need_t <= 1.25 and H.phys_damage_to(me, h, kb_dmg * est_frac, true) >= (hp + regen * lead_t + 12) then
								local pred = H.predict_enemy_pos(h, lead_t, now) or tr.pos
								local sent, sent_ent, used_pos = H.cast_order(me, "onslaught", nil, pred, true)
								if sent then
									state.onslaught_auto_target = h
									state.onslaught_auto_until = now + 2.5
									H.mark_auto_order_tick()
									H.begin_pending_cast(me, "onslaught", sent_ent, h, used_pos, now)
									return true
								end
							end
						end
					end
				end
			end
		end
	end
	return false
end

-- ============================================================================
-- Rendering, World Visuals & Inventory On/Off Badges
-- ============================================================================
function H.check_builtin_conflict()
	local clk = os and type(os.clock) == "function" and os.clock() or 0
	if state.builtin_pb_checked_at and (clk - state.builtin_pb_checked_at) < 0.25 and (clk >= state.builtin_pb_checked_at) then
		return state.builtin_pb_conflict == true
	end
	state.builtin_pb_checked_at = clk
	if not ui.enable or not ui.enable:Get() then
		state.builtin_pb_conflict = false
		return false
	end
	if (not state.builtin_pb_widget) and Menu and type(Menu.Find) == "function" then
		state.builtin_pb_widget = Menu.Find("Heroes", "Hero List", "Primal Beast", "Main Settings", "Hero Settings", "Enable")
			or Menu.Find("Heroes", "Hero List", "Primal Beast", "Main Settings", "Main", "Enable")
	end
	local active = false
	local w = state.builtin_pb_widget
	if w and type(w.Get) == "function" and (type(w.IsValid) ~= "function" or w:IsValid()) then
		local val = w:Get()
		if val == true then
			active = true
		end
	end
	state.builtin_pb_conflict = active
	return active
end

function R.draw_builtin_warning(scr)
	if state.builtin_pb_conflict ~= true then return end
	local f = R.font_b or R.font_n
	if not f then return end

	local main_txt = L("pbp_builtin_warn_title")
	local sub_txt = L("pbp_builtin_warn_sub")
	local path_txt = L("pbp_builtin_warn_path")

	local fs1 = math.max(36, math.min(64, math.floor(scr.y * 0.052)))
	local fs2 = math.max(19, math.min(30, math.floor(scr.y * 0.023)))
	local fs3 = math.max(16, math.min(24, math.floor(scr.y * 0.018)))

	local s1 = Render.TextSize(f, fs1, main_txt)
	local s2 = Render.TextSize(f, fs2, sub_txt)
	local s3 = Render.TextSize(f, fs3, path_txt)

	local max_tw = math.max(s1.x, s2.x, s3.x)
	local box_w = math.max(math.floor(scr.x * 0.50), max_tw + 84)
	box_w = math.min(box_w, math.floor(scr.x * 0.90))
	local total_th = s1.y + s2.y + s3.y + 22
	local box_h = math.max(math.floor(scr.y * 0.24), total_th + 56)

	local bx = math.floor((scr.x - box_w) * 0.5)
	local by = math.floor((scr.y - box_h) * 0.42)

	Render.FilledRect(Vec2(bx, by), Vec2(bx + box_w, by + box_h), Color(26, 6, 8, 232), 14)
	Render.Rect(Vec2(bx, by), Vec2(bx + box_w, by + box_h), Color(255, 48, 48, 250), 14, Enum.DrawFlags.None, 3.0)
	Render.Rect(Vec2(bx + 4, by + 4), Vec2(bx + box_w - 4, by + box_h - 4), Color(255, 90, 90, 95), 11, Enum.DrawFlags.None, 1.0)

	local y1 = by + math.floor((box_h - total_th) * 0.5)
	local x1 = math.floor((scr.x - s1.x) * 0.5)
	Render.Text(f, fs1, main_txt, Vec2(x1 + 3, y1 + 3), Color(0, 0, 0, 230))
	Render.Text(f, fs1, main_txt, Vec2(x1, y1), Color(255, 52, 52, 255))

	local y2 = y1 + s1.y + 12
	local x2 = math.floor((scr.x - s2.x) * 0.5)
	Render.Text(f, fs2, sub_txt, Vec2(x2 + 2, y2 + 2), Color(0, 0, 0, 210))
	Render.Text(f, fs2, sub_txt, Vec2(x2, y2), Color(255, 215, 215, 250))

	local y3 = y2 + s2.y + 10
	local x3 = math.floor((scr.x - s3.x) * 0.5)
	Render.Text(f, fs3, path_txt, Vec2(x3 + 1, y3 + 1), Color(0, 0, 0, 200))
	Render.Text(f, fs3, path_txt, Vec2(x3, y3), Color(255, 165, 165, 240))
end

function R.ensure_fonts()
	if R.fonts_loaded then return end
	R.font_n = Render.LoadFont("Inter", Enum.FontCreate.FONTFLAG_ANTIALIAS, Enum.FontWeight.NORMAL)
	R.font_b = Render.LoadFont("Inter", Enum.FontCreate.FONTFLAG_ANTIALIAS, Enum.FontWeight.BOLD)
	R.font_panel = Render.LoadFont("MuseoSansEx", Enum.FontCreate.FONTFLAG_ANTIALIAS, 500)
	if not R.font_n or R.font_n == 0 then R.font_n = R.font_b end
	if not R.font_panel or R.font_panel == 0 then R.font_panel = R.font_b end
	R.font_icon = Render.LoadFont("FontAwesome", Enum.FontCreate.FONTFLAG_ANTIALIAS, Enum.FontWeight.NORMAL)
	if not R.font_icon or R.font_icon == 0 then R.font_icon = R.font_b end
	if Render.LoadImage then
		R.hero_img = Render.LoadImage(K.HERO_ICON)
		R.onslaught_img = Render.LoadImage(K.SPELLS.onslaught.icon)
		R.trample_img = Render.LoadImage(K.SPELLS.trample.icon)
		R.uproar_img = Render.LoadImage(K.SPELLS.uproar.icon)
		R.pulverize_img = Render.LoadImage(K.SPELLS.pulverize.icon)
		R.rock_img = Render.LoadImage(K.SPELLS.rock_throw.icon)
	end
	R.fonts_loaded = true
end

function R.get_theme()
	local clk = os.clock()
	if not R.theme or clk >= R.theme_at then
		local s = (Menu and type(Menu.Style) == "function" and Menu.Style()) or {}
		R.theme = {
			bg = s.main_background or Color(15, 18, 26, 232),
			card = s.group_background or Color(22, 26, 36, 218),
			btn_bg = s.button_background or Color(34, 40, 56, 220),
			outline = s.outline or Color(255, 255, 255, 36),
			primary = s.primary or Color(255, 128, 72, 255),
			text = s.active_widgets_text or Color(242, 246, 252, 255),
			subtext = s.primary_widgets_text or Color(168, 178, 196, 230),
			active = s.indication_active or Color(98, 228, 148, 240),
		}
		R.theme_at = clk + 0.25
	end
	return R.theme
end

function R.is_my_hero_hud_active(me)
	local pl = Players.GetLocal()
	if not pl then return false end
	local sel = Player.GetSelectedUnits(pl)
	if type(sel) ~= "table" or #sel == 0 or not H.same_entity(sel[1], me) then return false end
	if Player.GetTeamPlayer then
		local tp = Player.GetTeamPlayer(pl, R.team_player_buf)
		if tp and tp.override_selection_entity and Entity.IsNPC(tp.override_selection_entity) and not H.same_entity(tp.override_selection_entity, me) then
			return false
		end
	end
	if R.lower_hud_panel and R.lower_hud_panel:IsValid() and not R.lower_hud_panel:IsVisible() then
		return false
	end
	return true
end

function R.refresh_inv_rects(scr, now)
	local ttl = (next(R.inv_rects) ~= nil) and 2.5 or 0.65
	if now >= R.inv_rects_at and (now - R.inv_rects_at) < ttl and R.inv_rects_w == scr.x then return end
	R.inv_rects_at = now
	R.inv_rects_w = scr.x
	R.inv_rects = {}
	R.inv_panels = {}
	if not Panorama then return end
	local hud = Panorama.GetPanelByPath({ "DotaHud", "Hud", "HUDElements", "lower_hud" })
	R.lower_hud_panel = hud
	for slot = 0, 5 do
		local name = "inventory_slot_" .. slot
		local p = (hud and hud:FindChildTraverse(name)) or Panorama.GetPanelByName(name, false)
		if p and p:IsValid() and p:IsVisible() then
			local b = p:GetBounds()
			if b and b.w and b.w > 12 and b.h > 12 and b.x >= 0 and b.x < scr.x and b.y >= 0 and b.y < scr.y then
				R.inv_rects[slot] = { x = b.x, y = b.y, w = b.w, h = b.h }
				R.inv_panels[slot] = p
			end
		end
	end
end

function R.draw_inventory_badges(me, scr, now)
	R.badge_hits = {}
	if not ui.inv_item_badges:Get() or Menu.Opened() then return end
	if not R.is_my_hero_hud_active(me) then return end
	R.refresh_inv_rects(scr, now)

	if R.inv_badge_cache_at < 0 or (now - R.inv_badge_cache_at) >= 0.08 or now < R.inv_badge_cache_at then
		R.inv_badge_cache_at = now
		local nc = {}
		for slot = 0, 5 do
			local it = NPC.GetItemByIndex(me, slot)
			if it then
				local iname = Ability.GetName(it) or ""
				local info = K.HUD_ITEM_MAP[iname]
				if not info and iname ~= "" then
					local low = iname:lower()
					if low:find("caduceus", 1, true) then
						info = { id = "caduceus", def = K.ITEMS.caduceus, kind = "off" }
						K.HUD_ITEM_MAP[iname] = info
					end
				end
				if info then
					nc[slot] = { info = info, on = H.is_hud_item_enabled(info.id, info.kind) }
				end
			end
		end
		R.inv_badge_cache = nc
	end
	if next(R.inv_badge_cache) == nil then return end

	local th = R.get_theme()
	local accent = th.primary
	local fsz = math.max(10, math.floor(scr.y / 96))
	local on_lbl = L("pbp_badge_on")
	local off_lbl = L("pbp_badge_off")
	local on_sz = R.text_size(R.font_panel, fsz, on_lbl)
	local off_sz = R.text_size(R.font_panel, fsz, off_lbl)
	local bw = math.max(28, math.floor(math.max(on_sz.x, off_sz.x) + 8))
	local bh = math.max(14, math.floor(math.max(on_sz.y, off_sz.y) + 3))

	local ctrl_req = ui.inv_ctrl_toggle:Get()
	local ctrl_down = ctrl_req and H.is_ctrl_down()
	local alt_down = (not ctrl_req) and ui.inv_hotkey_toggle:Get() and Input.IsKeyDown(Enum.ButtonCode.KEY_LALT, true)

	for slot = 0, 5 do
		local b = R.inv_rects[slot]
		local entry = R.inv_badge_cache[slot]
		local sp = R.inv_panels[slot]
		local sp_vis = (not sp) or (not sp:IsValid()) or sp:IsVisible()
		if b and entry and sp_vis then
			local info = entry.info
			local on = entry.on
			local lbl = on and on_lbl or off_lbl
			local bx = math.floor(b.x + b.w - bw - 1)
			local by = math.floor(b.y + 1)
			local hov = ctrl_req and (ctrl_down and Input.IsCursorInRect(b.x, b.y, b.w, b.h))
				or ((not ctrl_req) and Input.IsCursorInRect(bx - 2, by - 2, bw + 4, bh + 4))

			Render.FilledRect(Vec2(bx, by), Vec2(bx + bw, by + bh), Color(th.bg.r, th.bg.g, th.bg.b, 235), 3, Enum.DrawFlags.RoundCornersAll)
			if on then
				Render.FilledRect(Vec2(bx, by), Vec2(bx + bw, by + bh), Color(accent.r, accent.g, accent.b, 42), 3, Enum.DrawFlags.RoundCornersAll)
			end
			local bcol = hov and accent or (on and Color(accent.r, accent.g, accent.b, 145) or th.outline)
			Render.Rect(Vec2(bx, by), Vec2(bx + bw, by + bh), bcol, 3, Enum.DrawFlags.RoundCornersAll, 1.0)

			local lsz = on and on_sz or off_sz
			local tc = on and accent or th.subtext
			Render.Text(R.font_panel, fsz, lbl, Vec2(bx + (bw - lsz.x) * 0.5, by + (bh - lsz.y) * 0.5), tc)

			if ctrl_req then
				if ctrl_down then
					R.badge_hits[#R.badge_hits + 1] = { x = b.x, y = b.y, w = b.w, h = b.h, id = info.id, kind = info.kind }
				end
			elseif alt_down then
				R.badge_hits[#R.badge_hits + 1] = { x = b.x, y = b.y, w = b.w, h = b.h, id = info.id, kind = info.kind }
			else
				R.badge_hits[#R.badge_hits + 1] = { x = bx - 2, y = by - 2, w = bw + 4, h = bh + 4, id = info.id, kind = info.kind }
			end
		end
	end
end

function R.refresh_minimap_rect(scr, now)
	if R.minimap_rect and R.minimap_rect_w == scr.x and now >= R.minimap_rect_at and (now - R.minimap_rect_at) < 3.0 then
		return R.minimap_rect
	end
	R.minimap_rect_at = now
	R.minimap_rect_w = scr.x
	local rect = nil
	if Panorama then
		local p = Panorama.GetPanelByPath({ "DotaHud", "Hud", "HUDElements", "minimap_container" })
			or Panorama.GetPanelByName("minimap_container", false)
		if p and p:IsValid() and p:IsVisible() then
			local b = p:GetBounds()
			if b and b.w and b.w > 60 and b.h and b.h > 60 then
				rect = { x0 = b.x - 4, y0 = b.y - 4, x1 = b.x + b.w + 4, y1 = b.y + b.h + 4 }
			end
		end
	end
	if not rect then
		local mw = math.floor(scr.y * 0.27)
		rect = { x0 = 0, y0 = scr.y - mw, x1 = mw, y1 = scr.y }
	end
	R.minimap_rect = rect
	return rect
end

function R.is_in_minimap(sp, scr, now)
	if not sp or not scr then return false end
	if sp.x < -8 or sp.x > (scr.x + 8) or sp.y < -8 or sp.y > (scr.y + 8) then return true end
	local mr = R.refresh_minimap_rect(scr, now or H.now())
	return mr ~= nil and sp.x >= mr.x0 and sp.x <= mr.x1 and sp.y >= mr.y0 and sp.y <= mr.y1
end

function R.text_size(font, size, text)
	local key = tostring(font) .. ":" .. tostring(size) .. ":" .. tostring(text)
	local cached = R.text_sz_cache[key]
	if cached then return cached end
	if R.text_sz_count >= 256 then
		R.text_sz_cache = {}
		R.text_sz_count = 0
	end
	local sz = Render.TextSize(font, size, text)
	R.text_sz_cache[key] = sz
	R.text_sz_count = R.text_sz_count + 1
	return sz
end

function R.get_ring_lut(segments)
	local lut = R.ring_lut[segments]
	if lut then return lut end
	lut = {}
	local step = (math.pi * 2) / segments
	for i = 0, segments do
		local a = i * step
		lut[i] = { c = math.cos(a), s = math.sin(a) }
	end
	R.ring_lut[segments] = lut
	return lut
end

function R.draw_world_ring(center, radius, color, thickness, segments, z_off, scr, now)
	if not center then return end
	segments = segments or 32
	z_off = z_off or 10
	local z = center.z + z_off
	if scr then
		local csp, cvis = Render.WorldToScreen(Vector(center.x, center.y, z))
		if (not cvis) and csp and (csp.x < -scr.x * 0.65 or csp.x > scr.x * 1.65 or csp.y < -scr.y * 0.65 or csp.y > scr.y * 1.65) then
			return
		end
	end
	local mr = scr and R.refresh_minimap_rect(scr, now or H.now()) or nil
	local sx_max = scr and (scr.x + 8) or 1e9
	local sy_max = scr and (scr.y + 8) or 1e9
	local lut = R.get_ring_lut(segments)
	local run = {}
	local n_run = 0
	local function flush()
		if n_run >= 2 then Render.PolyLine(run, color, thickness or 2.0) end
		if n_run > 0 then run = {}; n_run = 0 end
	end
	local cx, cy = center.x, center.y
	for i = 0, segments do
		local pt = lut[i]
		local sp, vis = Render.WorldToScreen(Vector(cx + pt.c * radius, cy + pt.s * radius, z))
		if vis and sp.x >= -8 and sp.x <= sx_max and sp.y >= -8 and sp.y <= sy_max
			and not (mr and sp.x >= mr.x0 and sp.x <= mr.x1 and sp.y >= mr.y0 and sp.y <= mr.y1) then
			n_run = n_run + 1
			run[n_run] = sp
		else
			flush()
		end
	end
	flush()
end

function R.draw_world_pill(cx, cy, text, accent, icon_img, sub_text, sub_col)
	local th = R.get_theme()
	local fsz = 12
	local tsz = R.text_size(R.font_panel, fsz, text)
	local ssz = sub_text and R.text_size(R.font_panel, 11, sub_text) or nil
	local icon_w = icon_img and 16 or 0
	local pad_x = 8
	local gap = icon_img and 6 or 0
	local sub_gap = ssz and 7 or 0
	local pw = math.floor(pad_x * 2 + icon_w + gap + tsz.x + (ssz and (sub_gap + ssz.x) or 0))
	local ph = 22
	local bx = math.floor(cx - pw * 0.5)
	local by = math.floor(cy - ph * 0.5)

	Render.FilledRect(Vec2(bx - 1, by + 2), Vec2(bx + pw + 1, by + ph + 2), Color(0, 0, 0, 115), 6, Enum.DrawFlags.RoundCornersAll)
	Render.FilledRect(Vec2(bx, by), Vec2(bx + pw, by + ph), Color(th.bg.r, th.bg.g, th.bg.b, 228), 6, Enum.DrawFlags.RoundCornersAll)
	Render.Rect(Vec2(bx, by), Vec2(bx + pw, by + ph), Color(accent.r, accent.g, accent.b, 175), 6, Enum.DrawFlags.RoundCornersAll, 1.1)

	local x = bx + pad_x
	if icon_img then
		Render.Image(icon_img, Vec2(x, by + 3), Vec2(16, 16), Color(255, 255, 255, 255), 3, Enum.DrawFlags.RoundCornersAll, Vec2(0, 0), Vec2(1, 1), 0)
		x = x + icon_w + gap
	end
	Render.Text(R.font_panel, fsz, text, Vec2(x, by + (ph - tsz.y) * 0.5), Color(245, 248, 255, 250))
	if ssz then
		x = x + tsz.x + sub_gap
		local sc = sub_col or accent
		Render.Text(R.font_panel, 11, sub_text, Vec2(x, by + (ph - ssz.y) * 0.5), sc)
	end
end

function R.draw_world_visuals(me, scr, now)
	local mp = Entity.GetAbsOrigin(me)
	if not mp then return end

	if ui.vis_enable and ui.vis_enable:Get() then
		-- 1. Trample Effective Radius + Step-Proc Pill
		if ui.vis_trample_ring:Get() and H.is_trampling(me) then
			local tr_r = H.get_trample_radius(me)
			local rem = H.trample_remaining(me, now)
			local t_col = Color(255, 134, 64, 225)
			R.draw_world_ring(mp, tr_r + 5, Color(t_col.r, t_col.g, t_col.b, 55), 4.5, 32, 8, scr, now)
			R.draw_world_ring(mp, tr_r, t_col, 2.2, 32, 10, scr, now)
			local m_sp, m_vis = Render.WorldToScreen(Vector(mp.x, mp.y, mp.z + 185))
			if m_vis and not R.is_in_minimap(m_sp, scr, now) then
				local sub = string.format("%.1fs | x%d", rem, state.trample_steps_est or 0)
				R.draw_world_pill(m_sp.x, m_sp.y, L("pbp_hud_trample"), t_col, R.trample_img, sub, Color(255, 215, 140, 245))
			end
		end

		-- 2. Onslaught Aim Line, Reach Ring & Charge %
		local ons_phase = H.get_onslaught_phase(me)
		if ui.vis_onslaught_line:Get() and ons_phase ~= nil then
			local elapsed, frac, _, _, _, _, reach, kb_r = H.get_onslaught_reach(me, now)
			local fwd = H.get_forward(me) or Vector(1, 0, 0)
			local end_w = Vector(mp.x + fwd.x * reach, mp.y + fwd.y * reach, mp.z + 16)
			local s1, v1 = Render.WorldToScreen(Vector(mp.x, mp.y, mp.z + 18))
			local s2, v2 = Render.WorldToScreen(end_w)
			local o_col = Color(255, 185, 78, 240)
			if v1 and v2 and not R.is_in_minimap(s1, scr, now) and not R.is_in_minimap(s2, scr, now) then
				Render.Line(s1, s2, Color(o_col.r, o_col.g, o_col.b, 65), 8.0)
				Render.Line(s1, s2, o_col, 2.5)
			end
			R.draw_world_ring(end_w, kb_r, Color(o_col.r, o_col.g, o_col.b, 195), 2.0, 24, 10, scr, now)
			if v1 and not R.is_in_minimap(s1, scr, now) then
				local pct = math.floor(frac * 100 + 0.5)
				R.draw_world_pill(s1.x, s1.y + 42, L("pbp_hud_onslaught"), o_col, R.onslaught_img, string.format("%d%% (%.0fu)", pct, reach), Color(132, 245, 168, 245))
			end
		end

		-- 3. Uproar Stacks & Scepter Wave Ring
		if ui.vis_uproar_hud:Get() then
			local stacks = H.get_uproar_stacks(me)
			local scep = H.has_scepter(me)
			if stacks > 0 and scep and stacks >= (ui.uproar_min_stacks:Get() or 5) then
				R.draw_world_ring(mp, 1350 + H.get_aoe_bonus(me), Color(255, 92, 92, 70), 1.4, 36, 8, scr, now)
			end
		end

		-- 4. Shard Rock Throw Range (min 550 / max 1800) when target previewed
		if ui.vis_rock_range:Get() and H.has_shard(me) then
			local ok_rt, rt = H.can_cast_action(me, "rock_throw", false)
			local vis_tgt = state.locked_target or state.preview_target
			if ok_rt and rt and vis_tgt then
				local min_r, max_r, imp_r = H.get_rock_stats(me, rt)
				local tr = state.enemies[vis_tgt]
				if tr and tr.alive and not tr.dormant and tr.pos then
					local d = H.dist2d(mp, tr.pos)
					if d <= max_r + 150 then
						local rcol = (d >= min_r and d <= max_r) and Color(110, 235, 165, 180) or Color(255, 110, 110, 150)
						R.draw_world_ring(tr.pos, imp_r, rcol, 1.8, 24, 10, scr, now)
					end
				end
			end
		end

		-- 5. Killable Indicator
		if ui.vis_killable:Get() then
			if now >= (state.killable_cache_at or 0) or now < (state.killable_cache_at or 0) - 1.0 then
				state.killable_cache_at = now + 0.14
				local kc = {}
				for h, tr in pairs(state.enemies) do
					if tr.alive and not tr.dormant and tr.pos and H.is_real_enemy_hero(h)
						and H.dist2d(mp, tr.pos) <= 1850 and H.can_burst_kill_now(me, h, tr) then
						kc[h] = true
					end
				end
				state.killable_cache = kc
			end
			local kill_col = Color(255, 86, 108, 245)
			local k_lbl = L("pbp_hud_killable")
			for h in pairs(state.killable_cache or {}) do
				local tr = state.enemies[h]
				if tr and tr.alive and not tr.dormant and tr.pos then
					local k_sp, k_vis = Render.WorldToScreen(Vector(tr.pos.x, tr.pos.y, tr.pos.z + 195))
					if k_vis and not R.is_in_minimap(k_sp, scr, now) then
						R.draw_world_pill(k_sp.x, k_sp.y, k_lbl, kill_col, nil, nil, nil)
					end
				end
			end
		end

		-- 6. Compact Primal Beast Status HUD Pill (Uproar Stacks / Pulverize Lock)
		if ui.vis_status_hud:Get() and not H.is_trampling(me) and ons_phase == nil then
			local stacks = H.get_uproar_stacks(me)
			if H.is_pulverizing(me) then
				local p_sp, p_vis = Render.WorldToScreen(Vector(mp.x, mp.y, mp.z + 175))
				if p_vis and not R.is_in_minimap(p_sp, scr, now) then
					R.draw_world_pill(p_sp.x, p_sp.y, L("pbp_hud_pulverize"), Color(255, 92, 92, 245), R.pulverize_img, "LOCKED", Color(255, 210, 120, 245))
				end
			elseif stacks > 0 then
				local u_sp, u_vis = Render.WorldToScreen(Vector(mp.x, mp.y, mp.z + 165))
				if u_vis and not R.is_in_minimap(u_sp, scr, now) then
					local ready = stacks >= (ui.uproar_min_stacks:Get() or 5)
					local ucol = ready and Color(255, 118, 72, 245) or Color(200, 210, 230, 225)
					local tag = string.format("%d/6%s", stacks, H.has_scepter(me) and " [SCEP]" or "")
					R.draw_world_pill(u_sp.x, u_sp.y, L("pbp_hud_uproar"), ucol, R.uproar_img, tag, ucol)
				end
			end
		end
	end

	-- 7. Target Circle & Tracer
	if ui.target_indicator:Get() or ui.target_tracer:Get() then
		local vis_tgt = state.locked_target or state.preview_target
		if vis_tgt then
			local tr = state.enemies[vis_tgt]
			if tr and tr.alive and not tr.dormant and tr.pos then
				local col = ui.target_ind_color:Get() or Color(255, 118, 82, 225)
				local alpha = math.floor(255 * ((ui.target_ind_alpha:Get() or 100) / 100.0))
				local c = Color(col.r, col.g, col.b, alpha)
				local locked = (state.locked_target == vis_tgt)
				if ui.target_indicator:Get() then
					local world_r = math.max(55, (ui.target_ind_size:Get() or 22) * 3.4)
					R.draw_world_ring(tr.pos, world_r + 5, Color(c.r, c.g, c.b, math.floor(alpha * 0.28)), 4.0, 22, 8, scr, now)
					R.draw_world_ring(tr.pos, world_r, c, locked and 2.4 or 1.8, 22, 10, scr, now)
				end
				if ui.target_tracer:Get() then
					local tsp, tvis = Render.WorldToScreen(Vector(tr.pos.x, tr.pos.y, tr.pos.z + 16))
					local msp, mvis = Render.WorldToScreen(Vector(mp.x, mp.y, mp.z + 16))
					if mvis and tvis and not R.is_in_minimap(tsp, scr, now) and not R.is_in_minimap(msp, scr, now) then
						Render.Line(msp, tsp, Color(c.r, c.g, c.b, math.floor(alpha * 0.25)), 4.0)
						Render.Line(msp, tsp, Color(c.r, c.g, c.b, math.floor(alpha * 0.78)), 1.6)
					end
				end
			end
		end
	end
end

function R.draw_onslaught_cancel_btn(me, scr, now)
	R.onslaught_cancel_hit = nil
	if not (ui.combo_onslaught_cancel_btn and ui.combo_onslaught_cancel_btn:Get()) then return end
	local ons_active = (H.get_onslaught_phase(me) ~= nil)
	if not ons_active then
		local rel_ent = H.get_action_entity(me, "release")
		if rel_ent and not Ability.IsHidden(rel_ent) then
			ons_active = true
		end
	end
	if not ons_active then return end

	R.refresh_inv_rects(scr, now)
	local min_x, max_x, min_y = math.huge, -math.huge, math.huge
	local has_inv = false
	for slot = 0, 5 do
		local b = R.inv_rects[slot]
		if b and b.x and b.y and b.w and b.h then
			has_inv = true
			if b.x < min_x then min_x = b.x end
			if (b.x + b.w) > max_x then max_x = b.x + b.w end
			if b.y < min_y then min_y = b.y end
		end
	end

	local sc = H.clamp(scr.y / 1080.0, 0.5, 2.5)
	local rx, cy
	if has_inv then
		rx = math.floor(min_x + 122 * sc)
		cy = math.floor(min_y - 175 * sc)
	else
		rx = math.floor(scr.x * 0.673)
		cy = math.floor(scr.y * 0.708)
	end
	local btn_r = math.max(24, math.floor(32 * sc))
	local hit_r = btn_r + 5
	rx = math.floor(H.clamp(rx, btn_r + 12, scr.x - btn_r - 12))
	cy = math.floor(H.clamp(cy, btn_r + 12, scr.y - btn_r - 12))

	local mx, my = Input.GetCursorPos()
	local hov = ((mx - rx) * (mx - rx) + (my - cy) * (my - cy)) <= (hit_r * hit_r)

	-- Clickable Cancel (Stop) button positioned right beside the cast-queue ring
	Render.FilledCircle(Vec2(rx, cy), btn_r, Color(14, 16, 20, 245), 0, 1.0, 36)
	Render.FilledCircle(Vec2(rx, cy), math.floor(btn_r * 0.78), hov and Color(172, 78, 74, 245) or Color(108, 68, 68, 240), 0, 1.0, 32)
	Render.Circle(Vec2(rx, cy), btn_r - 0.5, hov and Color(255, 130, 92, 255) or Color(220, 224, 232, 245), 3.2, 0, 1.0, false, 36)
	local x_off = math.floor(btn_r * 0.36)
	local xcol = hov and Color(255, 255, 255, 255) or Color(214, 218, 226, 245)
	Render.Line(Vec2(rx - x_off, cy - x_off), Vec2(rx + x_off, cy + x_off), xcol, 3.6)
	Render.Line(Vec2(rx + x_off, cy - x_off), Vec2(rx - x_off, cy + x_off), xcol, 3.6)

	R.onslaught_cancel_hit = { cx = rx, cy = cy, r = hit_r }
end

-- ============================================================================
-- State Reset
-- ============================================================================
function H.reset_state()
	state.enemies = {}
	state.locked_target = nil
	state.preview_target = nil
	state.was_in_combo = false
	state.was_in_escape = false
	state.last_game_time = nil
	state.cached_extra_units = {}
	state.cached_extra_at = 0
	state.pending_cast = nil
	state.pending_linken = nil
	state.item_cast_cd = {}
	state.last_manual_t = 0
	state.last_auto_tick = -1
	state.last_move_at = 0
	state.last_move_pos = nil
	state.last_attack_at = 0
	state.last_atk_launch_at = 0
	state.last_atk_target = nil
	state.last_unit_order_at = 0
	state.last_self_item_at = 0
	state.last_neutral_save_at = 0
	state.last_wand_at = 0
	state.grenade_target_cd = {}
	state.hex_flight = nil
	state.eul_flight = nil
	state.atos_flight = nil
	state.onslaught_windup_at = 0
	state.onslaught_charge_at = 0
	state.onslaught_last_steer_at = 0
	state.onslaught_last_steer_pos = nil
	state.onslaught_last_release_at = 0
	state.onslaught_release_try_at = 0
	state.onslaught_manual_cancel_until = 0
	H.clear_onslaught_cliff_state()
	R.onslaught_cancel_hit = nil
	state.last_bind_hero_ok = nil
	state.combo_ult_channel = false
	state.combo_ult_chan_at = 0
	state.combo_ult_ended_at = 0
	state.combo_ult_q_pending = false
	state.combo_ult_q_queued = false
	state.combo_ult_q_active = false
	state.combo_ult_q_until = 0
	state.combo_ult_q_target = nil
	state.combo_post_ult_trample = false
	state.combo_force_q_opener = false
	state.onslaught_aim_pos = nil
	state.onslaught_pred_pos = nil
	state.onslaught_auto_target = nil
	state.onslaught_auto_pos = nil
	state.onslaught_auto_until = 0
	state.fog_tp_starts = {}
	R.badge_hits = {}
	state.trample_sign = 1
	state.trample_flip_at = 0
	state.trample_orbit_ang = 0
	state.trample_last_wp = nil
	state.trample_last_move_at = 0
	state.trample_steps_est = 0
	state.trample_last_pos = nil
	state.trample_started_at = 0
	state.trample_cast_at = 0
	state.trample_phase_at = 0
	state.trample_ww_at = 0
	state.uproar_last_cast_at = 0
	state.self_hp_hist = {}
	state.last_soul_ring_at = -99
	state.soul_ring_rebased_at = -99
	state.enemy_atk_on_me = {}
	state.pullback_active = false
	state.pullback_last_move_at = 0
	state.pullback_manual_until = 0
	state.pulverize_started_at = 0
	state.pulverize_ended_at = 0
	state.rock_throw_last_at = 0
	state.escape_blinked_at = 0
	state.escape_invis_at = 0
	state.killable_cache = {}
	state.killable_cache_at = 0
	state.fountain_cache = nil
	state.dbg_cd = {}
	R.inv_badge_cache_at = -1
end

-- ============================================================================
-- GitHub Auto-Updater (ro33-it/Primal_Beast) & In-Game Update Card
-- ============================================================================
function H.upd_parse_ver(s)
	local t = tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")
	local a, b, c = t:match("^v?(%d+)%.(%d+)%.(%d+)$")
	if not a then return nil end
	return { tonumber(a), tonumber(b), tonumber(c) }
end

function H.upd_ver_cmp(va, vb)
	if not va or not vb then return nil end
	for i = 1, 3 do
		if va[i] < vb[i] then return -1 end
		if va[i] > vb[i] then return 1 end
	end
	return 0
end

function H.upd_read_file(path)
	if not path or not io or type(io.open) ~= "function" then return nil end
	local f = io.open(path, "rb")
	if not f then return nil end
	local data = f:read("*a")
	f:close()
	return data
end

function H.upd_write_file(path, content)
	if not path or type(content) ~= "string" or not io or type(io.open) ~= "function" then
		return false
	end
	local orig = H.upd_read_file(path)
	local bak = path .. ".backup"
	local tmp = path .. ".tmp"
	local bak_ok = false
	if orig and #orig > 0 then
		local fb = io.open(bak, "wb")
		if fb then
			local ok_bw = fb:write(orig)
			local ok_bf = fb:flush()
			local ok_bc = fb:close()
			if ok_bw and ok_bf ~= false and ok_bc ~= false and H.upd_read_file(bak) == orig then
				bak_ok = true
			end
		end
	end
	local has_rm = os and type(os.remove) == "function"
	local has_rn = os and type(os.rename) == "function"
	local ft = io.open(tmp, "wb")
	if ft then
		local ok_tw = ft:write(content)
		local ok_tf = ft:flush()
		local ok_tc = ft:close()
		local verify = H.upd_read_file(tmp)
		if ok_tw and ok_tf ~= false and ok_tc ~= false and verify == content then
			if has_rm and has_rn then
				local ok_ren = os.rename(tmp, path)
				if not ok_ren then
					os.remove(path)
					ok_ren = os.rename(tmp, path)
				end
				if ok_ren and H.upd_read_file(path) == content then
					return true
				end
			end
		end
		if has_rm then os.remove(tmp) end
	end
	local fw = io.open(path, "wb")
	if fw then
		local ok_fw = fw:write(content)
		local ok_ff = fw:flush()
		local ok_fc = fw:close()
		if ok_fw and ok_ff ~= false and ok_fc ~= false and H.upd_read_file(path) == content then
			return true
		end
	end
	if orig and #orig > 0 and H.upd_read_file(path) ~= orig then
		local restored = false
		if bak_ok and has_rn then
			restored = os.rename(bak, path) == true and H.upd_read_file(path) == orig
		end
		if not restored then
			local fr = io.open(path, "wb")
			if fr then
				fr:write(orig)
				fr:flush()
				fr:close()
			end
		end
	end
	return false
end

function H.upd_log(msg)
	if Log and type(Log.Write) == "function" then
		Log.Write("[Primal Beast Pro] " .. tostring(msg))
	end
end

function H.upd_validate_script(body, target_ver)
	if type(body) ~= "string" or #body < K.UPD_MIN_BYTES then
		H.upd_log("Update validate failed: size=" .. tostring(type(body) == "string" and #body or 0))
		return false
	end
	if body:sub(1, 3) == "\239\187\191" then body = body:sub(4) end
	if body:find("^%s*<") then
		H.upd_log("Update validate failed: HTML response")
		return false
	end
	if not body:find('HERO_NAME%s*=%s*"npc_dota_hero_primal_beast"') or not body:find('DB_KEY%s*=%s*"primal_beast_pro"') then
		H.upd_log("Update validate failed: invalid script identity")
		return false
	end
	local rv = body:match('^%s*VERSION%s*=%s*"([^"]+)"') or body:match('\r?\n%s*VERSION%s*=%s*"([^"]+)"')
	local rv_t = H.upd_parse_ver(rv)
	local tv_t = H.upd_parse_ver(target_ver)
	if not rv_t or not tv_t or H.upd_ver_cmp(rv_t, tv_t) < 0 then
		H.upd_log("Update validate failed: expected >= " .. tostring(target_ver) .. ", got " .. tostring(rv))
		return false
	end
	if not body:find("return%s+script%s*$") then
		H.upd_log("Update validate failed: missing 'return script' at EOF")
		return false
	end
	if type(load) == "function" and type(body) == "string" then
		local chunk, lerr = load(body, "primal_beast_upd", "t")
		if not chunk then
			H.upd_log("Update validate failed: Lua syntax error: " .. tostring(lerr))
			return false
		end
	end
	return true
end

function H.upd_kv_get(key, def)
	if type(db) == "userdata" or type(db) == "table" then
		local v = db[K.DB_KEY .. "_" .. key]
		if v ~= nil and v ~= "" then return v end
	end
	if Config and type(Config.ReadString) == "function" then
		local cv = Config.ReadString(K.DB_KEY, key, "")
		if cv ~= nil and cv ~= "" then return cv end
	end
	return def
end

function H.upd_kv_set(key, val)
	if type(db) == "userdata" or type(db) == "table" then
		if val == nil or val == "" then
			db[K.DB_KEY .. "_" .. key] = nil
		else
			db[K.DB_KEY .. "_" .. key] = val
		end
	end
	if Config and type(Config.WriteString) == "function" then
		Config.WriteString(K.DB_KEY, key, val == nil and "" or tostring(val))
	end
end

function H.upd_can_open(path)
	if not path or not io or type(io.open) ~= "function" then return false end
	local f = io.open(path, "rb")
	if not f then return false end
	f:close()
	return true
end

function H.upd_scripts_dir()
	local dir = ""
	if Engine and type(Engine.GetCheatDirectory) == "function" then
		dir = tostring(Engine.GetCheatDirectory() or ""):gsub("\\", "/"):gsub("/+$", "")
	end
	if dir ~= "" and (H.upd_can_open(dir .. "/scripts/" .. K.UPD_FILE) or H.upd_can_open(dir .. "/debug.log") or H.upd_can_open(dir .. "/gui.json")) then
		return dir .. "/scripts", dir
	end
	if H.upd_can_open("scripts/" .. K.UPD_FILE) or H.upd_can_open("debug.log") or H.upd_can_open("gui.json") then
		return "scripts", "."
	end
	if dir ~= "" then
		return dir .. "/scripts", dir
	end
	return nil, nil
end

function H.upd_is_browser_dup_name(fname)
	local low = tostring(fname or ""):lower()
	if low == "" or low == K.UPD_FILE:lower() then return false end
	if low:match("^primal_beast%s*%(%d+%)") then return true end
	if low:match("^primal_beast[_%-]%d+%.lua$") then return true end
	if low:match("^primal_beast%s*%-") then return true end
	return false
end

function H.upd_read_log_scripts(cheat_dir)
	local out = {}
	if not cheat_dir or not io or type(io.open) ~= "function" then return out end
	local log_path = (cheat_dir == "." or cheat_dir == "") and "debug.log" or (cheat_dir .. "/debug.log")
	local f = io.open(log_path, "rb")
	if not f then return out end
	local txt = nil
	if type(f.seek) == "function" then
		local sz = f:seek("end")
		if type(sz) == "number" then
			f:seek("set", math.max(0, sz - 65536))
			txt = f:read(65536)
		end
	end
	if not txt then txt = f:read("*a") end
	f:close()
	if type(txt) ~= "string" or #txt == 0 then return out end
	local last_pos, from = nil, 1
	while true do
		local p = txt:find("loaded userscripts:", from, true)
		if not p then break end
		last_pos = p + 19
		from = last_pos
	end
	if not last_pos then return out end
	local chunk = txt:sub(last_pos)
	local started = false
	for raw in chunk:gmatch("([^\r\n]*)[\r\n]?") do
		local line = raw:gsub("^%s+", ""):gsub("%s+$", "")
		if line == "" then
			if started then break end
		else
			local valid = line:find("%.lua$") and (not line:find('[/\\:%*%?"<>|]')) and (not line:find("..", 1, true))
			if not valid then
				if started then break end
			else
				started = true
				out[#out + 1] = line
			end
		end
	end
	return out
end

function H.upd_inspect_file(path, fname)
	if not path or not io or type(io.open) ~= "function" then return nil end
	local f = io.open(path, "rb")
	if not f then return nil end
	local sz, head_txt, tail_txt = nil, nil, nil
	if type(f.seek) == "function" then
		sz = f:seek("end")
		if type(sz) == "number" then
			if sz < K.UPD_MIN_BYTES then f:close(); return nil end
			f:seek("set", 0)
			head_txt = f:read(math.min(sz, 393216))
			f:seek("set", math.max(0, sz - 128))
			tail_txt = f:read(128)
		end
	end
	if not head_txt then
		head_txt = f:read("*a")
		tail_txt = head_txt and head_txt:sub(-128) or ""
		sz = head_txt and #head_txt or 0
	end
	f:close()
	if type(head_txt) ~= "string" or #head_txt < K.UPD_MIN_BYTES or type(tail_txt) ~= "string" then return nil end
	if not head_txt:find("pbp_group_combo", 1, true) then return nil end
	if not head_txt:find('HERO_NAME%s*=%s*"npc_dota_hero_primal_beast"') then return nil end
	if not head_txt:find('DB_KEY%s*=%s*"primal_beast_pro"') then return nil end
	if not tail_txt:find("return%s+script%s*$") then return nil end
	local ver = head_txt:match('\r?\n%s*VERSION%s*=%s*"(v?%d+%.%d+%.%d+)"') or head_txt:match('^%s*VERSION%s*=%s*"(v?%d+%.%d+%.%d+)"')
	local ver_t = H.upd_parse_ver(ver) or { 0, 0, 0 }
	return {
		name = fname,
		path = path,
		size = sz,
		ver = ver or "v0.0.0",
		ver_t = ver_t,
		is_canon = (fname:lower() == K.UPD_FILE:lower()),
	}
end

function H.upd_scan_files(include_log)
	local sdir, cdir = H.upd_scripts_dir()
	if not sdir then return {} end
	local cands, seen = {}, {}
	local function add_cand(nm)
		if type(nm) ~= "string" or nm == "" then return end
		local low = nm:lower()
		if not seen[low] then
			seen[low] = true
			cands[#cands + 1] = nm
		end
	end
	if include_log and cdir then
		local logged = H.upd_read_log_scripts(cdir)
		for i = 1, #logged do add_cand(logged[i]) end
	end
	add_cand(K.UPD_FILE)
	for i = 1, 25 do add_cand("primal_beast (" .. tostring(i) .. ").lua") end
	for i = 1, 15 do
		add_cand("primal_beast(" .. tostring(i) .. ").lua")
		add_cand("primal_beast_" .. tostring(i) .. ".lua")
		add_cand("primal_beast-" .. tostring(i) .. ".lua")
	end
	add_cand("primal_beast - Copy.lua")
	add_cand("primal_beast - копия.lua")
	local found = {}
	for i = 1, #cands do
		local nm = cands[i]
		local rec = H.upd_inspect_file(sdir .. "/" .. nm, nm)
		if rec then found[#found + 1] = rec end
	end
	return found
end

function H.upd_consolidate_files()
	local sdir = H.upd_scripts_dir()
	if not sdir then return 0, 0, false end
	local files = H.upd_scan_files(true)
	if #files <= 1 then return 0, 0, false end
	local best, canon, had_old = nil, nil, false
	for i = 1, #files do
		local f = files[i]
		if f.is_canon then canon = f end
		if H.upd_ver_cmp(f.ver_t, K.DUP_GUARD_MIN_VER) < 0 then had_old = true end
		if not best then
			best = f
		else
			local cmp = H.upd_ver_cmp(f.ver_t, best.ver_t)
			if cmp > 0 or (cmp == 0 and f.is_canon and not best.is_canon) then best = f end
		end
	end
	local my_ver_t = H.upd_parse_ver(K.VERSION)
	if not best or (my_ver_t and H.upd_ver_cmp(best.ver_t, my_ver_t) < 0) then
		return 0, #files, false
	end
	local canon_path = sdir .. "/" .. K.UPD_FILE
	local canon_ok = false
	if canon and H.upd_ver_cmp(canon.ver_t, best.ver_t) == 0 then
		local cb = H.upd_read_file(canon.path)
		if cb and H.upd_validate_script(cb, canon.ver) then
			canon_ok = true
			canon_path = canon.path
		end
	end
	if not canon_ok then
		local src_bytes = H.upd_read_file(best.path)
		if src_bytes and H.upd_validate_script(src_bytes, best.ver) then
			if src_bytes:sub(1, 3) == "\239\187\191" then src_bytes = src_bytes:sub(4) end
			if H.upd_write_file(canon_path, src_bytes) and H.upd_read_file(canon_path) == src_bytes then
				canon_ok = true
			end
		end
	end
	if not canon_ok then return 0, #files - 1, false end
	local canon_low = canon_path:lower()
	local removed, locked = 0, 0
	for i = 1, #files do
		local f = files[i]
		if f.path:lower() ~= canon_low and not f.is_canon then
			if os and type(os.remove) == "function" then os.remove(f.path) end
			if H.upd_read_file(f.path) == nil then
				removed = removed + 1
				H.upd_log("Removed duplicate script: " .. f.name .. " (" .. f.ver .. ")")
			else
				locked = locked + 1
				H.upd_log("Failed to remove duplicate script: " .. f.name)
			end
		end
	end
	local need_reload = had_old or (my_ver_t ~= nil and H.upd_ver_cmp(best.ver_t, my_ver_t) > 0)
	return removed, locked, need_reload
end

function H.upd_script_path()
	local sdir = H.upd_scripts_dir()
	if debug and type(debug.getinfo) == "function" then
		local info = debug.getinfo(1, "S")
		local src = info and info.source
		if type(src) == "string" and src:sub(1, 1) == "@" then
			local cand = src:sub(2):gsub("\\", "/")
			local base = cand:match("([^/]+)$")
			if cand ~= "" and cand:find("%.lua$") and base and not H.upd_is_browser_dup_name(base) and H.upd_read_file(cand) ~= nil then
				return cand
			end
		end
	end
	local files = H.upd_scan_files(true)
	if #files == 1 and not H.upd_is_browser_dup_name(files[1].name) then
		return files[1].path
	end
	if sdir then
		return sdir .. "/" .. K.UPD_FILE
	end
	return nil
end

function H.upd_refresh_ui()
	if not ui.upd_status then return end
	local u = state.upd
	local st = u.st
	local cur = K.VERSION
	local lat = u.latest or cur
	local mode = ui.upd_mode and ui.upd_mode:Get() or 0
	local text = cur
	if (u.dup_warn or 0) > 0 then
		text = string.format(L("pbp_upd_st_dup"), cur, u.dup_warn)
	elseif u.checked_latest then
		text = string.format(L("pbp_upd_st_idle"), cur)
	elseif mode == 2 then
		text = string.format(L("pbp_upd_st_off"), cur)
	end
	if st == "checking" then
		text = string.format(L("pbp_upd_st_checking"), cur)
	elseif st == "downloading" then
		text = string.format(L("pbp_upd_st_downloading"), lat)
	elseif st == "avail" then
		text = string.format(L("pbp_upd_st_avail"), lat)
	elseif st == "ready" then
		text = string.format(L("pbp_upd_st_ready"), lat)
	elseif st == "err" then
		text = string.format(L("pbp_upd_st_err"), cur)
	elseif st == "nowrite" then
		text = string.format(L("pbp_upd_st_nowrite"), lat)
	end
	u.last_lang = localization.GetLanguage()
	u.last_mode = mode
	ui.upd_status:ForceLocalization(text)
	ui.upd_status:Name(text)
	if ui.upd_reload then
		ui.upd_reload:Visible(u.pending_reload == true or u.dup_reload_at ~= nil)
	end
end

function H.upd_mirror_url(mirror, ref, file)
	local url = mirror.base .. ref .. "/" .. file
	if mirror.bust and ref == "main" and os and type(os.time) == "function" then
		state.upd.http_seq = (state.upd.http_seq or 0) + 1
		url = url .. "?t=" .. tostring(math.floor(os.time())) .. "_" .. tostring(state.upd.http_seq)
	end
	return url
end

function H.upd_fetch(urls, idx, timeout_sec, validate_fn, on_done, is_stale_fn)
	if is_stale_fn and is_stale_fn() then return end
	if not HTTP or type(HTTP.Request) ~= "function" then
		on_done(false, "no_http")
		return
	end
	local url = urls[idx]
	if not url then
		on_done(false, "no_url")
		return
	end
	local u = state.upd
	u.http_seq = (u.http_seq or 0) + 1
	local tag = "pbp_upd_" .. tostring(u.http_seq) .. "_" .. tostring(idx)
	local sent = HTTP.Request("GET", url, { timeout = timeout_sec or 8, headers = { ["User-Agent"] = "Umbrella-PrimalBeastPro" } }, function(res)
		if is_stale_fn and is_stale_fn() then return end
		local body = res and res.response or nil
		local code = res and tonumber(res.code) or 0
		local ok = (code == 200) and type(body) == "string" and #body > 0
		if ok and validate_fn then
			ok = validate_fn(body) == true
		end
		if ok then
			on_done(true, body)
			return
		end
		if idx < #urls then
			H.upd_fetch(urls, idx + 1, timeout_sec, validate_fn, on_done, is_stale_fn)
		else
			local err = res and (res.error_message or tostring(res.code or "err")) or "err"
			H.upd_log("Fetch failed on all mirrors (last code=" .. tostring(code) .. ", err=" .. tostring(err) .. ", url=" .. tostring(url) .. ")")
			on_done(false, err)
		end
	end, tag)
	if sent == false then
		if idx < #urls then
			H.upd_fetch(urls, idx + 1, timeout_sec, validate_fn, on_done, is_stale_fn)
		else
			on_done(false, "send_fail")
		end
	end
end

function H.upd_parse_changelog_all(body)
	if type(body) ~= "string" or #body == 0 then return nil end
	if body:sub(1, 3) == "\239\187\191" then body = body:sub(4) end
	local sections, cur_sec, cur_lang = {}, nil, nil
	local function ensure_sec(ver_str)
		local s = { ver = ver_str or K.VERSION, ru = {}, en = {} }
		sections[#sections + 1] = s
		cur_sec = s
		cur_lang = nil
	end
	for raw in body:gmatch("[^\r\n]+") do
		local line = raw:gsub("^%s+", ""):gsub("%s+$", "")
		local hdr = line:match("^%[(.-)%]$")
		if hdr then
			local hv = H.upd_parse_ver(hdr)
			local vlabel = hv and string.format("v%d.%d.%d", hv[1], hv[2], hv[3]) or hdr
			ensure_sec(vlabel)
		elseif line ~= "" then
			local low = line:lower()
			if low == "ru:" then
				if not cur_sec then ensure_sec(K.VERSION) end
				cur_lang = "ru"
			elseif low == "en:" then
				if not cur_sec then ensure_sec(K.VERSION) end
				cur_lang = "en"
			elseif line:sub(1, 1) == "-" or line:sub(1, 1) == "*" then
				if not cur_sec then ensure_sec(K.VERSION) end
				local item = line:sub(2):gsub("^%s+", ""):gsub("%s+$", "")
				if item ~= "" then
					local dst = (cur_lang == "en") and cur_sec.en or cur_sec.ru
					if #dst < 20 then dst[#dst + 1] = item end
				end
			end
		end
	end
	local out = {}
	for i = 1, #sections do
		local s = sections[i]
		if #s.ru > 0 or #s.en > 0 then
			if #s.ru == 0 then s.ru = s.en end
			if #s.en == 0 then s.en = s.ru end
			out[#out + 1] = s
		end
	end
	if #out == 0 then return nil end
	return out
end

function H.upd_parse_changelog(body, target_ver)
	local all = H.upd_parse_changelog_all(body)
	if not all then return nil end
	local tgt_v = H.upd_parse_ver(target_ver)
	if tgt_v then
		for i = 1, #all do
			local hv = H.upd_parse_ver(all[i].ver)
			if hv and H.upd_ver_cmp(hv, tgt_v) == 0 then
				return { ru = all[i].ru, en = all[i].en }
			end
		end
	end
	return { ru = all[1].ru, en = all[1].en }
end

function H.upd_resolve_head_ref(on_done, is_stale_fn)
	local api_url = K.UPD_HEAD_API
	if not api_url or api_url == "" then on_done("main"); return end
	H.upd_fetch({ api_url }, 1, 5, function(body)
		local sha = type(body) == "string" and body:match('"sha"%s*:%s*"([0-9a-fA-F]+)"') or nil
		return sha ~= nil and #sha == 40
	end, function(ok, body)
		if is_stale_fn and is_stale_fn() then return end
		local sha = ok and type(body) == "string" and body:match('"sha"%s*:%s*"([0-9a-fA-F]+)"') or nil
		if sha and #sha == 40 then
			state.upd.head_sha = sha
			on_done(sha)
		else
			on_done("main")
		end
	end, is_stale_fn)
end

function H.upd_fetch_changelog(target_ver, on_done, pref_ref)
	local function do_fetch(ref)
		local urls = {}
		if ref and ref ~= "" and ref ~= "main" then
			for _, m in ipairs(K.UPD_MIRRORS) do urls[#urls + 1] = H.upd_mirror_url(m, ref, "changelog.txt") end
		end
		for _, m in ipairs(K.UPD_MIRRORS) do urls[#urls + 1] = H.upd_mirror_url(m, "main", "changelog.txt") end
		if target_ver and target_ver ~= "" and target_ver ~= "main" and target_ver ~= ref then
			for _, m in ipairs(K.UPD_MIRRORS) do urls[#urls + 1] = H.upd_mirror_url(m, target_ver, "changelog.txt") end
		end
		H.upd_fetch(urls, 1, 6, function(body)
			return type(body) == "string" and #body > 0 and not body:find("^%s*<")
		end, function(ok, body)
			if ok then
				local hist = H.upd_parse_changelog_all(body)
				if hist then
					state.upd.remote_history = hist
					state.upd.layout_cache = nil
				end
				if on_done then on_done(H.upd_parse_changelog(body, target_ver), hist) end
			else
				if on_done then on_done(nil, nil) end
			end
		end)
	end
	if pref_ref then do_fetch(pref_ref) else H.upd_resolve_head_ref(do_fetch) end
end

function H.upd_fetch_remote_history(on_done, pref_ref)
	H.upd_fetch_changelog(nil, function(_, hist)
		if on_done then on_done(hist) end
	end, pref_ref)
end

function H.upd_open_card(mode)
	local u = state.upd
	u.card_open = true
	u.card_mode = mode or "whatsnew"
	u.card_opened_at = os.clock()
	u.mouse_down = false
	u.scroll = 0
	u.max_scroll = 0
	u.sb_rect = nil
	u.sb_drag = nil
end

function H.upd_wrap_lines(font, fsz, text, max_w)
	local lines, cur = {}, ""
	for word in tostring(text or ""):gmatch("%S+") do
		local cand = (cur == "") and word or (cur .. " " .. word)
		if cur ~= "" and Render.TextSize(font, fsz, cand).x > max_w then
			lines[#lines + 1] = cur
			cur = word
		else
			cur = cand
		end
	end
	if cur ~= "" then lines[#lines + 1] = cur end
	if #lines == 0 then lines[1] = "" end
	return lines
end

function H.upd_notes_for_card()
	local u = state.upd
	local is_ru = (localization.GetLanguage() == "ru")
	if u.card_mode == "avail" or u.card_mode == "downloading" or u.card_mode == "ready" then
		if u.remote_notes then
			local list = is_ru and u.remote_notes.ru or u.remote_notes.en
			if list and #list > 0 then return list end
		end
		return { L("pbp_upd_card_fallback") }
	end
	local local_list = is_ru and K.CHANGELOG.ru or K.CHANGELOG.en
	if local_list and #local_list > 0 then return local_list end
	return K.CHANGELOG.en or { L("pbp_upd_card_fallback") }
end

function H.upd_sections_for_card()
	local u = state.upd
	if u.card_mode == "avail" or u.card_mode == "downloading" or u.card_mode == "ready" then
		return { { ver = tostring(u.latest or K.VERSION), items = H.upd_notes_for_card() } }
	end
	local is_ru = (localization.GetLanguage() == "ru")
	local hist = (type(u.remote_history) == "table" and #u.remote_history > 0) and u.remote_history or K.CHANGELOG_HISTORY
	if type(hist) == "table" and #hist > 0 then
		local out = {}
		for i = 1, #hist do
			local e = hist[i]
			local list = (is_ru and e.ru or e.en) or e.en
			if list and #list > 0 then out[#out + 1] = { ver = e.ver, items = list } end
		end
		if #out > 0 then return out end
	end
	return { { ver = K.VERSION, items = H.upd_notes_for_card() } }
end

function H.upd_get_layout(text_w)
	local u = state.upd
	local lang = localization.GetLanguage()
	local c = u.layout_cache
	if c and c.mode == u.card_mode and c.latest == u.latest and c.notes == u.remote_notes
		and c.history == u.remote_history and c.lang == lang and c.text_w == text_w
		and c.font_n == R.font_n and c.font_b == R.font_b then
		return c
	end
	local sections = H.upd_sections_for_card()
	local multi_ver = (#sections > 1)
	local wrapped_secs, y = {}, 0
	for s_i = 1, #sections do
		local sec = sections[s_i]
		local s_items = sec.items or {}
		local sy0 = y
		local v_lbl = tostring(sec.ver or "")
		local vpw = 0
		if multi_ver then
			vpw = Render.TextSize(R.font_b, 11, v_lbl).x + 12
			y = y + 24
		end
		local w_bullets = {}
		for b_i = 1, #s_items do
			local lines = H.upd_wrap_lines(R.font_n, 13, s_items[b_i], text_w)
			local bh = #lines * 17
			local by0 = y
			w_bullets[#w_bullets + 1] = { lines = lines, bh = bh, y0 = by0, y1 = by0 + bh }
			y = y + bh + 6
		end
		if multi_ver and s_i < #sections then y = y + 8 end
		wrapped_secs[#wrapped_secs + 1] = { ver = v_lbl, vpw = vpw, y0 = sy0, y1 = y, bullets = w_bullets }
	end
	c = {
		mode = u.card_mode, latest = u.latest, notes = u.remote_notes, history = u.remote_history,
		lang = lang, text_w = text_w, font_n = R.font_n, font_b = R.font_b,
		multi_ver = multi_ver, content_h = y, sections = wrapped_secs,
	}
	u.layout_cache = c
	return c
end

function H.upd_install(target_ver, manual)
	local u = state.upd
	if u.st == "downloading" and (os.clock() - (u.busy_since or 0)) <= 125 then return end
	u.req_id = (u.req_id or 0) + 1
	local my_id = u.req_id
	u.st = "downloading"
	u.busy_since = os.clock()
	u.latest = target_ver
	if manual then
		if not u.card_open then H.upd_open_card("downloading") else u.card_mode = "downloading" end
	end
	H.upd_refresh_ui()
	local is_stale = function() return u.req_id ~= my_id end
	local function start_download(ref)
		if is_stale() then return end
		local urls = {}
		if ref and ref ~= "" and ref ~= "main" then
			for _, m in ipairs(K.UPD_MIRRORS) do urls[#urls + 1] = H.upd_mirror_url(m, ref, K.UPD_FILE) end
		end
		for _, m in ipairs(K.UPD_MIRRORS) do urls[#urls + 1] = H.upd_mirror_url(m, "main", K.UPD_FILE) end
		if target_ver and target_ver ~= "" and target_ver ~= "main" and target_ver ~= ref then
			for _, m in ipairs(K.UPD_MIRRORS) do urls[#urls + 1] = H.upd_mirror_url(m, target_ver, K.UPD_FILE) end
		end
		H.upd_log("Downloading update " .. tostring(target_ver) .. " (ref=" .. tostring(ref) .. ")...")
		H.upd_fetch(urls, 1, 15, function(body)
			return H.upd_validate_script(body, target_ver)
		end, function(ok, body)
			if is_stale() then return end
			if not ok then
				u.st = "err"
				u.err = tostring(body or "dl")
				H.upd_refresh_ui()
				return
			end
			if body:sub(1, 3) == "\239\187\191" then body = body:sub(4) end
			local path = H.upd_script_path()
			local wrote = path ~= nil and H.upd_write_file(path, body) and H.upd_read_file(path) == body
			if not wrote then
				local fname = (path and path:match("([^/]+)$")) or K.UPD_FILE
				local rel_path = "scripts/" .. fname
				if rel_path ~= path and H.upd_write_file(rel_path, body) and H.upd_read_file(rel_path) == body then
					path = rel_path
					wrote = true
				end
			end
			if not wrote then
				H.upd_log("Update write failed: " .. tostring(path or "nil"))
				u.st = "nowrite"
				u.err = "write"
				H.upd_refresh_ui()
				return
			end
			local path_low = path:lower()
			local all_files = H.upd_scan_files(true)
			for i = 1, #all_files do
				local f = all_files[i]
				if f.path:lower() ~= path_low then
					if os and type(os.remove) == "function" then os.remove(f.path) end
					if H.upd_read_file(f.path) == nil then
						H.upd_log("Cleaned duplicate after update: " .. f.name)
					end
				end
			end
			H.upd_kv_set("upd_post_ver", target_ver)
			u.st = "ready"
			u.pending_reload = true
			local in_game_now = Engine and type(Engine.IsInGame) == "function" and Engine.IsInGame()
			u.force_reload = (manual and not in_game_now) and true or false
			u.reload_at = os.clock() + 1.2
			if u.card_open then u.card_mode = "ready" end
			H.upd_refresh_ui()
			if Render and type(Render.CenteredNotification) == "function" then
				Render.CenteredNotification(string.format(L("pbp_upd_toast_ready"), target_ver), 5.0)
			end
		end, is_stale)
	end
	if u.head_sha and #u.head_sha == 40 then start_download(u.head_sha) else H.upd_resolve_head_ref(start_download, is_stale) end
end

function H.upd_check(manual)
	local u = state.upd
	local clk = os.clock()
	if u.st == "downloading" and (clk - (u.busy_since or 0)) <= 125 then return end
	if u.st == "checking" and (clk - (u.busy_since or 0)) <= (manual and 4 or 30) then return end
	local mode = ui.upd_mode and ui.upd_mode:Get() or 0
	if not manual and mode == 2 then return end
	u.req_id = (u.req_id or 0) + 1
	local my_id = u.req_id
	u.st = "checking"
	u.busy_since = clk
	H.upd_refresh_ui()
	local is_stale = function() return u.req_id ~= my_id end
	H.upd_resolve_head_ref(function(ref)
		if is_stale() then return end
		local urls = {}
		if ref and ref ~= "" and ref ~= "main" then
			for _, m in ipairs(K.UPD_MIRRORS) do urls[#urls + 1] = H.upd_mirror_url(m, ref, "version.txt") end
		end
		for _, m in ipairs(K.UPD_MIRRORS) do urls[#urls + 1] = H.upd_mirror_url(m, "main", "version.txt") end
		H.upd_fetch(urls, 1, 6, function(body)
			return H.upd_parse_ver(body) ~= nil and not body:find("<")
		end, function(ok, body)
			if is_stale() then return end
			if not ok then
				u.st = "err"
				u.err = tostring(body or "ver")
				H.upd_refresh_ui()
				return
			end
			local rv_t = H.upd_parse_ver(body)
			local cv_t = H.upd_parse_ver(K.VERSION)
			if not rv_t or not cv_t then
				u.st = "err"
				H.upd_refresh_ui()
				return
			end
			local rv = string.format("v%d.%d.%d", rv_t[1], rv_t[2], rv_t[3])
			if H.upd_ver_cmp(rv_t, cv_t) <= 0 then
				u.checked_latest = true
				u.st = u.pending_reload and "ready" or "idle"
				H.upd_refresh_ui()
				H.upd_fetch_remote_history(nil, ref)
				if manual and not u.pending_reload and Render and type(Render.CenteredNotification) == "function" then
					Render.CenteredNotification(string.format(L("pbp_upd_toast_latest"), K.VERSION), 4.0)
				end
				return
			end
			u.latest = rv
			local cur_mode = ui.upd_mode and ui.upd_mode:Get() or 0
			if cur_mode == 1 then H.upd_install(rv, manual); return end
			u.st = "avail"
			H.upd_refresh_ui()
			if manual then u.auto_shown = rv; H.upd_open_card("avail") end
			H.upd_fetch_changelog(rv, function(notes)
				if is_stale() then return end
				u.remote_notes = notes
				u.layout_cache = nil
				local skip_ver = tostring(H.upd_kv_get("upd_skip_ver", "") or "")
				local in_game = Engine and type(Engine.IsInGame) == "function" and Engine.IsInGame()
				if manual then
					if not u.card_open then H.upd_open_card("avail") end
				elseif (not in_game) and rv ~= skip_ver and u.auto_shown ~= rv then
					u.auto_shown = rv
					H.upd_open_card("avail")
				elseif u.notified ~= rv then
					u.notified = rv
					if Render and type(Render.CenteredNotification) == "function" then
						Render.CenteredNotification(string.format(L("pbp_upd_toast_avail"), rv), 6.0)
					end
				end
			end, ref)
		end, is_stale)
	end, is_stale)
end

function H.upd_dedup_on_load()
	local u = state.upd
	local removed, locked, need_reload = H.upd_consolidate_files()
	u.dup_warn = (locked > 0) and locked or nil
	if locked > 0 and Render and type(Render.CenteredNotification) == "function" then
		Render.CenteredNotification(string.format(L("pbp_upd_toast_dedup_lock"), locked), 9.0)
	end
	if removed > 0 then
		if need_reload then
			H.upd_kv_set("dup_cleaned", tostring(removed))
			local now_ts = (os and type(os.time) == "function") and os.time() or 0
			local last_ts = tonumber(H.upd_kv_get("dup_reload_at", 0)) or 0
			if now_ts == 0 or (now_ts - last_ts) >= 60 then
				u.dup_reload_at = os.clock() + 1.0
				u.pending_reload = true
			elseif Render and type(Render.CenteredNotification) == "function" then
				Render.CenteredNotification(string.format(L("pbp_upd_toast_dedup"), removed), 7.0)
			end
		elseif Render and type(Render.CenteredNotification) == "function" then
			Render.CenteredNotification(string.format(L("pbp_upd_toast_dedup"), removed), 7.0)
		end
	end
	local prev_cleaned = tonumber(H.upd_kv_get("dup_cleaned", "")) or 0
	if prev_cleaned > 0 and not u.dup_reload_at then
		H.upd_kv_set("dup_cleaned", nil)
		if Render and type(Render.CenteredNotification) == "function" then
			Render.CenteredNotification(string.format(L("pbp_upd_toast_dedup"), prev_cleaned), 7.0)
		end
	end
end

function H.upd_tick()
	local u = state.upd
	local clk = os.clock()
	if clk - (u.last_tick or 0) < 0.05 then return end
	u.last_tick = clk
	local lang = localization.GetLanguage()
	local cur_mode_ui = ui.upd_mode and ui.upd_mode:Get() or 0
	if u.last_lang ~= lang or u.last_mode ~= cur_mode_ui then H.upd_refresh_ui() end
	local in_game = Engine and type(Engine.IsInGame) == "function" and Engine.IsInGame()
	if (not u.post_checked) and not in_game then
		u.post_checked = true
		local pv = tostring(H.upd_kv_get("upd_post_ver", "") or "")
		if pv == K.VERSION then
			H.upd_kv_set("upd_post_ver", nil)
			H.upd_open_card("done")
			H.upd_fetch_remote_history()
		end
	end
	if u.dup_reload_at and clk >= u.dup_reload_at and not in_game then
		u.dup_reload_at = nil
		local now_ts = (os and type(os.time) == "function") and os.time() or 0
		if now_ts > 0 then H.upd_kv_set("dup_reload_at", now_ts) end
		if Engine and type(Engine.ReloadScriptSystem) == "function" then Engine.ReloadScriptSystem() end
		return
	end
	if u.pending_reload and u.reload_at and clk >= u.reload_at then
		if (not in_game) or u.force_reload then
			u.reload_at = nil
			if Engine and type(Engine.ReloadScriptSystem) == "function" then Engine.ReloadScriptSystem() end
			return
		end
	end
	if cur_mode_ui == 2 then return end
	if u.first then
		if clk - u.start_clock >= 2.0 then
			u.first = false
			u.next_tick = clk + K.UPD_CHECK_SEC
			H.upd_check(false)
		end
	elseif clk >= u.next_tick then
		u.next_tick = clk + K.UPD_CHECK_SEC
		H.upd_check(false)
	end
end

local function upd_col_alpha(c, mul)
	local a = math.floor((c and c.a or 255) * H.clamp(mul or 1, 0, 1))
	return Color(c and c.r or 255, c and c.g or 255, c and c.b or 255, a)
end

local function upd_center_text(font, fsz, text, bx, by, bw, bh, col)
	local sz = Render.TextSize(font, fsz, text)
	Render.Text(font, fsz, text, Vec2(bx + (bw - sz.x) * 0.5, by + (bh - sz.y) * 0.5), col)
end

function H.upd_draw_btn(id, bx, by, bw, bh, label, accent_fill, e, ac)
	local hov = Input.IsCursorInRect(bx, by, bw, bh)
	local u = state.upd
	u.btns[#u.btns + 1] = { id = id, x = bx, y = by, w = bw, h = bh }
	local bg, bdr, txt
	if accent_fill == "primary" then
		local boost = hov and 18 or 0
		bg = Color(math.min(255, ac.r + boost), math.min(255, ac.g + boost), math.min(255, ac.b + boost), math.floor((hov and 245 or 220) * e))
		bdr = Color(math.min(255, ac.r + 25), math.min(255, ac.g + 25), math.min(255, ac.b + 25), math.floor(235 * e))
		txt = Color(255, 255, 255, math.floor(255 * e))
	elseif accent_fill == "soft" then
		bg = Color(255, 255, 255, math.floor((hov and 26 or 14) * e))
		bdr = Color(255, 255, 255, math.floor((hov and 48 or 24) * e))
		txt = Color(230, 234, 242, math.floor(245 * e))
	else
		bg = Color(255, 255, 255, math.floor((hov and 16 or 6) * e))
		bdr = Color(255, 255, 255, math.floor((hov and 30 or 12) * e))
		txt = Color(175, 182, 196, math.floor((hov and 245 or 200) * e))
	end
	Render.FilledRect(Vec2(bx, by), Vec2(bx + bw, by + bh), bg, 6, Enum.DrawFlags.RoundCornersAll)
	Render.Rect(Vec2(bx, by), Vec2(bx + bw, by + bh), bdr, 6, Enum.DrawFlags.RoundCornersAll, 1)
	upd_center_text(R.font_panel, 13, label, bx, by, bw, bh, txt)
end

function H.upd_draw_card()
	local u = state.upd
	if not u.card_open then
		if u.card_rect ~= nil then
			u.card_rect = nil; u.btns = {}; u.sb_rect = nil; u.sb_drag = nil
		end
		return
	end
	local in_game = Engine and type(Engine.IsInGame) == "function" and Engine.IsInGame()
	if in_game and u.card_mode == "done" then
		u.card_open = false; u.card_rect = nil; u.btns = {}; u.sb_rect = nil; u.sb_drag = nil
		return
	end
	R.ensure_fonts()
	local scr = Render.ScreenSize()
	local theme = R.get_theme()
	local ac = theme.primary
	local clk = os.clock()
	local t = H.clamp((clk - (u.card_opened_at or clk)) / 0.18, 0, 1)
	local inv_t = 1 - t
	local e = 1 - inv_t * inv_t * inv_t

	local w = 368
	local pad = 16
	local text_w = w - pad * 2 - 26
	local layout = H.upd_get_layout(text_w)
	local wrapped_secs = layout.sections
	local multi_ver = layout.multi_ver
	local content_h = layout.content_h
	local max_view_h = math.max(150, math.min(310, math.floor(scr.y * 0.42)))
	local view_h = math.min(content_h, max_view_h)
	u.max_scroll = math.max(0, content_h - view_h)
	u.scroll = H.clamp(u.scroll or 0, 0, u.max_scroll)

	local is_dl = (u.st == "downloading")
	local is_ready = (u.pending_reload == true) or (u.card_mode == "ready")
	local is_avail = (u.card_mode == "avail") and (not is_ready)
	local extra_h = (is_dl or is_ready) and 28 or 0
	local header_h, footer_h = 46, 30
	local h = pad + header_h + 10 + view_h + extra_h + 10 + footer_h + pad

	local px = math.max(12, math.floor(scr.x - w - 20))
	local py = math.floor(64 + (1 - e) * 8)
	u.card_rect = { x = px, y = py, w = w, h = h }
	u.btns = {}

	Render.FilledRect(Vec2(px - 2, py + 3), Vec2(px + w + 2, py + h + 5), Color(0, 0, 0, math.floor(105 * e)), 12, Enum.DrawFlags.RoundCornersAll)
	Render.FilledRect(Vec2(px, py), Vec2(px + w, py + h), upd_col_alpha(theme.bg, e * 0.96), 10, Enum.DrawFlags.RoundCornersAll)
	Render.Rect(Vec2(px, py), Vec2(px + w, py + h), upd_col_alpha(theme.outline, e), 10, Enum.DrawFlags.RoundCornersAll, 1.0)
	Render.FilledRect(Vec2(px + 12, py), Vec2(px + w - 12, py + 2), upd_col_alpha(ac, 0.88 * e), 1, Enum.DrawFlags.RoundCornersAll)

	local ix, iy = px + pad, py + pad + 2
	if R.hero_img then
		Render.Image(R.hero_img, Vec2(ix, iy), Vec2(24, 24), Color(255, 255, 255, math.floor(255 * e)), 5, Enum.DrawFlags.RoundCornersAll, Vec2(0, 0), Vec2(1, 1), 0)
	end
	local tx = ix + 34
	Render.Text(R.font_panel, 15, L("pbp_upd_card_title"), Vec2(tx, py + pad - 1), upd_col_alpha(theme.text, e))
	local sub_key = "pbp_upd_card_sub_cur"
	if u.card_mode == "done" or is_ready then sub_key = "pbp_upd_card_sub_done" elseif is_avail then sub_key = "pbp_upd_card_sub_avail" end
	Render.Text(R.font_panel, 13, L(sub_key), Vec2(tx, py + pad + 17), upd_col_alpha(theme.subtext, e))

	local pill_text = K.VERSION
	local pill_col = upd_col_alpha(ac, e)
	local pill_bg = upd_col_alpha(ac, 0.16 * e)
	if is_avail or is_dl then
		pill_text = K.VERSION .. " -> " .. tostring(u.latest or K.VERSION)
	elseif is_ready or u.card_mode == "done" then
		pill_text = tostring(u.latest or K.VERSION)
		pill_col = upd_col_alpha(theme.active, e)
		pill_bg = upd_col_alpha(theme.active, 0.16 * e)
	end
	local psz = Render.TextSize(R.font_panel, 12, pill_text)
	local pw, ph = psz.x + 14, 20
	local cx, cy = px + w - pad - 20, py + pad + 1
	local pbx, pby = cx - pw - 8, cy + 1
	Render.FilledRect(Vec2(pbx, pby), Vec2(pbx + pw, pby + ph), pill_bg, 5, Enum.DrawFlags.RoundCornersAll)
	upd_center_text(R.font_panel, 12, pill_text, pbx, pby, pw, ph, pill_col)

	local xhov = Input.IsCursorInRect(cx, cy, 20, 20)
	u.btns[#u.btns + 1] = { id = "close", x = cx, y = cy, w = 20, h = 20 }
	Render.FilledRect(Vec2(cx, cy), Vec2(cx + 20, cy + 20), upd_col_alpha(theme.btn_bg, (xhov and 0.95 or 0.55) * e), 5, Enum.DrawFlags.RoundCornersAll)
	upd_center_text(R.font_icon, 12, "\u{f00d}", cx, cy, 20, 20, upd_col_alpha(xhov and theme.primary or theme.subtext, e))

	local div_y = py + pad + header_h
	Render.FilledRect(Vec2(px + pad, div_y), Vec2(px + w - pad, div_y + 1), Color(255, 255, 255, math.floor(16 * e)))

	local body_top = div_y + 10
	local body_bot = body_top + view_h
	if (u.max_scroll or 0) > 0 and content_h > 0 then
		local trk_x = px + w - 12
		local trk_y0 = body_top + 2
		local trk_h = math.max(24, view_h - 4)
		local th_h = math.max(24, math.floor(trk_h * (view_h / content_h)))
		local travel = math.max(1, trk_h - th_h)
		if u.sb_drag then
			if Input.IsKeyDown(Enum.ButtonCode.KEY_MOUSE1, true) then
				local _, cur_my = Input.GetCursorPos()
				local new_ty = H.clamp(cur_my - (u.sb_drag.grab or 0), trk_y0, trk_y0 + travel)
				u.scroll = H.clamp(((new_ty - trk_y0) / travel) * u.max_scroll, 0, u.max_scroll)
			else
				u.sb_drag = nil
			end
		end
		local th_y = trk_y0 + math.floor(travel * ((u.scroll or 0) / u.max_scroll))
		u.sb_rect = { x = trk_x - 8, y = trk_y0 - 4, w = 20, h = trk_h + 8, trk_x = trk_x, trk_y0 = trk_y0, trk_h = trk_h, th_y = th_y, th_h = th_h, travel = travel }
	else
		u.sb_rect = nil; u.sb_drag = nil
	end

	local scroll_px = math.floor(u.scroll or 0)
	local base_y = body_top - scroll_px
	local vis_top, vis_bot = scroll_px - 24, scroll_px + view_h + 24
	local col_cur_bg = Color(ac.r, ac.g, ac.b, math.floor(38 * e))
	local col_cur_fg = Color(ac.r, ac.g, ac.b, math.floor(240 * e))
	local col_old_bg = Color(255, 255, 255, math.floor(16 * e))
	local col_old_fg = Color(175, 182, 196, math.floor(225 * e))
	local col_rule = Color(255, 255, 255, math.floor(14 * e))
	local col_dot = Color(ac.r, ac.g, ac.b, math.floor(235 * e))
	local col_txt = Color(224, 228, 236, math.floor(245 * e))
	Render.PushClip(Vec2(px + pad, body_top), Vec2(px + w - pad, body_bot), false)
	for s_i = 1, #wrapped_secs do
		local sec = wrapped_secs[s_i]
		if sec.y0 > vis_bot then break end
		if sec.y1 >= vis_top then
			if multi_ver then
				local sy = base_y + sec.y0
				if sy + 20 >= body_top and sy <= body_bot then
					local vpw = sec.vpw
					local is_cur_v = (s_i == 1)
					Render.FilledRect(Vec2(px + pad, sy), Vec2(px + pad + vpw, sy + 18), is_cur_v and col_cur_bg or col_old_bg, 4, Enum.DrawFlags.RoundCornersAll)
					Render.Text(R.font_b, 11, sec.ver, Vec2(px + pad + 6, sy + 2), is_cur_v and col_cur_fg or col_old_fg)
					Render.FilledRect(Vec2(px + pad + vpw + 8, sy + 9), Vec2(px + w - pad - 10, sy + 10), col_rule)
				end
			end
			local w_bullets = sec.bullets
			for b_i = 1, #w_bullets do
				local b = w_bullets[b_i]
				if b.y0 > vis_bot then break end
				if b.y1 >= vis_top then
					local by = base_y + b.y0
					Render.FilledCircle(Vec2(px + pad + 4, by + 8), 2.5, col_dot)
					for j = 1, #b.lines do
						local ly = by + (j - 1) * 17
						if ly + 17 >= body_top and ly <= body_bot then
							Render.Text(R.font_n, 13, b.lines[j], Vec2(px + pad + 14, ly), col_txt)
						end
					end
				end
			end
		end
	end
	Render.PopClip()

	if u.sb_rect then
		local sb = u.sb_rect
		local sb_hov = (u.sb_drag ~= nil) or Input.IsCursorInRect(sb.x, sb.y, sb.w, sb.h)
		Render.FilledRect(Vec2(sb.trk_x, sb.trk_y0), Vec2(sb.trk_x + 6, sb.trk_y0 + sb.trk_h), Color(255, 255, 255, math.floor((sb_hov and 28 or 18) * e)), 3, Enum.DrawFlags.RoundCornersAll)
		Render.FilledRect(Vec2(sb.trk_x, sb.th_y), Vec2(sb.trk_x + 6, sb.th_y + sb.th_h), Color(ac.r, ac.g, ac.b, math.floor((sb_hov and 245 or 185) * e)), 3, Enum.DrawFlags.RoundCornersAll)
	end

	local y = body_bot
	if is_dl then
		Render.Text(R.font_n, 12, L("pbp_upd_card_dl"), Vec2(px + pad, y), Color(180, 186, 198, math.floor(240 * e)))
		local bar_y, bar_w = y + 17, w - pad * 2
		Render.FilledRect(Vec2(px + pad, bar_y), Vec2(px + pad + bar_w, bar_y + 4), Color(255, 255, 255, math.floor(20 * e)), 2, Enum.DrawFlags.RoundCornersAll)
		local seg_w = math.floor(bar_w * 0.35)
		local sx = px + pad + math.floor((bar_w - seg_w) * ((clk * 1.4) % 1))
		Render.FilledRect(Vec2(sx, bar_y), Vec2(sx + seg_w, bar_y + 4), Color(ac.r, ac.g, ac.b, math.floor(235 * e)), 2, Enum.DrawFlags.RoundCornersAll)
	elseif is_ready then
		Render.Text(R.font_n, 12, L("pbp_upd_card_ready"), Vec2(px + pad, y + 4), Color(94, 224, 140, math.floor(245 * e)))
	end

	local fy = py + h - pad - footer_h
	local inner_w = w - pad * 2
	if is_ready then
		local bw1 = math.floor((inner_w - 8) * 0.6)
		local bw2 = inner_w - 8 - bw1
		H.upd_draw_btn("reload", px + pad, fy, bw1, footer_h, L("pbp_upd_btn_reload"), "primary", e, ac)
		H.upd_draw_btn("later", px + pad + bw1 + 8, fy, bw2, footer_h, L("pbp_upd_btn_later"), "soft", e, ac)
	elseif is_avail then
		local gap = 6
		local bw3 = math.floor((inner_w - gap * 2) * 0.30)
		local bw2 = math.floor((inner_w - gap * 2) * 0.28)
		local bw1 = inner_w - gap * 2 - bw2 - bw3
		H.upd_draw_btn("update", px + pad, fy, bw1, footer_h, L("pbp_upd_btn_update"), "primary", e, ac)
		H.upd_draw_btn("later", px + pad + bw1 + gap, fy, bw2, footer_h, L("pbp_upd_btn_later"), "soft", e, ac)
		H.upd_draw_btn("skip", px + pad + bw1 + gap + bw2 + gap, fy, bw3, footer_h, L("pbp_upd_btn_skip"), "ghost", e, ac)
	else
		H.upd_draw_btn("ok", px + pad, fy, inner_w, footer_h, L("pbp_upd_btn_ok"), "soft", e, ac)
	end
end

function H.upd_on_key(data)
	local u = state.upd
	if not u.card_open or not data then return true end
	if data.key == Enum.ButtonCode.KEY_ESCAPE and data.event == Enum.EKeyEvent.EKeyEvent_KEY_DOWN then
		u.card_open = false; u.sb_drag = nil; return false
	end
	local mx, my = Input.GetCursorPos()
	local r = u.card_rect
	local inside = r and mx >= r.x and mx <= r.x + r.w and my >= r.y and my <= r.y + r.h
	local is_scroll_up = (data.event == Enum.EKeyEvent.EKeyEvent_SCROLL_UP)
		or (data.key == Enum.ButtonCode.KEY_MWHEELUP and data.event == Enum.EKeyEvent.EKeyEvent_KEY_DOWN)
	local is_scroll_down = (data.event == Enum.EKeyEvent.EKeyEvent_SCROLL_DOWN)
		or (data.key == Enum.ButtonCode.KEY_MWHEELDOWN and data.event == Enum.EKeyEvent.EKeyEvent_KEY_DOWN)
	if (is_scroll_up or is_scroll_down) and inside then
		if (u.max_scroll or 0) > 0 then
			u.scroll = H.clamp((u.scroll or 0) + (is_scroll_up and -42 or 42), 0, u.max_scroll)
		end
		return false
	end
	if data.event == Enum.EKeyEvent.EKeyEvent_KEY_DOWN and (u.max_scroll or 0) > 0 and (inside or not Heroes.GetLocal()) then
		if data.key == Enum.ButtonCode.KEY_UP or data.key == Enum.ButtonCode.KEY_DOWN
			or data.key == Enum.ButtonCode.KEY_PAGEUP or data.key == Enum.ButtonCode.KEY_PAGEDOWN then
			local kstep = (data.key == Enum.ButtonCode.KEY_UP) and -34 or (data.key == Enum.ButtonCode.KEY_DOWN) and 34
				or (data.key == Enum.ButtonCode.KEY_PAGEUP) and -140 or 140
			u.scroll = H.clamp((u.scroll or 0) + kstep, 0, u.max_scroll)
			return false
		end
	end
	if data.key ~= Enum.ButtonCode.KEY_MOUSE1 then return true end
	if data.event == Enum.EKeyEvent.EKeyEvent_KEY_DOWN then
		local sb = u.sb_rect
		if sb and (u.max_scroll or 0) > 0 and mx >= sb.x and mx <= sb.x + sb.w and my >= sb.y and my <= sb.y + sb.h then
			if my >= sb.th_y and my <= sb.th_y + sb.th_h then
				u.sb_drag = { grab = my - sb.th_y }
			else
				local new_ty = H.clamp(my - sb.th_h * 0.5, sb.trk_y0, sb.trk_y0 + sb.travel)
				u.scroll = H.clamp(((new_ty - sb.trk_y0) / sb.travel) * u.max_scroll, 0, u.max_scroll)
				u.sb_drag = { grab = sb.th_h * 0.5 }
			end
			u.mouse_down = true
			return false
		end
		if inside then u.mouse_down = true; return false end
		return true
	elseif data.event == Enum.EKeyEvent.EKeyEvent_KEY_UP then
		if u.sb_drag then u.sb_drag = nil; u.mouse_down = false; return false end
		if not u.mouse_down and not inside then return true end
		u.mouse_down = false
		if inside then
			for i = 1, #u.btns do
				local b = u.btns[i]
				if mx >= b.x and mx <= b.x + b.w and my >= b.y and my <= b.y + b.h then
					if b.id == "close" or b.id == "later" or b.id == "ok" then
						u.card_open = false
					elseif b.id == "skip" then
						if u.latest then H.upd_kv_set("upd_skip_ver", u.latest) end
						u.card_open = false
					elseif b.id == "update" then
						if u.latest then H.upd_install(u.latest, true) end
					elseif b.id == "reload" then
						if Engine and type(Engine.ReloadScriptSystem) == "function" then Engine.ReloadScriptSystem() end
					end
					break
				end
			end
			return false
		end
	end
	return true
end

if ui.upd_check then
	ui.upd_check:SetCallback(function() H.upd_check(true) end)
end
if ui.upd_changelog then
	ui.upd_changelog:SetCallback(function()
		local u = state.upd
		if u.card_open then u.card_open = false; return end
		local mode = u.pending_reload and "ready" or ((u.st == "avail") and "avail" or "whatsnew")
		H.upd_open_card(mode)
		if mode == "avail" or mode == "ready" then
			H.upd_fetch_changelog(u.latest, function(notes)
				if notes then u.remote_notes = notes; u.layout_cache = nil end
			end)
		else
			H.upd_fetch_remote_history()
		end
	end)
end
if ui.upd_reload then
	ui.upd_reload:SetCallback(function()
		if Engine and type(Engine.ReloadScriptSystem) == "function" then Engine.ReloadScriptSystem() end
	end)
end

-- ============================================================================
-- Umbrella API v2.0 Callbacks
-- ============================================================================
local script = {}

function script.OnScriptsLoaded()
	H.upd_dedup_on_load()
	H.upd_refresh_ui()
	H.sync_bind_hero_state(true)
	H.dbg("Loaded Primal Beast Pro " .. K.VERSION)
end

function script.OnUpdateEx()
	H.upd_tick()
end

function script.OnFrame()
	H.upd_tick()
	H.upd_draw_card()
end

function script.OnGameEnd()
	H.reset_state()
	H.sync_bind_hero_state(true)
end

function script.OnThemeUpdate()
	R.theme = nil
	R.theme_at = 0
end

function script.OnUnitInventoryUpdated()
	R.inv_badge_cache_at = -1
end

function script.OnUpdate()
	if not ui.enable:Get() then return end
	if not Engine.IsInGame() then
		if state.last_bind_hero_ok ~= true then
			H.sync_bind_hero_state(false)
		end
		return
	end
	local hero_ok = H.sync_bind_hero_state(false)
	local me = Heroes.GetLocal()
	if not me or not hero_ok then return end

	if not Entity.IsAlive(me) then
		state.pending_cast = nil
		state.pending_linken = nil
		state.locked_target = nil
		state.preview_target = nil
		state.onslaught_windup_at = 0
		state.onslaught_charge_at = 0
		state.onslaught_auto_target = nil
		state.onslaught_auto_pos = nil
		state.onslaught_auto_until = 0
		state.self_hp_hist = {}
		state.enemy_atk_on_me = {}
		state.last_soul_ring_at = -99
		state.was_in_combo = false
		state.was_in_escape = false
		return
	end

	if GameRules and type(GameRules.IsPaused) == "function" and GameRules.IsPaused() then
		return
	end

	local now = H.now()
	if state.last_game_time and (now + 5.0) < state.last_game_time then
		H.reset_state()
	end
	state.last_game_time = now

	H.update_enemies(me, now)
	H.update_self_hp_history(me, now)
	H.update_onslaught_tracker(me, now)
	if state.combo_ult_q_active and (not state.combo_ult_q_queued) and (not state.combo_ult_q_pending)
		and now > (state.combo_ult_q_until or 0)
		and H.get_onslaught_phase(me) == nil
		and not (state.pending_cast and state.pending_cast.id == "onslaught") then
		state.combo_ult_q_active = false
	end

	local input_blocked = Input.IsInputCaptured()
	local combo_std_down = (not input_blocked) and ui.combo_key:IsDown()
	local combo_q_down = (not input_blocked) and ui.combo_q_key:IsDown()
	local combo_down = combo_std_down or combo_q_down
	local onslaught_down = (not input_blocked) and ui.onslaught_key:IsDown()
	local escape_down = (not input_blocked) and ui.escape_key:IsDown()
	local wave_down = (not input_blocked) and ui.wave_clear_key:IsDown()

	if combo_down and not state.was_in_combo then
		state.pending_cast = nil
		state.pending_linken = nil
		state.was_in_combo = true
	elseif (not combo_down) and state.was_in_combo then
		state.was_in_combo = false
		if not escape_down then state.pending_cast = nil end
		state.pending_linken = nil
		state.locked_target = nil
		state.combo_ult_channel = false
		state.combo_ult_q_pending = false
		state.combo_ult_q_queued = false
		state.combo_ult_q_target = nil
		state.combo_post_ult_trample = false
		state.combo_force_q_opener = false
		state.onslaught_manual_cancel_until = 0
		state.pullback_active = false
		state.pullback_last_move_at = 0
		state.pullback_manual_until = 0
	end

	if escape_down and not state.was_in_escape then
		state.pending_linken = nil
		state.pending_cast = nil
		state.was_in_escape = true
	elseif (not escape_down) and state.was_in_escape then
		state.was_in_escape = false
	end

	-- 1. Escape mode (highest priority)
	if escape_down then
		H.run_auto_wand_faerie(me, now)
		H.run_escape(me, now)
		return
	end

	-- 2. Dedicated Onslaught Aim / Release key
	if onslaught_down then
		local target = H.select_target(me, true, now)
		local tr = target and state.enemies[target] or nil
		if H.get_onslaught_phase(me) ~= nil then
			H.run_smart_onslaught(me, target, tr, now, false, nil)
		elseif not H.is_pulverizing(me) then
			local ok_q, q_ent = H.can_cast_action(me, "onslaught", false)
			if ok_q and q_ent then
				local mp = Entity.GetAbsOrigin(me)
				local tp = (target and tr) and H.target_pos(target, tr) or Input.GetWorldCursorPos()
				if mp and tp then
					local base_pred = (target and tr) and (H.predict_enemy_pos(target, 0.35, now) or tp) or tp
					local pred = base_pred
					if target and tr then
						pred = H.onslaught_multi_line_aim(me, mp, target, base_pred, tp, 190, 1200, false, now)
					end
					local sent, sent_ent, used_pos = H.cast_order(me, "onslaught", nil, pred, true)
					if sent then H.begin_pending_cast(me, "onslaught", sent_ent, target, used_pos, now) end
				end
			elseif (now - state.last_move_at) >= 0.10 and H.queue_len() < 2 then
				local cp = Input.GetWorldCursorPos()
				if cp then NPC.MoveTo(me, cp, false, false, false, false, K.ORDER_ID, false); state.last_move_at = now end
			end
		end
		return
	end

	-- 3. Wave Clear / Jungle Trample key
	if wave_down then
		H.run_wave_clear(me, now)
		return
	end

	H.run_auto_wand_faerie(me, now)

	-- 5. Full Combo key (main opener or dedicated Q-first bind)
	if combo_down then
		state.combo_force_q_opener = combo_q_down
		local target = H.select_target(me, true, now)
		H.run_combo(me, target, now)
		return
	end
	state.combo_force_q_opener = false

	-- 6. Passive state: continue steering/releasing manual or passive KS/Interrupt Onslaught if active!
	state.locked_target = nil
	local preview = H.select_target(me, false, now)
	if H.get_onslaught_phase(me) ~= nil and not H.is_manual_paused(now) then
		local ons_tgt = preview
		local fog_aim = nil
		if now <= (state.onslaught_auto_until or 0) then
			if state.onslaught_auto_target and state.enemies[state.onslaught_auto_target] then
				local atr = state.enemies[state.onslaught_auto_target]
				if atr and atr.alive and not atr.dormant then
					ons_tgt = state.onslaught_auto_target
				end
			end
			if (not ons_tgt or (state.enemies[ons_tgt] and state.enemies[ons_tgt].dormant)) and state.onslaught_auto_pos then
				ons_tgt = nil
				fog_aim = state.onslaught_auto_pos
			end
		end
		local ptr = ons_tgt and state.enemies[ons_tgt] or nil
		H.run_smart_onslaught(me, ons_tgt, ptr, now, false, fog_aim)
		return
	end

	if H.is_stealth_protected(me, now) then return end

	if not H.is_manual_paused(now) then
		if H.run_auto_interrupt(me, now) then return end
		if H.run_auto_ks(me, now) then return end
		if ui.combo_abilities:Get(K.SPELLS.uproar.menu) or ui.auto_uproar:Get() then
			if H.run_smart_uproar(me, now, false, false) then return end
		end
		if H.try_self_items(me, now, false) then return end
		if H.try_neutral_saves(me, false, now) then return end
	end
end

function script.OnDraw()
	if not ui.enable:Get() then return end
	local me = H.get_me()
	if not me then return end

	H.check_builtin_conflict()
	R.ensure_fonts()
	local scr = Render.ScreenSize()
	local now = H.now()
	R.draw_world_visuals(me, scr, now)
	R.draw_onslaught_cancel_btn(me, scr, now)
	R.draw_inventory_badges(me, scr, now)
	R.draw_builtin_warning(scr)
end

function script.OnKeyEvent(data)
	if H.upd_on_key(data) == false then return false end
	if not ui.enable:Get() then return true end
	if not data or data.key ~= Enum.ButtonCode.KEY_MOUSE1 then return true end

	local mx, my = Input.GetCursorPos()
	if data.event == Enum.EKeyEvent.EKeyEvent_KEY_DOWN and not Menu.Opened() then
		local ch = R.onslaught_cancel_hit
		if ch and ui.combo_onslaught_cancel_btn and ui.combo_onslaught_cancel_btn:Get()
			and ((mx - ch.cx) * (mx - ch.cx) + (my - ch.cy) * (my - ch.cy)) <= (ch.r * ch.r) then
			local me = H.get_me()
			if me then
				local ons_active = (H.get_onslaught_phase(me) ~= nil)
				if not ons_active then
					local rel_ent = H.get_action_entity(me, "release")
					if rel_ent and not Ability.IsHidden(rel_ent) then
						ons_active = true
					end
				end
				if ons_active then
					H.issue_onslaught_stop(me)
					state.pending_cast = nil
					state.combo_ult_q_pending = false
					state.combo_ult_q_queued = false
					state.combo_ult_q_active = false
					state.onslaught_auto_until = 0
					state.onslaught_manual_cancel_until = H.now() + 1.20
					state.last_manual_t = H.now()
					H.dbg("Onslaught Cancel Button clicked")
					return false
				end
			end
		end
		if #R.badge_hits > 0 then
			for i = 1, #R.badge_hits do
				local b = R.badge_hits[i]
				if mx >= b.x and mx <= (b.x + b.w) and my >= b.y and my <= (b.y + b.h) then
					H.toggle_hud_item(b.id, b.kind)
					return false
				end
			end
		end
	end
	return true
end

function script.OnPrepareUnitOrders(data)
	if not ui.enable:Get() or not data then return true end
	if data.identifier == K.ORDER_ID then return true end

	local me = H.get_me()
	if not me then return true end
	if not H.is_order_for_me(me, data) then return true end

	local now = H.now()
	local ord = data.order
	if ord == Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_POSITION
		or ord == Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_TARGET
		or ord == Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_NO_TARGET then
		state.last_manual_t = now
		state.pullback_manual_until = now + 1.50
		if data.ability and Ability.GetName(data.ability) == "item_soul_ring" then
			state.last_soul_ring_at = now
		end
	elseif ord == Enum.UnitOrder.DOTA_UNIT_ORDER_MOVE_TO_POSITION
		or ord == Enum.UnitOrder.DOTA_UNIT_ORDER_MOVE_TO_TARGET
		or ord == Enum.UnitOrder.DOTA_UNIT_ORDER_ATTACK_MOVE
		or ord == Enum.UnitOrder.DOTA_UNIT_ORDER_ATTACK_TARGET
		or ord == Enum.UnitOrder.DOTA_UNIT_ORDER_STOP
		or (Enum.UnitOrder.DOTA_UNIT_ORDER_HOLD_POSITION and ord == Enum.UnitOrder.DOTA_UNIT_ORDER_HOLD_POSITION) then
		state.pullback_manual_until = now + 1.50
	end

	-- Protect active Pulverize channel from accidental manual movement/attack clicks while holding Combo
	if ui.protect_pulverize:Get() and (ui.combo_key:IsDown() or ui.combo_q_key:IsDown()) and H.is_pulverizing(me) then
		if ord == Enum.UnitOrder.DOTA_UNIT_ORDER_MOVE_TO_POSITION
			or ord == Enum.UnitOrder.DOTA_UNIT_ORDER_MOVE_TO_TARGET
			or ord == Enum.UnitOrder.DOTA_UNIT_ORDER_ATTACK_MOVE
			or ord == Enum.UnitOrder.DOTA_UNIT_ORDER_ATTACK_TARGET then
			return false
		end
	end
	return true
end

function script.OnProjectile(data)
	if not ui.enable:Get() or not data then return end
	local me = H.get_me()
	if not me then return end
	if data.isAttack and H.same_entity(data.source, me) then
		if (not state.last_atk_target) or H.same_entity(data.target, state.last_atk_target) or (not NPC.IsAttacking(me)) then
			state.last_atk_launch_at = H.now()
		end
	elseif data.isAttack and H.same_entity(data.target, me) and data.source then
		state.enemy_atk_on_me = state.enemy_atk_on_me or {}
		state.enemy_atk_on_me[data.source] = H.now()
	end
end

function script.OnParticleCreate(data)
	if not ui.enable:Get() or not data or not data.index then return end
	if not (ui.auto_interrupt:Get() and ui.interrupt_tp:Get() and ui.interrupt_tp_fog and ui.interrupt_tp_fog:Get()) then
		return
	end
	local fn = data.fullName or data.name
	if not fn or fn == "" then return end
	local lfn = tostring(fn):lower()
	local is_tp_end = (lfn:find("teleport_end", 1, true) ~= nil) or (lfn:find("courier", 1, true) ~= nil)
	local is_tp_start = (not is_tp_end) and (
		(lfn:find("teleport_start", 1, true) ~= nil)
		or (lfn:find("furion_teleport", 1, true) ~= nil and lfn:find("end", 1, true) == nil and lfn:find("finish", 1, true) == nil)
	)
	if not is_tp_start then return end

	local me = H.get_me()
	if not me then return end
	local ent = data.entity or data.entityForModifiers
	if ent and Entity.IsEntity(ent) and Entity.IsSameTeam(me, ent) then return end

	local now = H.now()
	local rec = {
		pos = nil,
		hero = (ent and Entity.IsEntity(ent) and Entity.IsHero(ent)) and ent or nil,
		created_at = now,
		end_at = now + 3.0,
		fired_until = 0,
	}
	if not H.set_fog_tp_pos(rec, data.position) and ent and Entity.IsEntity(ent) then
		H.set_fog_tp_pos(rec, Entity.GetAbsOrigin(ent))
	end
	state.fog_tp_starts[data.index] = rec
end

function script.OnParticleUpdate(data)
	if not data or data.controlPoint ~= 0 or not data.position or not data.index then return end
	local rec = state.fog_tp_starts[data.index]
	if rec and not rec.pos then
		H.set_fog_tp_pos(rec, data.position)
	end
end

function script.OnParticleUpdateFallback(data)
	if not data or data.controlPoint ~= 0 or not data.position or not data.index then return end
	local rec = state.fog_tp_starts[data.index]
	if rec and not rec.pos then
		H.set_fog_tp_pos(rec, data.position)
	end
end

function script.OnParticleUpdateEntity(data)
	if not data or not data.index then return end
	local rec = state.fog_tp_starts[data.index]
	if not rec then return end
	local me = H.get_me()
	if not me then return end
	local ent = data.entity
	if ent and Entity.IsEntity(ent) then
		if Entity.IsSameTeam(me, ent) then
			state.fog_tp_starts[data.index] = nil
			return
		end
		if Entity.IsHero(ent) and not rec.hero then
			rec.hero = ent
		end
	end
	if data.position and not rec.pos then
		H.set_fog_tp_pos(rec, data.position)
	end
end

function script.OnParticleDestroy(data)
	if not data or not data.index then return end
	state.fog_tp_starts[data.index] = nil
end

function H.migrate_tools_110()
	if H.upd_kv_get("mig_pb_110", "") == "1" then return end
	if ui.escape_items and type(ui.escape_items.Set) == "function" then
		for _, id in ipairs({ "blink", "flicker", "psychic_headband", "idol_of_screeauk" }) do
			if K.ITEMS[id] and K.ITEMS[id].menu then
				ui.escape_items:Set(K.ITEMS[id].menu, true)
			end
		end
	end
	if ui.ks_tools and type(ui.ks_tools.Set) == "function" then
		if K.SPELLS.uproar and K.SPELLS.uproar.menu then
			ui.ks_tools:Set(K.SPELLS.uproar.menu, true)
		end
		if K.SPELLS.pulverize and K.SPELLS.pulverize.menu then
			ui.ks_tools:Set(K.SPELLS.pulverize.menu, true)
		end
	end
	H.upd_kv_set("mig_pb_110", "1")
end

H.migrate_tools_110()

return script
