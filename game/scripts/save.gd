extends Node
## Progress and settings, stored in user://save.json.

const PATH := "user://save.json"
var data := {
	"stars": {}, "coins": 0, "rescued": 0, "upgrades": {}, "best": 0, "ended": false,
	"music": 0.7, "sfx": 0.9, "vibrate": true, "quality": 2,
}
var disabled := false # set by automated runs so they never touch real progress

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--auto"): disabled = true
	if disabled or not FileAccess.file_exists(PATH): return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if parsed is Dictionary:
		for k in data:
			if parsed.has(k) and (typeof(parsed[k]) == typeof(data[k]) or (parsed[k] is float and data[k] is int)):
				data[k] = int(parsed[k]) if data[k] is int else parsed[k]

func write() -> void:
	if disabled: return
	var f := FileAccess.open(PATH + ".tmp", FileAccess.WRITE)
	if f == null: return
	f.store_string(JSON.stringify(data))
	f.close()
	DirAccess.rename_absolute(PATH + ".tmp", PATH)

func stars(i: int) -> int:
	return int(data.stars.get(str(i), 0))

func unlocked(i: int) -> bool:
	return i == 0 or stars(i - 1) > 0

func next_level() -> int:
	for i in Levels.LIST.size():
		if stars(i) == 0: return i
	return Levels.LIST.size() - 1

## Returns the coins earned.
func finish_level(i: int, star_count: int, crew: int) -> int:
	var gained := star_count - stars(i)
	var earned := crew + maxi(0, gained) * 10
	data.stars[str(i)] = maxi(star_count, stars(i))
	data.coins += earned
	data.rescued += crew
	write()
	return earned

func upgrade(id: String) -> int:
	return int(data.upgrades.get(id, 0))

func buy(id: String) -> bool:
	var costs: Array = Levels.UPGRADES[id].costs
	var lv := upgrade(id)
	if lv >= costs.size() or data.coins < costs[lv]: return false
	data.coins -= int(costs[lv])
	data.upgrades[id] = lv + 1
	write()
	return true
