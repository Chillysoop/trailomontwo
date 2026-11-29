class_name Hints
extends RefCounted
## Short prompts shown the first time each system matters, instead of asking a new player to
## read it all up front. Each shows once per player (Settings remembers which were seen).
##
##   var id := Hints.due(crossing, Settings.hints_seen)   # "" when there's nothing to say
##   Hints.text(id)                                       # Rich markup: title and body

const LOW_DAYS := 4.0
const TIRED := 50.0
const FROST_SOON := 6

## In the order they are checked: the most urgent first.
const ORDER: Array[String] = ["water", "food", "wagon", "ko", "tired", "heavy", "frost", "levels", "morale"]

const TEXT := {
	"water": ["{i:water} Running low on water",
		"Water runs out fast and ends the crossing. Buy it in the [b]Shop[/b] tab at a stop. Rain tops it up, heat drains it, and the number after the slash on the top bar is how many days it lasts."],
	"food": ["{i:food} Running low on food",
		"Buy food in the [b]Shop[/b] tab, or open the [b]Camp[/b] tab at a stop to [b]Hunt[/b] or [b]Forage[/b] for a day. The ration button on the top bar stretches what you have."],
	"wagon": ["{i:wagon} The wagon is wearing out",
		"Wear builds every day on the road, faster when the wagon is heavy or the pace is hard. Past the warning mark it can break down. [b]Repair[/b] in the [b]Camp[/b] tab at a stop, and carry a spare axle."],
	"ko": ["{i:ko} A Trailomon is knocked out",
		"It can't fight until it wakes. [b]Rest a day[/b] in the [b]Camp[/b] tab at a stop, or pay a town healer."],
	"tired": ["{i:tired} Your haulers are tired",
		"Trailomon in harness add their pull to the wagon but tire every day, and a tired Trailomon fights worse. Rest a day, slow the pace, or unhitch one in the [b]Camp[/b] tab before a big fight."],
	"heavy": ["{i:weight} The wagon is heavy for the roads ahead",
		"Steep roads need more pull. If a road says the wagon is too heavy, harness another hauler or lighten the load in the [b]Camp[/b] tab. Cargo pays on arrival, so drop it last."],
	"frost": ["{i:frost} The frost is coming",
		"The days left before the frost are on the top bar. After it comes, every day is harder on your traveller. A hard pace or a shorter road gets you there sooner."],
	"levels": ["{i:xp} Level ups are waiting",
		"Open [b]Companions[/b] on the top bar to pick each upgrade: a stat boost or a new move. Nothing applies until you choose."],
	"morale": ["{i:morale} Morale is low",
		"A gloomy crew fares worse in events. Cook a meal or sit by the campfire in the [b]Camp[/b] tab, win a fight, or give them full rations."],
}


## The first unseen hint whose moment has come, or "".
static func due(e: Expedition, seen: Dictionary) -> String:
	if e == null or e.state == Expedition.State.FAILED or e.state == Expedition.State.ARRIVED:
		return ""
	for id in ORDER:
		if not seen.has(id) and _applies(id, e):
			return id
	return ""


static func text(id: String) -> String:
	var t: Array = TEXT.get(id, ["", ""])
	return "[b]%s[/b]\n%s" % [t[0], t[1]]


static func _applies(id: String, e: Expedition) -> bool:
	# While outfitting in the start town the wagon is still empty: nothing is "low" yet.
	var packing := e.outfitting()
	match id:
		"water":
			return not packing and e.days_of(e.water, e.daily_water()) <= LOW_DAYS
		"food":
			return not packing and e.days_of(e.provisions, e.daily_provisions()) <= LOW_DAYS
		"wagon":
			return e.wagon.wear >= Wagon.WARN_WEAR or e.wagon.integrity <= 50
		"ko":
			return e.roster.any(func(c): return not e.conscious(c))
		"tired":
			return e.haulers.any(func(c): return float(e.fatigue.get(c, 0.0)) >= TIRED)
		"heavy":
			return not packing and e.load_weight() > e.load_limit(Expedition.MOUNTAIN_FACTOR)
		"frost":
			return e.frost_day > 0 and e.frost_left() <= FROST_SOON
		"levels":
			return e.pending_count() > 0
		"morale":
			return e.morale <= 30
	return false
