class_name JobData
## What customers ask: questions at the shelves, and the aquariums they want built for them.

## [question, right answers, wrong answers, why]. One right answer that is on sale here is offered next to two wrong ones.
const QUESTIONS := [
	["There's green slime all over the inside of my glass. What takes it off?", ["algae_scraper"], ["net", "gravel_vac", "flakes", "heater_50"], "A scraper takes algae off glass in minutes."],
	["What fish cleans algae and won't outgrow my 29 gallon tank?", ["pleco", "otocinclus"], ["fancy_goldfish", "neon_tetra", "betta", "comet"], "It spends its day grazing algae off the glass and wood."],
	["My fish are covered in little white spots! Help!", ["medicine"], ["plant_fert", "flakes", "bacteria", "algae_wafers"], "White spots mean ich. Medicine cures it if you start early."],
	["I'm filling my tank from the kitchen tap. What do I add so it's safe for fish?", ["conditioner"], ["plant_fert", "medicine", "test_kit", "bloodworms"], "Conditioner takes out the chlorine that burns their gills."],
	["My tank is brand new. What gets the good bacteria going?", ["bacteria"], ["medicine", "plant_fert", "algae_scraper", "flakes"], "Starter bacteria turn fish waste into something harmless."],
	["How do I find out if my water is safe?", ["test_kit"], ["thermometer", "net", "conditioner", "air_stone"], "You can't see ammonia. A test kit shows it."],
	["My room gets cold in winter and I keep tetras in 10 gallons. What do I need?", ["heater_50"], ["led_basic", "air_stone", "filter_sponge", "thermometer"], "Tetras are tropical: they need steady warm water."],
	["How can I check my tank isn't too cold?", ["thermometer", "thermometer_glass"], ["test_kit", "led_basic", "net", "conditioner"], "A few dollars, and you know the temperature at a glance."],
	["I have baby shrimp and my filter keeps sucking them in. Which filter is safe?", ["filter_sponge"], ["filter_hob", "gravel_vac", "filter_canister", "heater_50"], "A sponge filter pulls gently, and shrimp even graze on it."],
	["I want a filter that hangs on the back of my 29 gallon.", ["filter_hob"], ["filter_sponge", "air_pump", "heater_150", "filter_media"], "Easy to reach and plenty for a tank that size."],
	["My filter is running but the water isn't as clear as it was. What should I replace?", ["filter_media"], ["heater_50", "net", "thermometer", "algae_wafers"], "Old media clogs up. Fresh media clears the water again."],
	["My fish hang at the surface gasping. What puts more air in the water?", ["air_pump"], ["heater_150", "led_basic", "bloodworms", "algae_wafers"], "An air pump stirs the surface, and that brings in oxygen."],
	["I have an air pump already. What makes the tiny bubbles?", ["air_stone"], ["filter_media", "net", "thermometer", "conditioner"], "The stone breaks the air up into fine bubbles."],
	["There's dirt stuck down in my gravel. How do I get it out?", ["gravel_vac"], ["net", "algae_scraper", "air_stone", "bacteria"], "It lifts the dirt out while you change the water."],
	["How do I move a fish without hurting it?", ["net"], ["algae_scraper", "gravel_vac", "air_stone", "test_kit"], "A soft net, and be quick about it."],
	["What do I feed a pleco? It never comes up for flakes.", ["algae_wafers"], ["flakes", "betta_food", "goldfish_food", "bloodworms"], "Wafers sink right to where a pleco eats."],
	["My corydoras never get any food, the others eat it all!", ["pellets"], ["flakes", "betta_food", "goldfish_food"], "Sinking pellets reach the bottom before the others notice."],
	["What should I feed my betta every day?", ["betta_food"], ["goldfish_food", "algae_wafers", "pellets"], "Bettas eat meat, and these float right where they feed."],
	["I'd like a treat for my betta, something it would hunt in the wild.", ["bloodworms", "frozen_brine"], ["algae_wafers", "goldfish_food", "plant_fert"], "Bettas love insects and larvae. Once or twice a week is plenty."],
	["What's a good everyday food for guppies and tetras?", ["flakes"], ["algae_wafers", "goldfish_food", "bacteria"], "Flakes float, and small mouths can manage them."],
	["What do I feed my kids' goldfish?", ["goldfish_food"], ["betta_food", "bloodworms", "medicine"], "Goldfish need more plants and less protein than tropical fish."],
	["My plants are turning yellow. What do they need?", ["plant_fert"], ["medicine", "bacteria", "algae_scraper"], "Yellow leaves usually mean they've run out of nutrients."],
	["I want a carpet of plants with lots of roots. What goes on the bottom?", ["aqua_soil"], ["gravel_pink", "gravel_blue", "crushed_coral"], "Plant soil feeds the roots. Coloured gravel doesn't."],
	["I keep corydoras. What's soft enough for their whiskers?", ["gravel_white", "gravel_black"], ["crushed_coral", "gravel_blue", "gravel_pink"], "They dig with their faces, so smooth sand is kindest."],
	["My room is dark and I kill every plant. Which one would survive?", ["plant_anubias", "plant_java_fern", "plant_java_moss"], ["plant_ludwigia", "plant_rotala", "plant_hairgrass", "led_rgb"], "It grows slowly and hardly needs any light."],
	["I want a plant I can tie to driftwood instead of planting it.", ["plant_java_fern", "plant_anubias", "plant_java_moss"], ["plant_amazon_sword", "plant_vallisneria", "plant_crypt"], "It holds on to wood and rots if you bury it."],
	["I need a tall plant to hide the back of my tank.", ["plant_vallisneria", "plant_amazon_sword", "plant_water_wisteria"], ["plant_moss_ball", "plant_java_moss", "plant_anubias"], "It grows right up to the surface."],
	["Something fast-growing that soaks up fish waste?", ["plant_hornwort", "plant_water_wisteria"], ["plant_anubias", "plant_moss_ball", "decor_castle"], "Fast growers use up waste before algae can."],
	["My daughter wants a round, fluffy plant she can hold.", ["plant_moss_ball"], ["plant_hornwort", "plant_vallisneria", "plant_amazon_sword"], "A marimo. Give it a gentle roll now and then."],
	["My fish is shy. What could it hide in?", ["decor_skull", "decor_coconut", "decor_rock_cave", "decor_log", "decor_castle"], ["decor_diver", "decor_chest", "led_rgb"], "Fish that can hide feel safe, so you'll see them more."],
	["I want a natural look, like the bottom of a river.", ["decor_driftwood", "decor_log"], ["decor_diver", "decor_castle", "gravel_pink"], "Wood gives you the river look right away."],
	["Which of these can live in a 10 gallon tank?", ["guppy", "neon_tetra", "cherry_shrimp", "harlequin"], ["comet", "fancy_goldfish", "clown_loach", "angelfish"], "The others get far too big for 10 gallons."],
	["I don't have a heater. Which fish is fine in cool water?", ["fancy_goldfish", "comet"], ["neon_tetra", "betta", "angelfish", "guppy"], "Goldfish like it cool. The others are tropical."],
	["I want one fish with personality, all on its own in a small tank.", ["betta"], ["neon_tetra", "harlequin", "zebra_danio", "comet"], "A betta is happy alone. Those others need a group or a bigger tank."],
	["I have neon tetras. Who could keep the bottom company?", ["cory"], ["comet", "tiger_barb", "fancy_goldfish"], "Corydoras are gentle and stay on the bottom. Get a few."],
	["I keep killing fish. Which one is hard to get wrong?", ["zebra_danio", "platy", "cherry_barb"], ["neon_tetra", "otocinclus", "cardinal_tetra"], "Tough little fish that forgive beginner mistakes."],
	["I want a whole shoal that swims together.", ["neon_tetra", "cardinal_tetra", "harlequin"], ["betta", "pleco", "mystery_snail"], "Six or more and they'll move as one."],
	["I'd like something tiny that eats leftovers and leaves my plants alone.", ["cherry_shrimp", "amano_shrimp"], ["fancy_goldfish", "comet", "betta"], "Shrimp pick at leftovers and algae and leave healthy plants alone."],
	["Is there anything slow and peaceful that eats algae? Not a fish.", ["mystery_snail"], ["zebra_danio", "tiger_barb", "betta"], "A mystery snail. Calm, tidy, and fun to watch."],
	["I want to see my fish's colors better. My tank has no light.", ["led_basic", "led_full"], ["heater_50", "air_pump", "test_kit"], "A decent light makes the colors pop."],
	["We're new to this. What's a good first tank for the living room?", ["kit_29", "kit_10"], ["betta_bowl", "net", "gravel_natural"], "A bigger tank is easier: the water stays steadier than in a bowl."],
	["What salt do I mix for my reef tank?", ["salt_mix"], ["conditioner", "reef_supplement", "plant_fert"], "Reef salt has everything the ocean has, not just salt."],
	["How do I measure how salty my water is?", ["refractometer"], ["thermometer", "test_kit", "wavemaker"], "One drop on the glass and you can read it off."],
	["Which fish can live in a small saltwater tank?", ["clownfish", "firefish", "royal_gramma"], ["blue_tang", "neon_tetra", "foxface"], "It stays small and is happy in a cosy reef."],
]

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
