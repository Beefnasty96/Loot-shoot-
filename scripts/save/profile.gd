class_name Profile
extends RefCounted
## One saved character: who they are, what they look like, what they carry and
## what's in their stash, and their record. Saved by Profiles as JSON.

const VERSION := 1

var id := ""                      ## File name (no extension).
var name := ""
var ironman := false              ## Permadeath: dying deletes the character.
var dead := false                 ## Kept only so an Ironman's death can be shown before the file goes.
var created := 0                  ## Unix time.
var last_played := 0
var appearance := Appearance.new()
var money := 0
var equipment := {}               ## SaveCodec.equipment_to(): what they wear and carry.
var stash := []                   ## SaveCodec.grid_to() per stash container (the stash house).
var stats := {missions = 0, extracts = 0, deaths = 0, kills = 0, bonuses = 0, duels = 0}
var skills := Skills.new()        ## Strength, stamina, agility, marksmanship: kept through a standard death.
var perks := Perks.new()          ## XP, level and perks: kept through a standard death too.
## The mission board on the laptop: [{type, seed, reward, leader_gun, bonus (MissionBonus id)}], rolled again after
## each mission.
var offers := []
## The laptop's duels: one job per size (1v1, 2v2, 3v3) and difficulty ([{... as offers, duel = "easy" | "hard" | "brutal", size}]), rolled with the board.
var duels := []
var crew := []                    ## The people you've hired for team duels (Crew).
var hires := []                   ## Who's looking for work right now (rolled with the board).
## The laptop's Zombies tab: {best = {<map type> = rounds survived}, runs, kills}.
var zombies := {best = {}, runs = 0, kills = 0}
## Set while out on a mission ({type, seed}). Still set when the game loads means
## the game was closed mid-mission: you didn't make it back (MIA).
var in_mission := {}
## The strip mall's shops: {pawn = {missions = <stats.missions when stocked>, stock = grid}}.
## A shop restocks after each mission.
var shops := {}
var truck_bed := {}               ## What's in the back of the truck (Truck Bed), SaveCodec.grid_to().
var insure := false               ## Insurance is switched on at the laptop (paid as each mission starts).
var insured := false              ## Paid: this mission's kit is covered.
var claims := []                  ## Items the insurance will pay out after the next mission.
var deliveries := []              ## Items waiting to be put in the stash when they next get home.


func to_dict() -> Dictionary:
	return {
		version = VERSION, id = id, name = name, ironman = ironman, dead = dead, created = created,
		last_played = last_played, appearance = SaveCodec.appearance_to(appearance), money = money,
		equipment = equipment, stash = stash, stats = stats, offers = offers, duels = duels, crew = crew, hires = hires, zombies = zombies, in_mission = in_mission,
		shops = shops, skills = skills.to_dict(), perks = perks.to_dict(),
		truck_bed = truck_bed, insure = insure, insured = insured, claims = claims, deliveries = deliveries,
	}


static func from_dict(d: Dictionary) -> Profile:
	var p := Profile.new()
	p.id = String(d.get("id", ""))
	p.name = String(d.get("name", "Unnamed"))
	p.ironman = bool(d.get("ironman", false))
	p.dead = bool(d.get("dead", false))
	p.created = int(d.get("created", 0))
	p.last_played = int(d.get("last_played", 0))
	p.appearance = SaveCodec.appearance_from(d.get("appearance", {}))
	p.money = int(d.get("money", 0))
	p.equipment = d.get("equipment", {})
	p.stash = d.get("stash", [])
	p.offers = d.get("offers", [])
	p.duels = d.get("duels", [])
	p.crew = d.get("crew", [])
	p.hires = d.get("hires", [])
	var zd: Dictionary = d.get("zombies", {})
	p.zombies = {best = {}, runs = int(zd.get("runs", 0)), kills = int(zd.get("kills", 0))}
	for k: String in (zd.get("best", {}) as Dictionary):
		p.zombies.best[k] = int(zd.best[k])
	p.in_mission = d.get("in_mission", {})
	p.shops = d.get("shops", {})
	p.skills = Skills.from_dict(d.get("skills", {}))
	var st: Dictionary = d.get("stats", {})
	for k: String in p.stats:
		p.stats[k] = int(st.get(k, 0))
	if d.has("perks"):
		p.perks = Perks.from_dict(d.perks)
	else:
		# Saved before there was XP: credit what the record shows (kills at a regular's
		# worth; each extraction as a tier 1 building cleared and got out of).
		p.perks.xp = int(p.stats.kills) * 20 + int(p.stats.extracts) * 300
	p.perks.ironman = p.ironman
	p.perks.extracts = int(p.stats.extracts)
	p.truck_bed = d.get("truck_bed", {})
	p.insure = bool(d.get("insure", false))
	p.insured = bool(d.get("insured", false))
	p.claims = d.get("claims", [])
	p.deliveries = d.get("deliveries", [])
	return p


## One line for the character list.
func summary() -> String:
	var parts := ["Ironman" if ironman else "Standard", "Level %d" % perks.level()]
	parts.append("%d missions, %d extracted" % [stats.missions, stats.extracts])
	if not ironman:
		parts.append("%d deaths" % stats.deaths)
	parts.append("$%d" % money)
	return "  |  ".join(parts)
