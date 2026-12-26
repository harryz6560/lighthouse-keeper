class_name Levels
extends RefCounted
## rocks/reefs/bars/whirls: [x, z, radius].  spawns: [time, type, x, z, toward_x, toward_z]
## reefs are invisible until lightning or the beam finds them.

const UPGRADES := {
	"lens": {"name": "Wider Lens", "desc": "A broader pool of light to gather ships in.", "costs": [40, 90, 160]},
	"oil": {"name": "Clear-Burning Oil", "desc": "The beam reaches further through fog.", "costs": [30, 70, 130]},
	"red": {"name": "Crimson Filter", "desc": "Turn the light red and ships within it hold still.", "costs": [60, 140]},
	"buoy": {"name": "Lantern Buoy", "desc": "Set a second, smaller light adrift for a short while.", "costs": [80, 170]},
}

const LIST: Array[Dictionary] = [
	{
		"name": "First Watch",
		"story": "The old keeper left no note. Only a lit stove, a warm kettle, and the lamp still turning.\n\nThe village says no one has tended this light in forty years.",
		"hint": "Drag to move the light. Ships inside it steer toward its centre, so lead them to the harbour lanterns.",
		"rocks": [[2, -13, 2.2]],
		"spawns": [[1, "fishing", 0, -34, 0, 0], [15, "fishing", -24, -34, -6, 0], [30, "fishing", 34, -22, 0, -14]],
		"rain": 0.0, "fog": 0.1, "storm": 0.0, "max_lost": 2,
	},
	{
		"name": "Let Them Drift",
		"story": "Maren, who mends nets on the quay, brought bread.\n\n\"You can't hold them all at once,\" she said. \"Set them right, then trust them.\"",
		"hint": "A ship in the dark keeps its last heading. Point one toward safety, then go and help another.",
		"rocks": [[-6, -14, 2.4], [9, -11, 2.0], [22, -8, 2.2]],
		"spawns": [[1, "fishing", -20, -36, -2, -6], [5, "fishing", 24, -36, 10, -12], [22, "fishing", 36, -18, 0, -14], [28, "fishing", -36, -24, 0, -14], [44, "fishing", 4, -38, 10, -10]],
		"rain": 0.15, "fog": 0.15, "storm": 0.0,
	},
	{
		"name": "Iron and Coal",
		"story": "The first steamer in a generation. Her captain wept on the pier.\n\n\"We saw your light,\" he said. \"We thought it was the old story.\"",
		"hint": "Steamers answer slowly. Begin their turns early.",
		"rocks": [[0, -20, 2.4], [-14, -11, 2.2], [15, -14, 2.6]],
		"spawns": [[1, "cargo", -10, -38, -2, -16], [16, "fishing", 36, -26, 6, -18], [26, "cargo", 34, -34, 14, -14], [42, "fishing", -36, -14, -10, -10], [54, "cargo", 6, -38, 1, -20]],
		"rain": 0.3, "fog": 0.2, "storm": 0.0,
	},
	{
		"name": "The Shallows",
		"story": "At low tide the bones of a pier show through the sand. Someone burned it.\n\nMaren will not say who.",
		"hint": "Sandbars slow a ship to a crawl. Use them to buy time.",
		"rocks": [[-3, -10, 2.0], [20, -20, 2.4], [-20, -20, 2.2], [3, -27, 1.8]],
		"bars": [[8, -17, 4.5], [-12, -15, 4.0]],
		"spawns": [[1, "fishing", 12, -38, 7, -16], [7, "cargo", -36, -26, -18, -19], [22, "fishing", 36, -12, 10, -12], [32, "cargo", 26, -38, 20, -20], [44, "fishing", -8, -38, -3, -10], [56, "fishing", -36, -10, -8, -14]],
		"rain": 0.35, "fog": 0.3, "storm": 0.0,
	},
	{
		"name": "Black Sails",
		"story": "They came flying no colours. Wreckers, who once lived on what the dark brought ashore.\n\nA working lighthouse is bad for their trade.",
		"hint": "Wreckers make for the harbour. Lead them onto the rocks instead.",
		"rocks": [[-8, -18, 2.6], [10, -15, 2.6], [0, -6, 1.9], [24, -12, 2.2]],
		"spawns": [[1, "pirate", 2, -38, 4, -10], [20, "fishing", -36, -20, -8, -16], [30, "pirate", 36, -28, 12, -8], [48, "cargo", -14, -38, -9, -18], [62, "fishing", 36, -16, 20, -12]],
		"rain": 0.4, "fog": 0.25, "storm": 0.3, "max_lost": 2,
	},
	{
		"name": "What the Lightning Shows",
		"story": "In the lamp room, beneath the paint, a line scratched into the brass:\n\nWE PUT IT OUT. GOD FORGIVE US, WE PUT IT OUT.",
		"hint": "Reefs hide below the surface. Watch for them when lightning strikes, or sweep the beam across.",
		"rocks": [[-12, -22, 2.4], [18, -18, 2.4]],
		"reefs": [[2, -14, 2.2], [-6, -8, 1.8], [12, -7, 1.7]],
		"spawns": [[2, "fishing", 3, -38, 2, -14], [14, "fishing", -36, -18, -6, -10], [24, "cargo", 36, -30, 18, -18], [40, "fishing", 36, -10, 14, -8], [52, "cargo", -20, -38, -8, -10]],
		"rain": 0.7, "fog": 0.25, "storm": 0.9,
	},
	{
		"name": "The Turning Water",
		"story": "\"It started the year the Halcyon went down,\" Maren said at last. \"The storms. The water going round.\n\n\"As if something out there were still looking for the way in.\"",
		"hint": "Whirlpools drag ships round and under. Skirt the edge, or steer hard away.",
		"rocks": [[-18, -14, 2.4], [20, -10, 2.2], [14, -26, 2.2]],
		"whirls": [[-1, -17, 6.5]],
		"spawns": [[1, "fishing", -14, -38, -6, -18], [14, "fishing", 36, -22, 4, -16], [26, "cargo", 24, -38, 13, -22], [42, "pirate", -36, -26, -4, -12], [58, "fishing", 0, -38, 0, -18]],
		"rain": 0.6, "fog": 0.3, "storm": 0.5,
	},
	{
		"name": "Blind Fog",
		"story": "Forty years ago the village was starving. One dark night they put out the lamp, and waited on the beach with hooks and carts.\n\nThe ship that came was not a merchant.",
		"hint": "Fog shortens the beam. Ships far out are beyond your help, so be ready when they come near.",
		"rocks": [[-6, -12, 2.2], [8, -16, 2.2], [22, -14, 2.2], [-22, -10, 2.2]],
		"bars": [[2, -8, 3.2]],
		"reach": 33.0,
		"spawns": [[1, "fishing", 0, -38, 1, -8], [14, "cargo", -36, -20, -14, -16], [28, "fishing", 36, -22, 14, -13], [42, "fishing", 16, -38, 13, -10], [56, "cargo", -10, -38, 1, -8]],
		"rain": 0.2, "fog": 1.0, "storm": 0.0,
	},
	{
		"name": "The Long Convoy",
		"story": "She was carrying the village's own children home from the mainland school.\n\nMaren had been too ill to travel with them. She was nine.",
		"hint": "Many ships tonight. Keep them apart.",
		"rocks": [[-10, -16, 2.4], [4, -20, 2.2], [18, -14, 2.4], [-2, -7, 1.7]],
		"bars": [[11, -22, 4.0]],
		"spawns": [[1, "fishing", -16, -38, -10, -16], [6, "fishing", 12, -38, 11, -22], [16, "cargo", 36, -26, 18, -14], [26, "fishing", -36, -22, -10, -18], [36, "fishing", 0, -38, 3, -20], [46, "cargo", -36, -30, -4, -22], [58, "fishing", 36, -14, 18, -12], [66, "fishing", 22, -38, 18, -16]],
		"rain": 0.5, "fog": 0.3, "storm": 0.4,
	},
	{
		"name": "Wreckers' Moon",
		"story": "The wreckers' sons still sail. They came for the lamp tonight, all of them.\n\nThe whole village stood on the quay with lanterns, facing the sea.",
		"hint": "Protect the harbour.",
		"rocks": [[-9, -13, 2.6], [6, -12, 2.4], [20, -19, 2.6], [-20, -24, 2.4], [2, -26, 2.2]],
		"spawns": [[1, "pirate", -12, -38, 0, -10], [16, "fishing", 36, -20, 8, -12], [26, "pirate", 36, -32, 14, -8], [42, "cargo", -36, -16, -10, -12], [54, "pirate", 10, -38, 8, -6], [72, "fishing", -36, -30, -12, -18], [80, "pirate", 36, -14, 12, 0]],
		"rain": 0.4, "fog": 0.3, "storm": 0.7,
	},
	{
		"name": "Eye of the Storm",
		"story": "The sea is higher than anyone remembers. Every lantern in the village is lit.\n\n\"She's close,\" Maren said. \"She's been trying to come in for forty years. Keep it burning.\"",
		"hint": "Everything the sea has, all at once.",
		"rocks": [[-16, -16, 2.4], [16, -12, 2.2], [24, -24, 2.4]],
		"reefs": [[-4, -9, 1.8], [8, -24, 2.0]],
		"whirls": [[3, -16, 5.5]],
		"reach": 46.0,
		"spawns": [[1, "fishing", -10, -38, -2, -18], [14, "cargo", 36, -30, 20, -18], [28, "pirate", -36, -22, -4, -14], [42, "fishing", 14, -38, 8, -24], [54, "fishing", 36, -16, 16, -13], [66, "cargo", -22, -38, -14, -18]],
		"rain": 1.0, "fog": 0.55, "storm": 1.0,
	},
	{
		"name": "The Halcyon",
		"story": "Out past the reef, in the dark, a ship's bell.\n\nForty years late. Bring them home.",
		"hint": "She can only be seen in the light. Do not lose her.",
		"rocks": [[-10, -20, 2.6], [6, -22, 2.4], [18, -12, 2.4], [-4, -9, 2.0]],
		"whirls": [[-22, -14, 5.0]],
		"spawns": [[1, "fishing", 36, -24, 18, -16], [10, "fishing", -14, -38, -10, -20], [26, "ghost", 1, -38, 6, -22]],
		"rain": 0.8, "fog": 0.5, "storm": 0.8, "finale": true,
	},
]

const EPILOGUE := "She came in at first light, and when the sun touched her there was only mist, and the sound of children laughing on the quay.\n\nMaren stood a long time at the water's edge.\n\nThe storms did not come back. The lamp is still lit, every night."

static func endless() -> Dictionary:
	return {
		"name": "The Long Night",
		"story": "No dawn, no harbour bell to end the watch.\n\nHow many can you bring in?",
		"hint": "Three losses end the watch.",
		"rocks": [[-9, -16, 2.4], [7, -14, 2.4], [20, -20, 2.4], [-21, -22, 2.2]],
		"bars": [[-2, -25, 4.0]],
		"spawns": [], "endless": true,
		"rain": 0.6, "fog": 0.3, "storm": 0.6,
	}
