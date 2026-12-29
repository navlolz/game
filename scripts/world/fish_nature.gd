class_name FishNature
extends RefCounted
## What each species does about current, plants and hiding places: only what it does in the wild, nothing forced.
##   flow   chance to go and hold station in the filter's current (like), or -1: keeps out of it
##   eat    chance to bite pieces off green plants (real plant and seaweed eaters only)
##   pick   chance to pick at what grows and crawls on leaves; the leaf itself stays whole
##   coral  the same, between corals
##   weave  chance to swim through between the leaves
##   leaf   chance to go and hang among the leaves; also where it flees to
##   cave   chance to go and sit in a cave, a skull, a log; also where it flees to
## Anything not listed is 0. Marks: [S] field or lab study, [R] reference work (FishBase, museums), [K] natural history
## and fish keepers' experience, for want of a study.
const OF := {
	# still or slow, overgrown water
	"neon_tetra": {"flow": -1, "pick": 0.2, "weave": 0.2, "leaf": 0.15},       # as its close relative the cardinal [S]
	"cardinal_tetra": {"flow": -1, "pick": 0.25, "weave": 0.2, "leaf": 0.15},  # [S] Walker 2004: tiny animals off plants, roots, litter; shallows with little flow
	"betta": {"flow": -1, "weave": 0.1, "leaf": 0.35, "cave": 0.05},           # [R] thickly overgrown standing water
	"dwarf_gourami": {"flow": -1, "weave": 0.15, "leaf": 0.25},                # [R] slow streams with plenty of plants
	"pearl_gourami": {"flow": -1, "weave": 0.15, "leaf": 0.25},                # [R] swamps, among dense vegetation
	"harlequin": {"weave": 0.2, "leaf": 0.15},                                 # [R] forest streams and peat swamps with plants
	"cherry_barb": {"flow": -1, "pick": 0.1, "weave": 0.15, "leaf": 0.15},     # [K] shaded, slow streams
	"angelfish": {"flow": -1, "weave": 0.15, "leaf": 0.15},                    # [R] slow water, always near cover; hunts, eats no plants
	"discus": {"flow": -1, "pick": 0.2, "leaf": 0.1},                          # [S] Crampton 2008: the film of algae and bits on wood and leaves
	"ram": {"flow": -1, "weave": 0.05, "leaf": 0.12},                          # [R] slow savanna water, plants along the edges
	"molly": {"flow": -1, "pick": 0.4},                                        # [R] quiet water; mostly algae
	"platy": {"flow": -1, "pick": 0.25, "weave": 0.05},                        # [K]
	"fancy_goldfish": {"flow": -1, "eat": 0.3},                                # [S] crucian carp and goldfish do eat water plants
	"comet": {"eat": 0.3},                                                     # [S]
	"cory": {"flow": -1, "leaf": 0.08},                                        # [R] quiet shallows with a soft bottom
	"kuhli_loach": {"flow": -1, "cave": 0.15, "leaf": 0.1},                    # [R] leaf litter in calm forest streams
	"oscar": {"flow": -1, "cave": 0.08},                                       # [R] slow water, sunken wood. [S] eats insects and fish
	"jack_dempsey": {"flow": -1, "cave": 0.15},                                # [K]
	"kribensis": {"cave": 0.3},                                                # [R] digs and lives in caves
	"yellow_lab": {"cave": 0.12},                                              # [R] rocks and eelgrass beds
	"arowana": {"flow": -1},                                                   # [K] still floodplain lakes, just under the surface
	# streams
	"zebra_danio": {"flow": 0.15, "weave": 0.05},                              # [S] ponds to streams, in the open as often as in plants
	"swordtail": {"flow": 0.35, "pick": 0.15},                                 # [R] grown ones gather where the current is strongest
	"tiger_barb": {"flow": 0.15, "pick": 0.15},                                # [K] moderately flowing streams
	"rainbow": {"flow": 0.12, "pick": 0.12},                                   # [R] insects, and some thread algae
	"guppy": {"pick": 0.3},                                                    # [S] algae film and small animals; long show tails swim badly in a current
	"clown_loach": {"cave": 0.3},                                              # [R] under rocks and wood
	"pleco": {"cave": 0.3},                                                    # [K] sits in holes in wood by day
	"otocinclus": {"pick": 0.2},                                               # [R] rasps algae off broad leaves
	"cherry_shrimp": {"pick": 0.35, "leaf": 0.0},                              # [K] grazes the film on leaves
	"amano_shrimp": {"pick": 0.3},
	"mystery_snail": {"pick": 0.1},
	# the reef
	"blue_tang": {"flow": 0.35, "cave": 0.12},                                 # [R] current-swept reefs, eats plankton
	"yellow_tang": {"flow": 0.08, "eat": 0.15, "cave": 0.05},                  # [R] grazes seaweed
	"powder_blue_tang": {"flow": 0.3, "eat": 0.15},                            # [K] surf-washed reef flats; grazes seaweed
	"foxface": {"eat": 0.25, "cave": 0.08},                                    # [K] rabbitfish graze seaweed
	"firefish": {"flow": 0.2, "cave": 0.2},                                    # [R] hovers facing the current by its burrow
	"royal_gramma": {"cave": 0.35},                                            # [R] caves and under ledges
	"sixline": {"coral": 0.3, "cave": 0.12},                                   # [R] small crustaceans, in between coral branches
	"coral_beauty": {"coral": 0.15, "cave": 0.25},                             # [R] algae and detritus; always near a crevice
	"flame_angel": {"coral": 0.15, "cave": 0.25},                              # [R] secretive; food after its relative
	"mandarin": {"flow": -1, "coral": 0.15, "cave": 0.12},                     # [K] sheltered rubble, tiny crustaceans
	"banggai": {"flow": -1, "leaf": 0.2},                                      # [R] quiet seagrass bays
	"green_chromis": {"flow": 0.05},                                           # [R] plankton over sheltered coral
	"yellowtail_damsel": {"cave": 0.15},                                       # [K]
	"clownfish": {}, "black_clown": {},                                        # [S] an anemone is all they need (see "host")
	"lawnmower_blenny": {"cave": 0.15},                                        # [K]
	"watchman_goby": {"cave": 0.3},                                            # [K] at the door of its burrow
	"lionfish": {"flow": -1, "cave": 0.2},                                     # [K] under ledges by day
	"cleaner_shrimp": {"cave": 0.2}, "peppermint_shrimp": {"cave": 0.3},
	"coral_catshark": {"cave": 0.2}, "bamboo_shark": {"cave": 0.12}, "epaulette_shark": {"cave": 0.12},
}

static func of(sp: String, what: String) -> float:
	return OF.get(sp, {}).get(what, 0.0)

## Where a kind takes its food.
##   top   mouth turned up: off the surface, first there (labyrinth fish, livebearers, danios, arowana), or simply greedy
##   mid   snatches what drifts past in open water, and only goes right up when it is really hungry
##   low   waits for what reaches the bottom
const TOP := ["guppy", "molly", "platy", "swordtail", "betta", "zebra_danio", "dwarf_gourami", "pearl_gourami", "arowana",
	"rainbow", "fancy_goldfish", "comet", "oscar", "yellow_lab", "clownfish", "black_clown"]
static func table(sp: String) -> String:
	if Data.FISH[sp].zone == "bottom":
		return "low"
	return "top" if sp in TOP else "mid"

## The ones that live in holes and among leaves look first, then come (0 bold .. 1 last).
static func caution(sp: String) -> float:
	return clampf(maxf(of(sp, "cave") * 2.2, of(sp, "leaf") * 1.4), 0.0, 1.0)
