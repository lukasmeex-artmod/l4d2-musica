meatwall_Meatwall <- 
{
	globals =
	{
		allowed_map = false
	}
	settings =
	{
		Meatwall_chance = 10,        
		Meatwall_health = 50000,     
		Meatwall_speed = 0.60,
		conversion_delay = 0.0, // fixed, not loaded from EMS
	}

	function IsAllowedMap()
	{
		local map = Director.GetMapName().tolower();

		// ❌ Bloquear explícitamente el Map 1 de The Sacrifice (c7m1_docks)
		if (map == "c7m1_docks") return false;

		// Todas las campañas oficiales de L4D2
		if (map.find("c1m") == 0) return true;   // Dead Center
		if (map.find("c2m") == 0) return true;   // Dark Carnival
		if (map.find("c3m") == 0) return true;   // Swamp Fever
		if (map.find("c4m") == 0) return true;   // Hard Rain
		if (map.find("c5m") == 0) return true;   // The Parish
		if (map.find("c7m") == 0) return true;   // The Sacrifice (resto de mapas)
		if (map.find("c12m") == 0) return true;  // Blood Harvest
		if (map.find("c13m") == 0) return true;  // Cold Stream

		// Campañas oficiales que NO queremos
		local officialPrefixes =
		[
			"c6m",   // The Passing
			"c8m",   // No Mercy
			"c9m",   // Crash Course
			"c10m",  // Death Toll
			"c11m",  // Dead Air
		];

		foreach (prefix in officialPrefixes)
		{
			if (map.find(prefix) == 0)
				return false;
		}

		// Todo lo demás se considera campaña custom
		return true;
	}

	function OnGameEvent_round_start(params)
	{
		globals.allowed_map = IsAllowedMap();

		// --- PRECARGA DE MODELOS Y SONIDOS ---
		local meatwall_sounds = [
			"unused/meatwall_introduction.wav",
		]
		foreach (file in meatwall_sounds)
		{
			if (!IsSoundPrecached(file))
			{
				PrecacheSound(file)
			}
		}

		if (!IsModelPrecached("models/infected/meatwall2.mdl"))
		{
			PrecacheModel("models/infected/meatwall2.mdl")
		}

		if (Entities.FindByName(null, "custom_Meatwall_soundtarget") == null)
		{
			SpawnEntityFromTable("info_target", {targetname = "custom_Meatwall_soundtarget"})
		}
	}

	function OnGameEvent_player_spawn(params)
	{
		if (!("userid" in params)) return;

		local player = GetPlayerFromUserID(params.userid);
		if (!player) return;

		if (player.GetZombieType() == 8 && globals.allowed_map && RandomInt(1, settings.Meatwall_chance) == 1 && IsPlayerABot(player))
		{
			EntFire("worldspawn", "RunScriptCode", 
				"DirectorScript.meatwall_Meatwall.CheckAndConvertMeatwall(" + player.GetEntityIndex() + ")", 
				settings.conversion_delay, null);
		}
	}

	function CheckAndConvertMeatwall(player_idx)
	{
		local player = EntIndexToHScript(player_idx);
		if (!player || !IsPlayerABot(player) || player.IsDead()) return;

		player.ValidateScriptScope();

		// ✅ Compatibility Check (same logic style)
		if (("is_merasmus" in player.GetScriptScope() && player.GetScriptScope()["is_merasmus"].tointeger() == 1)
			|| ("Isthesmackdown" in player.GetScriptScope() && player.GetScriptScope()["Isthesmackdown"].tointeger() == 1)
			|| ("Isworker" in player.GetScriptScope() && player.GetScriptScope()["Isworker"].tointeger() == 1)
			|| ("Isderscharfrichter" in player.GetScriptScope() && player.GetScriptScope()["Isderscharfrichter"].tointeger() == 1)
			|| ("is_tank_tank" in player.GetScriptScope() && player.GetScriptScope()["is_tank_tank"].tointeger() == 1)
			|| ("IsHaggard" in player.GetScriptScope() && player.GetScriptScope()["IsHaggard"].tointeger() == 1)
			|| ("Istankclown" in player.GetScriptScope() && player.GetScriptScope()["Istankclown"].tointeger() == 1)
			|| ("Isguzzler" in player.GetScriptScope() && player.GetScriptScope()["Isguzzler"].tointeger() == 1)
			|| ("IsRiotTank" in player.GetScriptScope() && player.GetScriptScope()["IsRiotTank"].tointeger() == 1)
			|| ("Iscrawler" in player.GetScriptScope() && player.GetScriptScope()["Iscrawler"].tointeger() == 1)
			|| ("Istanktentacle" in player.GetScriptScope() && player.GetScriptScope()["Istanktentacle"].tointeger() == 1)
			|| ("Istankconceptart" in player.GetScriptScope() && player.GetScriptScope()["Istankconceptart"].tointeger() == 1)
			|| ("IsMeatwall" in player.GetScriptScope() && player.GetScriptScope()["IsMeatwall"] == true))
		{
			return;
		}

		ConvertToMeatwall(player);
	}

	function ConvertToMeatwall(player)
	{
		// --- REPRODUCIR SONIDO DE APARICIÓN ---
		local soundTarget = Entities.FindByName(null, "custom_Meatwall_soundtarget")
		if (soundTarget)
		{
			EmitAmbientSoundOn("unused/meatwall_introduction.wav", 1.0, 0, 100, soundTarget)
		}

		player.SetMaxHealth(settings.Meatwall_health);
		player.SetHealth(settings.Meatwall_health);

		player.ValidateScriptScope();
		player.GetScriptScope()["IsMeatwall"] <- true;
		player.GetScriptScope()["smackdownvulnerable_to_fire"] <- false;

		NetProps.SetPropFloat(player, "m_flLaggedMovementValue", settings.Meatwall_speed);

		SetFakeClientConVarValue(player, "name", "Meatwall");
		player.SetModel("models/infected/meatwall2.mdl");

		// Fix animation flags
		NetProps.SetPropInt(player, "m_fFlags", NetProps.GetPropInt(player, "m_fFlags") & ~256);
		NetProps.SetPropIntArray(player, "m_NetGestureSequence", player.LookupSequence("ACT_RUN"), 6);
		NetProps.SetPropIntArray(player, "m_NetGestureActivity", player.LookupActivity("ACT_RUN"), 6);
		NetProps.SetPropFloatArray(player, "m_NetGestureStartTime", Time(), 6);

		//------------------------------------------------
		// Disable rock throwing
		//------------------------------------------------
		for (local rock; rock = Entities.FindByClassname(rock, "ability_throw"); )
		{
			local owner = NetProps.GetPropEntity(rock, "m_hOwnerEntity");

			if (owner == player)
			{
				NetProps.SetPropFloatArray(rock, "m_nextActivationTimer", 999999, 0);
				NetProps.SetPropFloatArray(rock, "m_nextActivationTimer", Time() + 999999, 1);
				NetProps.SetPropInt(rock, "m_hasBeenUsed", 1);
			}
		}

		printl("[Meatwall] Converted Tank #" + player.GetEntityIndex());
	}

	function OnGameEvent_player_death( params )
	{
		if ("userid" in params)
		{
			if (params.userid)
			{
				local player = GetPlayerFromUserID(params.userid)
				if (IsMeatwall(player))
				{
					// --- DETENER SONIDO DE INTRODUCCIÓN SI SIGUE REPRODUCIÉNDOSE ---
					local soundTarget = Entities.FindByName(null, "custom_Meatwall_soundtarget")
					if (soundTarget)
					{
						StopAmbientSoundOn("unused/meatwall_introduction.wav", soundTarget)
					}

					local origin = player.GetOrigin()

					// --- LÓGICA DE EXPLOSIÓN ORIGINAL (PIPE BOMB + COD SOUND) ---
					
					local explosion = SpawnEntityFromTable("env_explosion", {
						origin = origin,
						iMagnitude = 150,      // Daño en el centro
						iRadiusOverride = 1000, // Radio de la explosión
						FireSprite = "sprites/zeroglow_01.spr",
						RenderMode = 5
					})
					
					DoEntFire("!self", "Explode", "", 0, null, explosion)
					
					local particle = SpawnEntityFromTable("info_particle_system", {
						origin = origin, 
						angles = "0 0 0", 
						effect_name = "explosion_huge", // Partícula de Pipebomb
						start_active = 1
					})
					
					EntFire("worldspawn", "RunScriptCode", "EntIndexToHScript(" + particle.GetEntityIndex().tostring() + ").Kill()", 3, null)
					
					EmitAmbientSoundOn("ambient/explosions/explode_1.wav", 10, 120, RandomInt(95,105), soundTarget)

					// --- EFECTOS VISUALES Y SONOROS DE BOOMER AGREGADOS ---

					// 1. Dispersion de partículas de sangre de Boomer en 5 puntos
					local epicentro = origin + Vector(0, 0, 100);
					local offsets_particulas = [
						Vector(0,0,0), Vector(80,80,20), Vector(-80,-80,20), Vector(80,-80,20), Vector(-80,80,20)
					];
					
					foreach (offset in offsets_particulas)
					{
						local p_pos = epicentro + offset;
						local fx_sangre = SpawnEntityFromTable("info_particle_system", {
							origin = p_pos.x + " " + p_pos.y + " " + p_pos.z,
							effect_name = "boomer_explode", 
							start_active = "1"
						});
						if (fx_sangre && fx_sangre.IsValid()) DoEntFire("!self", "Kill", "", 3.5, null, fx_sangre);
					}

					// 2. Onda de choque visual y sonido de Boomer
					local fx_onda = SpawnEntityFromTable("info_particle_system", {
						origin = epicentro.x + " " + epicentro.y + " " + epicentro.z,
						effect_name = "weapon_pipebomb", 
						start_active = "1"
					});
					
					if (fx_onda && fx_onda.IsValid()) 
					{
						EmitAmbientSoundOn("player/boomer/explode/explo_medium_09.wav", 1.0, 95, 100, fx_onda);
						DoEntFire("!self", "Kill", "", 2.0, null, fx_onda);
					}

					// --- EVENTO DE PÁNICO Y LIMPIEZA FINAL ORIGINAL ---

					local director = Entities.FindByClassname(null, "info_director");

					if (director)
					{
						DoEntFire("!self", "ForcePanicEvent", "0", 0, null, director);
					}

					player.SetOrigin(Vector(-10000,-10000,-10000))
					player.Kill();
				}
			}
		}
	}

	function IsMeatwall(player)
	{
		if (!player) return false;
		player.ValidateScriptScope();
		return "IsMeatwall" in player.GetScriptScope();
	}

	function SetMeatwallChance(value)
	{
		settings.Meatwall_chance = value;
	}

	//------------------------------------------------
	// EMS SYSTEM (same structure as Bomber)
	//------------------------------------------------

	function GetEMSPath()
	{
		return "Meatwall/settings.cfg";
	}

	function SaveSettings()
	{
		local path = GetEMSPath();
		local data = "{";
		foreach (key, val in settings)
		{
			// don't save conversion_delay
			if (key == "conversion_delay") continue;
			data += "\n\t" + key + " = " + val.tostring() + ",";
		}
		data += "\n}";
		StringToFile(path, data);
		printl("[Meatwall EMS] Saved settings to " + path);
	}

	function LoadSettings()
	{
		local path = GetEMSPath();
		local content = FileToString(path);

		if (content == null)
		{
			printl("[Meatwall EMS] No settings file found, creating defaults...");
			SaveSettings();
			return;
		}

		try
		{
			local t = compilestring("return " + content)();
			foreach (k, v in t)
			{
				if (k in settings && k != "conversion_delay")
					settings[k] = v;
			}
			printl("[Meatwall EMS] Loaded settings from " + path);
		}
		catch (e)
		{
			printl("[Meatwall EMS] Error reading " + path + ": " + e.tostring());
			SaveSettings();
		}
	}
}

__CollectGameEventCallbacks(meatwall_Meatwall)
try { meatwall_Meatwall.LoadSettings(); } catch (e) { printl("[Meatwall EMS] Load failed: " + e.tostring()); }