class_name JobData
## The aquariums customers want built for them.

## Aquariums built to order. likes: product ids that fit what they describe, per part.
const BRIEFS := [
	{"title": "Spooky tank", "text": "My son loves Halloween. Could you make something spooky? Black at the bottom, bones, dark plants. It has to fit on his little desk.",
		"tank": ["kit_10"], "ground": ["gravel_black"], "decor": ["decor_skull"], "plant": ["plant_java_moss", "plant_crypt", "plant_java_fern"]},
	{"title": "River bank", "text": "I grew up by a river. I'd love a big tank with brown gravel, real wood, and plants waving in the current.",
		"tank": ["kit_29"], "ground": ["gravel_natural"], "decor": ["decor_driftwood", "decor_log"], "plant": ["plant_vallisneria", "plant_amazon_sword", "plant_java_fern"]},
	{"title": "Pirate cove", "text": "Pirates! White sand, treasure or a wreck, and a couple of leafy plants. The big one, please, it's for our restaurant.",
		"tank": ["kit_29"], "ground": ["gravel_white"], "decor": ["decor_chest", "decor_shipwreck"], "plant": ["plant_vallisneria", "plant_water_wisteria", "plant_amazon_sword"]},
	{"title": "Princess castle", "text": "It's my girl's birthday. Pink, pink, pink! And a castle. Maybe those fluffy round plants. Small enough for her shelf.",
		"tank": ["kit_10"], "ground": ["gravel_pink"], "decor": ["decor_castle"], "plant": ["plant_moss_ball", "plant_java_moss"]},
	{"title": "Low-care office", "text": "It's for my office and there's hardly any light. Small, dark sand, some rock, and plants that survive me.",
		"tank": ["kit_10"], "ground": ["gravel_black"], "decor": ["decor_rock_cave", "decor_lava_rock"], "plant": ["plant_anubias", "plant_java_fern", "plant_java_moss"]},
	{"title": "Sunken temple", "text": "I teach history. Can you do ancient ruins on pale sand, with tall green plants growing around them? As big as you can.",
		"tank": ["kit_29", "kit_75"], "ground": ["gravel_white"], "decor": ["decor_ruins"], "plant": ["plant_vallisneria", "plant_amazon_sword", "plant_hornwort"]},
	{"title": "Deep blue sea", "text": "Make it look like the deep sea: blue at the bottom and a diver down there. Tall plants like seaweed. It goes on the kitchen counter, so keep it small.",
		"tank": ["kit_10"], "ground": ["gravel_blue"], "decor": ["decor_diver"], "plant": ["plant_vallisneria", "plant_hornwort"]},
	{"title": "Lost island", "text": "A tropical island after an eruption! Volcano, black sand, jungle all over. We have a big empty wall for it.",
		"tank": ["kit_29", "kit_75"], "ground": ["gravel_black"], "decor": ["decor_volcano"], "plant": ["plant_amazon_sword", "plant_water_wisteria", "plant_java_fern"]},
	{"title": "Beach hut", "text": "I miss Hawaii. A little tank with white sand and a coconut, and something bushy and green.",
		"tank": ["kit_10"], "ground": ["gravel_white"], "decor": ["decor_coconut"], "plant": ["plant_water_wisteria", "plant_hornwort", "plant_crypt"]},
]

const NAMES := ["Marcy", "Dave", "Tasha", "Mr. Kim", "Rosa", "Greg", "Ms. Patel", "Leo", "Dana", "Walt", "Priya", "Ines", "Coach Bill",
	"Nadia", "Theo", "Mrs. Ortiz"]

## The parts of an aquarium built to order, in the order they go in: [key in the brief, title, product ids to pick from]
const PARTS := [
	["tank", "Tank"], ["ground", "Bottom"], ["decor", "Decoration"], ["plant", "Plant"], ["plant", "Second plant"], ["care", "Water care"],
]
const CARE := ["conditioner", "bacteria"]

static func options(part: int) -> Array:
	match PARTS[part][0]:
		"tank":
			return ["kit_10", "kit_29", "kit_75"]
		"ground":
			return ["gravel_natural", "gravel_black", "gravel_white", "gravel_pink", "gravel_blue", "aqua_soil"]
		"care":
			return CARE
		"decor":
			return Data.DECOR.keys().map(func(k): return "decor_" + k).filter(func(k): return not k in ["decor_live_rock", "decor_reef_pillar", "decor_reef_rubble"])
	return Data.PLANTS.keys().filter(func(k): return not Data.PLANTS[k].salt).map(func(k): return "plant_" + k)
