class_name FishLook
extends RefCounted
## What each species really looks like: body proportions, markings, fin shapes and colours.
## body = [height, width, deepest point, tail stalk, back arch, nose bluntness, flat belly] (heights in body lengths)
## fins: top/bottom = list of [from, to, height, shape, sweep]; tail = [shape, size]; col/edge/mark for the fin shader

const B := {
	"slim": [0.27, 0.15, 0.36, 0.3, 0.05, 0.8, 0.0],
	"deep": [0.45, 0.19, 0.4, 0.27, 0.05, 0.75, 0.0],
}
const LOOK := {
	"neon_tetra": {"skin": 1, "body": [0.25, 0.14, 0.36, 0.32, 0.0, 0.7, 0.0], "tail": ["fork", 0.2], "col": "d6e4e6", "solid": 0.22, "eye": "9fd8e8", "shine": 0.9},
	"cardinal_tetra": {"skin": 2, "body": [0.26, 0.14, 0.36, 0.32, 0.0, 0.7, 0.0], "tail": ["fork", 0.2], "col": "e6d8d8", "solid": 0.22, "eye": "9fd8e8", "shine": 0.9},
	"guppy": {"skin": 3, "body": [0.23, 0.15, 0.32, 0.42, -0.1, 0.7, 0.0], "tail": ["fancy"], "top": [[-0.02, 0.1, 0.16, "flag", 0.16]], "bottom": [[0.06, 0.13, 0.08, "tri", 0.08]], "col": "ff7ab8", "mark": 1, "mark_col": "20283a", "eye": "c8c8b8"},
	"molly": {"skin": 4, "body": [0.35, 0.18, 0.4, 0.42, 0.02, 0.75, 0.0], "tail": ["round", 0.24], "top": [[-0.04, 0.2, 0.15, "arc", 0.08]], "col": "17171b", "solid": 0.85, "eye": "4a4a44", "irid": "5a6a80", "shine": 0.35},
	"platy": {"skin": 5, "body": [0.42, 0.2, 0.4, 0.42, 0.05, 0.7, 0.0], "tail": ["round", 0.23], "col": "e8501c", "solid": 0.6, "eye": "e0b050"},
	"swordtail": {"skin": 6, "body": [0.29, 0.16, 0.38, 0.42, 0.02, 0.75, 0.0], "tail": ["sword", 0.22], "top": [[-0.05, 0.13, 0.13, "arc", 0.08]], "col": "ef5a2c", "solid": 0.6, "eye": "d8a060"},
	"betta": {"skin": 7, "body": [0.26, 0.18, 0.36, 0.55, 0.04, 0.75, 0.0], "tail": ["fancy"], "top": [[-0.02, 0.24, 0.3, "flag", 0.2]], "bottom": [[-0.12, 0.4, 0.32, "rear", 0.16]], "pelvic": 0.26, "col": "2f3fe0", "edge": "d01c48", "edge_k": 0.85, "solid": 0.8, "eye": "3a6a80", "irid": "40c0ff", "shine": 0.9},
	"zebra_danio": {"skin": 8, "body": [0.23, 0.13, 0.38, 0.36, 0.0, 0.8, 0.0], "tail": ["fork", 0.2], "col": "d8d8b8", "solid": 0.3, "mark": 2, "mark_col": "2a3a78", "eye": "e8d890", "shine": 0.9},
	"cherry_barb": {"skin": 9, "body": [0.29, 0.16, 0.38, 0.36, 0.05, 0.8, 0.0], "tail": ["fork", 0.21], "col": "d83a28", "solid": 0.55, "eye": "d89060"},
	"tiger_barb": {"skin": 10, "body": [0.47, 0.19, 0.42, 0.3, 0.08, 0.9, 0.0], "tail": ["fork", 0.22], "top": [[-0.06, 0.12, 0.15, "tri", 0.08]], "col": "ea4a22", "solid": 0.55, "eye": "e8b040", "dorsal_dark": true, "scales": 24},
	"harlequin": {"skin": 11, "body": [0.4, 0.16, 0.4, 0.3, 0.04, 0.8, 0.0], "tail": ["fork", 0.22], "col": "f07838", "solid": 0.45, "mark": 0, "eye": "f0c8a0"},
	"cory": {"skin": 12, "body": [0.35, 0.26, 0.3, 0.32, 0.25, 0.62, 0.6], "tail": ["fork", 0.2], "top": [[-0.14, 0.04, 0.17, "front", 0.08]], "bottom": [[0.16, 0.27, 0.08, "tri", 0.07]], "col": "c8a070", "solid": 0.35, "scales": 0, "eye": "d8a848", "irid": "60d8a0", "shine": 0.7, "eye_y": 0.45},
	"pleco": {"splay": true, "pect": 0.24, "pelvic": 0.17, "skin": 13, "body": [0.22, 0.35, 0.25, 0.3, 0.2, 0.5, 0.85], "tail": ["trunc", 0.24], "top": [[-0.14, 0.1, 0.2, "front", 0.1]], "col": "5a4630", "solid": 0.8, "mark": 1, "mark_col": "d8c890", "scales": 0, "eye": "7a5a2a", "shine": 0.1, "eye_y": 0.72},
	"otocinclus": {"splay": true, "pect": 0.17, "pelvic": 0.13, "skin": 14, "body": [0.21, 0.19, 0.28, 0.32, 0.12, 0.6, 0.6], "tail": ["trunc", 0.19], "top": [[-0.1, 0.03, 0.12, "front", 0.07]], "col": "cbbd98", "solid": 0.35, "scales": 0, "eye": "c8b888", "shine": 0.2, "eye_y": 0.3},
	"angelfish": {"skin": 15, "body": [0.8, 0.13, 0.42, 0.17, 0.0, 0.95, 0.0], "tail": ["lyre", 0.3], "top": [[-0.1, 0.42, 0.62, "sail", 0.42]], "bottom": [[-0.05, 0.42, 0.62, "sail", 0.42]], "col": "e4e4da", "solid": 0.6, "mark": 2, "mark_col": "50504c60", "eye": "d02818", "feelers": 0.6, "scales": 44, "shine": 0.8},
	"dwarf_gourami": {"skin": 16, "body": [0.47, 0.16, 0.42, 0.34, 0.0, 0.85, 0.0], "tail": ["round", 0.22], "top": [[-0.18, 0.34, 0.13, "rear", 0.09]], "bottom": [[-0.12, 0.42, 0.11, "rear", 0.07]], "col": "e06028", "solid": 0.6, "mark": 1, "mark_col": "40b8e0", "eye": "e04828", "feelers": 0.62, "irid": "60d0ff", "shine": 0.8},
	"pearl_gourami": {"skin": 17, "body": [0.44, 0.15, 0.42, 0.3, 0.0, 0.9, 0.0], "tail": ["fork", 0.23], "top": [[0.02, 0.22, 0.2, "flag", 0.16]], "bottom": [[-0.12, 0.42, 0.15, "rear", 0.1]], "col": "c09a7c", "solid": 0.5, "mark": 1, "mark_col": "f2efe4", "eye": "d88030", "feelers": 0.75},
	"rainbow": {"skin": 18, "body": [0.42, 0.15, 0.46, 0.24, 0.08, 1.05, 0.0], "tail": ["fork", 0.2], "top": [[-0.1, 0.0, 0.08, "tri", 0.05], [0.03, 0.34, 0.1, "long", 0.05]], "bottom": [[-0.06, 0.36, 0.1, "long", 0.05]], "col": "f0a040", "solid": 0.5, "eye": "e8d070", "scales": 30, "shine": 0.9},
	"clown_loach": {"skin": 19, "body": [0.31, 0.19, 0.4, 0.42, 0.18, 0.95, 0.4], "tail": ["deepfork", 0.22], "top": [[-0.04, 0.12, 0.12, "tri", 0.07]], "col": "d82818", "solid": 0.75, "scales": 0, "eye": "c89048", "barbels": true},
	"kuhli_loach": {"skin": 20, "body": [0.105, 0.095, 0.45, 0.7, 0.0, 0.75, 0.0], "tail": ["round", 0.08], "top": [[0.12, 0.2, 0.05, "arc", 0.04]], "bottom": [[0.28, 0.34, 0.04, "arc", 0.03]], "pelvic": 0.03, "pect": 0.05, "col": "e8b088", "solid": 0.35, "scales": 0, "eye": "302018", "barbels": true, "shine": 0.3},
	"fancy_goldfish": {"skin": 21, "body": [0.62, 0.48, 0.46, 0.24, 0.08, 0.55, 0.0], "tail": ["fancy"], "top": [[-0.12, 0.2, 0.3, "front", 0.16]], "bottom": [[0.2, 0.3, 0.14, "tri", 0.14]], "col": "f59a4a", "edge": "fff2e0", "edge_k": 0.6, "solid": 0.6, "eye": "d8a030", "scales": 24, "irid": "ffd890", "shine": 0.9, "pelvic": 0.14},
	"comet": {"skin": 22, "body": [0.36, 0.21, 0.38, 0.32, 0.08, 0.7, 0.0], "tail": ["deepfork", 0.38], "top": [[-0.1, 0.18, 0.15, "front", 0.1]], "col": "f4782a", "edge": "ffd8a0", "edge_k": 0.5, "solid": 0.6, "eye": "d8a030", "scales": 26, "irid": "ffd890", "shine": 1.0},
	"ram": {"skin": 23, "body": [0.44, 0.19, 0.4, 0.34, 0.08, 0.7, 0.0], "tail": ["trunc", 0.2], "top": [[-0.2, 0.32, 0.14, "spiky", 0.07]], "bottom": [[0.08, 0.34, 0.13, "rear", 0.08]], "col": "48a0f0", "edge": "f05a3a", "edge_k": 0.7, "solid": 0.6, "mark": 1, "mark_col": "b8f0ff", "eye": "e03020", "irid": "60e0ff", "shine": 1.0},
	"kribensis": {"skin": 24, "body": [0.31, 0.17, 0.38, 0.4, 0.05, 0.75, 0.0], "tail": ["round", 0.2], "top": [[-0.2, 0.34, 0.1, "long", 0.07]], "bottom": [[0.1, 0.34, 0.1, "rear", 0.08]], "col": "c8a468", "edge": "e8c040", "edge_k": 0.7, "solid": 0.6, "mark": 1, "mark_col": "30242080", "eye": "d8b050"},
	"yellow_lab": {"skin": 25, "body": [0.34, 0.18, 0.38, 0.38, 0.05, 0.75, 0.0], "tail": ["trunc", 0.19], "top": [[-0.22, 0.34, 0.1, "long", 0.07]], "bottom": [[0.1, 0.33, 0.1, "rear", 0.07]], "col": "ffe030", "solid": 0.8, "eye": "b89040", "dorsal_band": "101014"},
	"jack_dempsey": {"skin": 26, "body": [0.46, 0.22, 0.4, 0.38, 0.06, 0.65, 0.0], "tail": ["round", 0.21], "top": [[-0.22, 0.34, 0.11, "long", 0.1]], "bottom": [[0.08, 0.34, 0.12, "rear", 0.1]], "col": "30343c", "edge": "8a2018", "edge_k": 0.6, "solid": 0.85, "mark": 1, "mark_col": "38d8c0", "eye": "c84828", "scales": 28, "shine": 0.7, "irid": "40e0c0"},
	"oscar": {"skin": 27, "body": [0.49, 0.23, 0.4, 0.42, 0.04, 0.65, 0.0], "tail": ["round", 0.22], "top": [[-0.2, 0.36, 0.1, "rear", 0.06]], "bottom": [[0.06, 0.36, 0.11, "rear", 0.06]], "col": "1e1e22", "solid": 0.9, "eye": "e06820", "scales": 30, "shine": 0.25},
	"discus": {"skin": 28, "body": [0.92, 0.14, 0.48, 0.16, 0.0, 0.62, 0.0], "tail": ["trunc", 0.17], "top": [[-0.22, 0.42, 0.1, "long", 0.05]], "bottom": [[-0.12, 0.42, 0.1, "long", 0.05]], "col": "e8502a", "edge": "38c0d8", "edge_k": 0.6, "solid": 0.8, "mark": 7, "mark_col": "38d0e0", "eye": "e82010", "scales": 60, "pelvic": 0.18, "shine": 0.6},
	"arowana": {"skin": 29, "body": [0.19, 0.09, 0.42, 0.34, -0.45, 1.1, 0.0], "tail": ["round", 0.09], "top": [[0.14, 0.45, 0.07, "long", 0.02]], "bottom": [[0.0, 0.45, 0.08, "long", 0.02]], "pect": 0.16, "pelvic": 0.08, "col": "a8b0ae", "edge": "e09a90", "edge_k": 0.5, "solid": 0.6, "eye": "c8c8b0", "scales": 24, "irid": "ffc8e0", "shine": 1.0, "whiskers": true, "eye_y": 0.55},
	"clownfish": {"skin": 30, "body": [0.42, 0.2, 0.4, 0.4, 0.02, 0.65, 0.0], "tail": ["round", 0.19], "top": [[-0.2, 0.1, 0.08, "long", 0.04], [0.1, 0.34, 0.11, "arc", 0.07]], "bottom": [[0.12, 0.33, 0.11, "arc", 0.07]], "pect": 0.17, "col": "ff7a18", "solid": 0.85, "mark": 4, "mark_col": "101010", "eye": "e07828", "scales": 40, "shine": 0.3},
	"black_clown": {"skin": 31, "body": [0.42, 0.2, 0.4, 0.4, 0.02, 0.65, 0.0], "tail": ["round", 0.19], "top": [[-0.2, 0.1, 0.08, "long", 0.04], [0.1, 0.34, 0.11, "arc", 0.07]], "bottom": [[0.12, 0.33, 0.11, "arc", 0.07]], "pect": 0.17, "col": "141416", "edge": "e8e8ea", "edge_k": 0.35, "solid": 0.9, "eye": "a06030", "scales": 40, "shine": 0.3},
	"blue_tang": {"skin": 32, "body": [0.54, 0.13, 0.42, 0.2, 0.0, 0.95, 0.0], "tail": ["moon", 0.2], "top": [[-0.24, 0.4, 0.07, "long", 0.03]], "bottom": [[-0.02, 0.4, 0.065, "long", 0.03]], "col": "1c3ce8", "solid": 0.85, "mark": 4, "mark_col": "08081a", "tail_col": "ffd81a", "tail_mark": 6, "eye": "3a3a30", "scales": 80, "shine": 0.3, "eye_y": 0.5},
	"yellow_tang": {"skin": 33, "body": [0.62, 0.12, 0.42, 0.17, 0.0, 1.25, 0.0], "tail": ["trunc", 0.17], "top": [[-0.26, 0.4, 0.16, "rear", 0.05]], "bottom": [[-0.04, 0.4, 0.14, "rear", 0.05]], "col": "ffdc18", "solid": 0.9, "eye": "c09820", "scales": 80, "shine": 0.15, "eye_y": 0.55},
	"royal_gramma": {"skin": 34, "body": [0.31, 0.17, 0.38, 0.44, 0.02, 0.75, 0.0], "tail": ["trunc", 0.19], "top": [[-0.18, 0.34, 0.09, "long", 0.06]], "bottom": [[0.08, 0.34, 0.09, "arc", 0.06]], "pelvic": 0.16, "col": "8a30b8", "edge": "ffc828", "edge_k": 0.4, "tail_col": "ffd028", "solid": 0.6, "eye": "e0c050"},
	"firefish": {"skin": 35, "body": [0.17, 0.11, 0.35, 0.5, 0.0, 0.65, 0.0], "tail": ["round", 0.17], "top": [[-0.22, -0.13, 0.36, "mast", 0.12], [-0.04, 0.4, 0.08, "long", 0.04]], "bottom": [[0.04, 0.4, 0.07, "long", 0.04]], "col": "d8402a", "edge": "50182c", "edge_k": 0.6, "solid": 0.6, "eye": "c8d0c0", "scales": 60, "shine": 0.3},
	"green_chromis": {"skin": 36, "body": [0.41, 0.17, 0.42, 0.28, 0.0, 0.8, 0.0], "tail": ["deepfork", 0.23], "top": [[-0.2, 0.3, 0.09, "long", 0.05]], "bottom": [[0.08, 0.32, 0.09, "arc", 0.05]], "col": "8ae0c8", "solid": 0.35, "eye": "e0e8d8", "irid": "80fff0", "shine": 1.0},
	"yellowtail_damsel": {"skin": 37, "body": [0.41, 0.17, 0.42, 0.32, 0.0, 0.75, 0.0], "tail": ["fork", 0.2], "top": [[-0.2, 0.32, 0.09, "long", 0.05]], "bottom": [[0.08, 0.33, 0.09, "arc", 0.05]], "col": "2440c8", "tail_col": "ffd820", "solid": 0.7, "eye": "305078", "irid": "60a0ff", "shine": 0.9},
	"banggai": {"skin": 38, "body": [0.46, 0.18, 0.38, 0.28, 0.0, 0.75, 0.0], "tail": ["deepfork", 0.32], "top": [[-0.13, -0.02, 0.24, "front", 0.14], [0.06, 0.2, 0.3, "flag", 0.24]], "bottom": [[0.06, 0.24, 0.26, "flag", 0.22]], "pelvic": 0.28, "col": "24242a", "solid": 0.8, "mark": 1, "mark_col": "f4f6ff", "eye": "d0d0c0", "shine": 0.5},
	"sixline": {"skin": 39, "body": [0.29, 0.15, 0.38, 0.46, 0.0, 0.95, 0.0], "tail": ["round", 0.18], "top": [[-0.2, 0.36, 0.08, "long", 0.04]], "bottom": [[0.06, 0.36, 0.08, "long", 0.04]], "col": "f09050", "tail_col": "58b888", "solid": 0.5, "eye": "e03828", "irid": "8090ff", "shine": 0.7},
	"coral_beauty": {"skin": 40, "body": [0.52, 0.17, 0.42, 0.34, 0.0, 0.7, 0.0], "tail": ["round", 0.19], "top": [[-0.22, 0.38, 0.1, "rear", 0.05]], "bottom": [[0.0, 0.38, 0.11, "rear", 0.05]], "col": "3a24b8", "edge": "4a90ff", "edge_k": 0.6, "solid": 0.9, "tail_col": "e8a848", "eye": "c07028", "irid": "8080ff"},
	"flame_angel": {"skin": 41, "body": [0.54, 0.17, 0.42, 0.34, 0.0, 0.7, 0.0], "tail": ["round", 0.19], "top": [[-0.22, 0.38, 0.1, "rear", 0.05]], "bottom": [[0.0, 0.38, 0.11, "rear", 0.05]], "col": "f03c14", "edge": "2a48d8", "edge_k": 0.55, "solid": 0.9, "tail_col": "ff8a28", "eye": "c84a20"},
	"lawnmower_blenny": {"skin": 42, "body": [0.23, 0.18, 0.26, 0.42, 0.1, 0.36, 0.3], "tail": ["round", 0.15], "top": [[-0.24, 0.42, 0.1, "blenny", 0.05]], "bottom": [[0.0, 0.42, 0.06, "long", 0.04]], "pect": 0.17, "col": "a89470", "solid": 0.5, "mark": 1, "mark_col": "4a3c28", "scales": 0, "eye": "d8b060", "eye_y": 0.72, "cirri": true, "shine": 0.1},
	"watchman_goby": {"skin": 43, "body": [0.21, 0.17, 0.28, 0.48, 0.06, 0.45, 0.2], "tail": ["round", 0.17], "top": [[-0.2, -0.02, 0.15, "front", 0.07], [0.02, 0.4, 0.1, "long", 0.05]], "bottom": [[0.06, 0.4, 0.08, "long", 0.05]], "pect": 0.17, "col": "f4d848", "solid": 0.55, "mark": 1, "mark_col": "58b8f0", "eye": "e0a828", "eye_y": 0.75, "scales": 50, "shine": 0.2},
	"foxface": {"skin": 44, "body": [0.46, 0.14, 0.42, 0.16, 0.0, 1.5, 0.0], "tail": ["trunc", 0.2], "top": [[-0.26, 0.38, 0.12, "spiky", 0.07]], "bottom": [[-0.02, 0.38, 0.1, "spiky", 0.07]], "col": "ffd81c", "solid": 0.85, "eye": "2a2018", "scales": 80, "shine": 0.2, "eye_y": 0.4},
	"powder_blue_tang": {"skin": 45, "body": [0.6, 0.13, 0.42, 0.17, 0.0, 0.95, 0.0], "tail": ["moon", 0.19], "top": [[-0.25, 0.41, 0.09, "long", 0.03]], "bottom": [[-0.04, 0.41, 0.08, "long", 0.03]], "col": "ffd818", "bottom_col": "f0f6fa", "tail_col": "e8eef4", "tail_mark": 4, "mark": 0, "solid": 0.9, "eye": "2a2a28", "scales": 80, "shine": 0.25, "eye_y": 0.55},
	"lionfish": {"skin": 46, "body": [0.35, 0.23, 0.34, 0.34, 0.08, 0.7, 0.0], "tail": ["round", 0.24], "top": [[-0.22, 0.16, 0.36, "quills", 0.1], [0.17, 0.36, 0.17, "arc", 0.08]], "bottom": [[0.12, 0.33, 0.15, "arc", 0.08]], "pelvic": 0.26, "pect": 0.5, "col": "e8d4c4", "solid": 0.3, "mark": 2, "mark_col": "8a2c1a", "eye": "a04020", "scales": 60, "cirri": true, "shine": 0.15, "eye_y": 0.55},
	"mandarin": {"skin": 47, "body": [0.25, 0.25, 0.28, 0.4, 0.05, 0.5, 0.4], "tail": ["fan", 0.24], "top": [[-0.16, -0.02, 0.2, "front", 0.1], [0.04, 0.34, 0.13, "long", 0.06]], "bottom": [[0.1, 0.34, 0.08, "long", 0.05]], "pelvic": 0.17, "pect": 0.17, "col": "f07828", "edge": "2060e0", "edge_k": 0.7, "solid": 0.85, "mark": 7, "mark_col": "1868d8", "scales": 0, "eye": "e05028", "eye_y": 0.8, "shine": 0.3},
	"coral_catshark": {"skin": 60, "body": [0.13, 0.135, 0.26, 0.17, 0.12, 0.62, 0.35], "tail": ["low", 0.26], "top": [[0.06, 0.18, 0.085, "paddle", 0.06], [0.26, 0.37, 0.07, "paddle", 0.05]], "bottom": [[0.2, 0.33, 0.045, "paddle", 0.04]], "pect": 0.15, "pect_flat": true, "pelvic": 0.09, "pelvic_z": 0.06, "col": "6b6156", "edge": "2e2620", "edge_k": 0.55, "mark": 1, "mark_col": "e8e4d8b0", "solid": 1.0, "smooth": true, "scales": 0, "shine": 0.0, "eye": "8a9a70", "eye_z": -0.38, "eye_y": 0.45, "eye_r": 0.75},
	"bamboo_shark": {"skin": 61, "body": [0.115, 0.12, 0.28, 0.17, 0.1, 0.7, 0.35], "tail": ["low", 0.3], "top": [[0.0, 0.13, 0.085, "paddle", 0.05], [0.2, 0.32, 0.08, "paddle", 0.05]], "bottom": [[0.36, 0.47, 0.035, "paddle", 0.03]], "pect": 0.14, "pect_flat": true, "pelvic": 0.1, "pelvic_z": 0.02, "col": "7d6a54", "mark": 2, "mark_col": "4a3828a0", "solid": 1.0, "smooth": true, "scales": 0, "shine": 0.0, "eye": "7a6a40", "eye_z": -0.38, "eye_y": 0.5, "eye_r": 0.65, "barbels": true},
	"epaulette_shark": {"skin": 62, "body": [0.105, 0.115, 0.26, 0.17, 0.08, 0.65, 0.35], "tail": ["low", 0.32], "top": [[0.02, 0.13, 0.08, "paddle", 0.05], [0.2, 0.31, 0.08, "paddle", 0.05]], "bottom": [[0.37, 0.48, 0.03, "paddle", 0.03]], "pect": 0.16, "pect_flat": true, "pelvic": 0.13, "pelvic_z": 0.02, "col": "c8a878", "solid": 1.0, "smooth": true, "scales": 0, "shine": 0.0, "eye": "6a5030", "eye_z": -0.39, "eye_y": 0.55, "eye_r": 0.65, "mark": 1, "mark_col": "4a3020", "barbels": true},
	"blacktip_shark": {"skin": 63, "body": [0.2, 0.17, 0.38, 0.15, 0.08, 0.9, 0.15], "tail": ["high", 0.3], "top": [[-0.08, 0.09, 0.17, "shark", 0.12], [0.3, 0.37, 0.05, "shark", 0.05]], "bottom": [[0.3, 0.38, 0.05, "shark", 0.05]], "pect": 0.27, "pect_flat": true, "pelvic": 0.07, "pelvic_z": 0.18, "col": "8a8e90", "solid": 1.0, "smooth": true, "mark": 8, "mark_col": "0c0c0e", "scales": 0, "shine": 0.15, "eye": "b8c0a8", "eye_z": -0.4, "eye_y": 0.15, "eye_r": 0.6},
	"blue_spotted_ray": {"skin": 70, "scales": 0, "shine": 0.0},
	"yellow_ray": {"skin": 71, "scales": 0, "shine": 0.0},
	"cownose_ray": {"skin": 72, "scales": 0, "shine": 0.0},
}

## Skin colour right around the mouth.
const SNOUT := {
	"neon_tetra": "a8b4b0", "cardinal_tetra": "a8b4b0", "guppy": "b0b0a0", "molly": "1a1a1e", "platy": "ee9028", "swordtail": "e4582c",
	"betta": "1c1420", "zebra_danio": "d4d0b0", "cherry_barb": "d84030", "tiger_barb": "dc3c20", "harlequin": "dc8c68", "cory": "a88c70",
	"angelfish": "dcdcd4", "dwarf_gourami": "c87044", "pearl_gourami": "b48464", "rainbow": "5868a0", "clown_loach": "f0943a",
	"kuhli_loach": "d89868", "fancy_goldfish": "ee6218", "comet": "f08030", "ram": "eeae34", "kribensis": "b89a68", "yellow_lab": "f8d020",
	"jack_dempsey": "363230", "oscar": "262426", "discus": "dc5a28", "arowana": "c8d0d0", "clownfish": "f87818", "black_clown": "a85c28",
	"blue_tang": "1a3cd8", "yellow_tang": "f8d81c", "royal_gramma": "7c28b0", "firefish": "f0dc98", "green_chromis": "70d4c0",
	"yellowtail_damsel": "2038c8", "banggai": "d0d0c4", "sixline": "e88438", "coral_beauty": "3c28b0", "flame_angel": "ec3c14",
	"lawnmower_blenny": "8c7c5c", "watchman_goby": "f0c830", "foxface": "ecebe4", "powder_blue_tang": "26262c", "lionfish": "a8583c", "mandarin": "3c7a88",
}

const FINRAY := preload("res://shaders/finray.gdshader")
const EYE := preload("res://shaders/fish_eye.gdshader")
static var _fins := {}
static var _tails := {}
static var _eyes := {}
static var _mats := {}

static func of(id: String) -> Dictionary:
	return LOOK.get(id, {})

static func profile(l: Dictionary) -> Dictionary:
	var b: Array = l.body
	return {"m": b[2], "ped": b[3], "arch": b[4], "nose": b[5], "flat": b[6]}

static func skin_setup(m: ShaderMaterial, l: Dictionary) -> void:
	m.set_shader_parameter("skin", l.get("skin", 0))
	m.set_shader_parameter("scales", float(l.get("scales", 34)))
	m.set_shader_parameter("shine", float(l.get("shine", 0.5)))
	m.set_shader_parameter("irid", Color(l.get("irid", "a8d0ff")))

## How tall a fin is along its base (0..1).
static func _tall(shape: String, u: float) -> float:
	match shape:
		"tri":
			return pow(u / 0.22, 0.7) if u < 0.22 else lerpf(1.0, 0.3, pow((u - 0.22) / 0.78, 0.8))
		"arc":
			return pow(sin(PI * clampf(u * 0.86 + 0.07, 0.0, 1.0)), 0.6)
		"front":
			return pow(u / 0.2, 0.7) if u < 0.2 else lerpf(1.0, 0.18, pow((u - 0.2) / 0.8, 0.6))
		"flag":
			return 0.45 + 0.55 * pow(sin(PI * clampf(u * 0.6 + 0.25, 0.0, 1.0)), 1.5)
		"rear":
			return clampf(u * 6.0, 0.0, 1.0) * (0.38 + 0.62 * pow(clampf(u / 0.8, 0.0, 1.0), 1.4)) * (1.0 if u < 0.86 else sqrt(maxf(0.0, 1.0 - pow((u - 0.86) / 0.16, 2.0))))
		"long":
			return minf(1.0, sqrt(u * 7.0)) * (0.8 + 0.2 * sin(u * PI)) * (1.0 if u < 0.88 else sqrt(maxf(0.0, 1.0 - pow((u - 0.88) / 0.14, 2.0))))
		"spiky":
			var spines := 0.72 + 0.28 * absf(cos(u * PI * 9.0)) if u < 0.65 else 0.95
			return minf(1.0, sqrt(u * 7.0)) * spines * (1.0 if u < 0.88 else sqrt(maxf(0.0, 1.0 - pow((u - 0.88) / 0.14, 2.0))))
		"quills":
			return (0.3 + 0.7 * pow(absf(cos(u * PI * 10.0)), 0.6)) * (0.7 + 0.3 * sin(u * PI))
		"paddle":
			return pow(clampf(u / 0.45, 0.0, 1.0), 0.75) if u < 0.45 else sqrt(maxf(0.0, 1.0 - 0.72 * pow((u - 0.45) / 0.55, 3.0)))
		"shark":
			return pow(u / 0.55, 0.85) if u < 0.55 else lerpf(1.0, 0.08, pow((u - 0.55) / 0.45, 0.55))
		"mast":
			return 1.0 - 0.72 * pow(u, 0.45)
		"blenny":
			var dip := 1.0 - 0.45 * exp(-pow((u - 0.45) / 0.07, 2.0))
			return minf(1.0, sqrt(u * 9.0)) * dip * (1.0 if u < 0.88 else sqrt(maxf(0.0, 1.0 - pow((u - 0.88) / 0.14, 2.0))))
		"sail":
			return pow(u / 0.42, 0.8) if u < 0.42 else lerpf(1.0, 0.14, pow((u - 0.42) / 0.58, 0.5))
	return 1.0

static func _patch(st: SurfaceTool, base: Array, out: Array, col: Color, rays: float, kind: float, curve := 0.0) -> void:
	var nu := base.size() - 1
	var nv := 5
	for i in range(nu):
		for j in range(nv):
			for q in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]:
				var v: float = float(q[1]) / nv
				var b: Vector3 = base[q[0]]
				var o: Vector3 = out[q[0]]
				st.set_color(col)
				st.set_uv(Vector2(float(q[0]) / nu, v))
				st.set_uv2(Vector2(rays, kind))
				st.add_vertex(b + Vector3(o.x, o.y * (v + curve * v * (1.0 - v)), o.z * lerpf(v, v * v, 0.6)))

static func _material(id: String, l: Dictionary, tail: bool, L: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = FINRAY
	var ed := Color(l.get("edge", "ffffff"))
	ed.a = float(l.get("edge_k", 0.0)) if not (tail and l.has("tail_col")) else 0.0
	m.set_shader_parameter("edge", ed)
	m.set_shader_parameter("mark", int(l.get("tail_mark", 0 if l.has("tail_col") else l.get("mark", 0))) if tail else int(l.get("mark", 0)))
	m.set_shader_parameter("mark_col", Color(l.get("mark_col", "101014")))
	m.set_shader_parameter("solid", float(l.get("solid", 0.6)))
	m.set_shader_parameter("smooth_skin", 1.0 if l.get("smooth", false) else 0.0)
	m.set_shader_parameter("amp", (0.25 if l.get("smooth", false) else 1.0) * L * (0.035 if not tail else 0.03))
	m.set_shader_parameter("seed", float(hash(id) % 100))
	if l.get("splay", false):
		m.render_priority = -1       # these sit right behind the pane: drawn before it, so algae on the glass covers their fins too
	return m

## Every fin but the tail, as one mesh. f = the fish (for its outline).
static func fins(f, h: float, w: float) -> Array:
	var id := String(f.data.sp)
	if _fins.has(id):
		return _fins[id]
	var l := of(id)
	var L: float = f.L
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col := Color(l.get("col", "ffffff"))
	var tops: Array = l.get("top", [[-0.06, 0.1, 0.13, "tri", 0.09]])
	var bots: Array = l.get("bottom", [[0.08, 0.28, 0.1, "tri", 0.07]])
	for k in range(2):
		for q in (tops if k == 0 else bots):
			var up := 1.0 if k == 0 else -1.0
			var n := 40 if q[3] in ["quills", "spiky"] else 18
			var base := []
			var out := []
			for i in range(n + 1):
				var u := float(i) / n
				var z := lerpf(q[0], q[1], u)
				var y: float = (f._top_y(z) if k == 0 else f._bot_y(z)) * h - up * h * 0.035
				var t := _tall(q[3], u)
				base.append(Vector3(0, y, L * z))
				out.append(Vector3(0, up * (L * float(q[2]) * t + h * 0.035), L * float(q[4]) * (0.4 + 0.6 * t)))
			var c := col if k == 0 or not l.has("bottom_col") else Color(l.bottom_col)
			if k == 0 and l.get("dorsal_dark", false):
				_patch(st, base, out.map(func(o): return o * 0.62), Color("141214"), roundf(L * 0 + maxf(7.0, (q[1] - q[0]) * 55.0)), 0.0)
			if k == 0 and l.has("dorsal_band"):
				_patch(st, base, out.map(func(o): return o * Vector3(1, 0.72, 0.72)), Color(l.dorsal_band), 20.0, 0.0)
			_patch(st, base, out, c, roundf(maxf(7.0, (q[1] - q[0]) * 55.0)) if q[3] != "quills" else 10.0, 0.0)
	# paired fins
	var pe: float = L * float(l.get("pect", 0.13))
	var pv: float = L * float(l.get("pelvic", 0.1))
	if l.get("splay", false):
		_splay(st, f, pe, pv, h, w, col)
	if l.get("pect_flat", false):
		_wings(st, f, l, pe, pv, h, w, col)
	for sd in ([-1.0, 1.0] if not l.get("pect_flat", false) and not l.get("splay", false) else []):
		var px: float = f._half_w(-0.19) * w * sd
		var base := []
		var out := []
		var spread := 1.5 if pe > L * 0.3 else 0.85          # the lionfish holds its rays out like a fan
		for i in range(11):
			var u := i / 10.0
			var ang := lerpf(0.45, -spread, u)
			base.append(Vector3(px * 0.93, h * lerpf(-0.03, -0.2, u), -L * lerpf(0.2, 0.17, u)))
			var r := pe * (0.72 + 0.28 * sin(PI * clampf(u * 0.9 + 0.12, 0, 1)))
			out.append(Vector3(sd * r * 0.55, sin(ang) * r * 0.8, cos(ang) * r * 0.75))
		_patch(st, base, out, Color(col.r, col.g, col.b, 0.72 if pe < L * 0.3 else 1.0), 11.0, 1.0)
		base = []
		out = []
		var vy: float = f._bot_y(-0.08) * h
		for i in range(7):
			var u := i / 6.0
			base.append(Vector3(sd * w * 0.13, vy + h * 0.04, L * lerpf(-0.12, -0.05, u)))
			var r := pv * lerpf(1.0, 0.45, u)
			out.append(Vector3(sd * r * 0.35, -r * 0.8, r * 0.6))
		_patch(st, base, out, Color(col.r, col.g, col.b, 0.95) if not l.has("bottom_col") else Color(l.bottom_col), 6.0, 0.0)
	st.generate_normals()
	_fins[id] = [st.commit(), _material(id, l, false, L)]
	return _fins[id]

## Suckermouth catfish hold their paired fins out flat against whatever they cling to: a stout
## front spine with a fan of rays behind it, rooted well inside the belly's edge.
static func _splay(st: SurfaceTool, f, pe: float, pv: float, h: float, w: float, col: Color) -> void:
	var L: float = f.L
	for q in [[-0.24, -0.13, pe], [0.0, 0.07, pv]]:
		for sd in [-1.0, 1.0]:
			var base := []
			var out := []
			for i in range(13):
				var u := i / 12.0
				var z := lerpf(q[0], q[1], u)
				var y: float = f._bot_y(z) * h + h * 0.13
				base.append(Vector3(sd * f._half_w(z) * w * 0.62, y, L * z))
				var ang := lerpf(0.35, 1.25, u)            # from out to the side round to the back
				var r: float = q[2] * lerpf(1.0, 0.5, u * u)
				out.append(Vector3(sd * (cos(ang) * r + w * 0.08), -h * 0.07, sin(ang) * r))
			_patch(st, base, out, Color(col.r, col.g, col.b, 1.0), 12.0, 0.35)

## Shark pectorals and pelvics: thick paddles held out flat, dipping a little.
static func _wings(st: SurfaceTool, f, l: Dictionary, pe: float, pv: float, h: float, w: float, col: Color) -> void:
	var L: float = f.L
	var sharp: bool = l.get("mark", 0) == 8
	for sd in [-1.0, 1.0]:
		for part in [[pe, -0.2, 0.11], [pv, float(l.get("pelvic_z", 0.05)), 0.08]]:
			var base := []
			var out := []
			for i in range(13):
				var u := i / 12.0
				var z: float = part[1] + part[2] * u
				base.append(Vector3(sd * f._half_w(z) * w * 0.8, f._bot_y(z) * h * 0.55, L * z))
				var r: float = part[0] * (pow(clampf(u / 0.35, 0.0, 1.0), 0.6) if u < 0.35 else (lerpf(1.0, 0.2, pow((u - 0.35) / 0.65, 0.8)) if sharp else sqrt(maxf(0.0, 1.0 - 0.6 * pow((u - 0.35) / 0.65, 2.5)))))
				out.append(Vector3(sd * r * 0.92, -r * 0.28, part[0] * (0.75 if sharp else 0.4) * r / part[0]))
			_patch(st, base, out, col, 14.0, 0.0)

static func tail(f, ped: float) -> Array:
	var id := String(f.data.sp)
	var l := of(id)
	var L: float = f.L
	if not _tails.has(id):
		var ts: float = L * float(l.tail[1])
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var base := []
		var out := []
		for i in range(29):
			var u := i / 28.0 * 2.0 - 1.0
			var au := absf(u)
			var ye := u * ts * 0.85
			var ze := ts
			match String(l.tail[0]):
				"fork":
					ye = u * ts * 0.88
					ze = ts * (0.55 + 0.55 * pow(au, 1.4)) * (1.0 if au < 0.93 else 0.94)
				"deepfork":
					ye = u * ts * 0.72
					ze = ts * (0.4 + 0.7 * pow(au, 1.6))
				"moon":
					ye = u * ts * 1.05
					ze = ts * (0.62 + 0.34 * au * au)
				"lyre":
					ye = u * ts * 0.85
					ze = ts * (0.62 + 0.12 * cos(u * PI) * 0.0 + 0.6 * pow(au, 7.0))
				"sword":      # a round tail whose lowest rays run on into the sword
					ye = u * ts * 0.68
					ze = ts * sqrt(maxf(0.0, 1.0 - 0.62 * u * u))
					if u < -0.66 and u > -0.96:
						ze = ts * (2.7 - absf(u + 0.8) * 9.0)
				"low":        # carpet and cat sharks: a long low blade with a notch
					ye = u * ts * (0.2 if u > 0.0 else 0.26)
					ze = ts * (1.0 - 0.12 * (1.0 - u) if u > 0.4 else lerpf(0.3, 0.78, (u + 1.0) / 1.4))
				"high":       # reef shark: tall upper lobe, short lower one
					ye = u * ts * (0.95 if u > 0.0 else 0.55)
					ze = ts * (0.26 + (0.8 * pow(u, 1.25) if u > 0.0 else 0.3 * pow(-u, 1.2)))
				"trunc":
					ye = u * ts * 0.72
					ze = ts * (0.98 - 0.05 * u * u)
				"fan":
					ye = u * ts * 0.95
					ze = ts * (1.08 - 0.22 * u * u)
				_:
					ye = u * ts * 0.66
					ze = ts * sqrt(maxf(0.0, 1.0 - 0.62 * u * u))
			var b := Vector3(0, u * ped * 0.92, -L * 0.012)
			base.append(b)
			out.append(Vector3(0, ye - b.y, ze + L * 0.012))
		_patch(st, base, out, Color(l.get("tail_col", l.get("col", "ffffff"))), 17.0, -1.0, 0.45)
		st.generate_normals()
		_tails[id] = st.commit()
	return [_tails[id], _material(id, l, true, L)]

## Both eyes as shallow domes set into the head. slit = 1 for sharks.
static func eyes(f, h: float, w: float) -> Array:
	var id := String(f.data.sp)
	if _eyes.has(id):
		return _eyes[id]
	var l := of(id)
	var L: float = f.L
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ez: float = l.get("eye_z", -0.35)
	var rel: float = l.get("eye_y", 0.28)         # -1 belly .. 1 back
	var top: float = f._top_y(ez) * h
	var bot: float = f._bot_y(ez) * h
	var ey := lerpf((top + bot) * 0.5, top, rel)
	var er := clampf(minf(L * 0.05, (top - bot) * 0.2), L * 0.018, 0.02)
	if L < 0.08:
		er = minf(L * 0.056, (top - bot) * 0.22)
	er *= float(l.get("eye_r", 1.0))
	for sd in [-1.0, 1.0]:
		var ex: float = f._half_w(ez) * w * pow(maxf(0.05, sqrt(1.0 - rel * rel)), 0.85) * sd
		var at := Vector3(ex - sd * er * 0.12, ey, L * ez)
		# faces out and a touch forward and up, like the side of the head does
		var nrm := Vector3(sd, rel * 0.8, -0.28).normalized()
		var fz := Vector3(0, 0, 1).slide(nrm).normalized()
		var uy := nrm.cross(fz) * (1.0 if nrm.cross(fz).y > 0.0 else -1.0)
		var rows := 5
		for j in range(rows):
			for i in range(16):
				for q in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]:
					var r: float = float(q[1]) / rows
					var a: float = TAU * q[0] / 16.0
					var p := Vector2(cos(a), sin(a)) * r
					var up := sqrt(maxf(0.0, 1.0 - r * r * 0.96))
					st.set_uv(Vector2(-p.x, p.y))
					st.set_normal((nrm * (up + 0.35) + fz * p.x + uy * p.y).normalized())
					st.add_vertex(at + (fz * p.x + uy * p.y) * er + nrm * er * 0.42 * up)
	var m := ShaderMaterial.new()
	m.shader = EYE
	var c := Color(l.get("eye", "c8a860"))
	m.set_shader_parameter("iris", c)
	m.set_shader_parameter("ring", c.lerp(Color(1, 0.95, 0.75), 0.55))
	m.set_shader_parameter("slit", 1.0 if int(l.get("skin", 0)) >= 60 else 0.0)
	_eyes[id] = [st.commit(), m]
	return _eyes[id]

static func add(parent: Node3D, part: Array, far := 12.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = part[0]
	mi.material_override = part[1]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = far
	parent.add_child(mi)
	return mi
