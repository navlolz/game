# Aquarium Shop Simulator (Godot 4)

A first-person fish-store management game in the spirit of store simulators. Order stock, keep your tanks
clean, decorate aquariums, check out customers, pay your bills, hire staff and grow your store.

Everything (store, fish, plants, decorations, customers, truck) is generated from code, so there are no
external art assets.

## Running

1. Install **Godot 4.3** or newer (standard version, not .NET): https://godotengine.org/download
2. Open Godot, click **Import**, choose this folder's `project.godot`.
3. Press **F5** (Run Project).

## Controls

| Key | Action |
| --- | --- |
| WASD / arrows | Move |
| Mouse | Look (adjust the speed with "Mouse sensitivity" in the Esc menu) |
| Shift | Sprint |
| C (or hold Ctrl) | Crouch, to get eye level with the tanks. Space stands up. Ctrl isn't used on the web version (Ctrl+W would close the tab). |
| Space | Jump |
| E / Left click | Interact (pick up, stock, use, open) |
| F / Right click | Secondary (take item back, release all fish, clear shelf label) |
| Q | Drop / throw the box you're carrying |
| R | Pack up a shelf (its stock goes into boxes) or an empty tank, to move it |
| P | Phone (FinFeed, camera, texts, weather, tank monitor, bank, mobile orders) |
| H | Help |
| Esc | Close window / pause menu |

## How to play

- **Computer (back room):** a desktop with apps. **Shop** (category sidebar, search box and cart) for
  supplies, live fish and furniture; **Prices**; **Upgrades** (licenses, upgrades, expansions); **Staff**;
  **Bills**; **Decorate**; **FinFeed**; **Achievements**; **Store**. Orders arrive on a **delivery truck**
  at the back door about 11 game minutes later (4 with Express Delivery).
- **Light switches:** the wall switch beside the back-room doors turns the store lights (E) and every aquarium light (F)
  on and off; F on a tank switches just that one.
- **Looks:** tank light is worked out like real light. Water swallows red first, so long ways through it look bluer. Plants, wood
  and fish throw shadows that move with them. A web of light on the gravel and shafts in the water only appear when they
  would in a real tank: under a lamp that is nearly a point (Pro Reef LED, a little with the Reef Panel) and a surface kept
  moving by a filter, air stone or wavemaker. The simple frosted LED panels give soft, even light.
- **Green water** needs a tank that has been left dirty and lit for about a week; plants, water changes and a UV sterilizer hold it back.
- **Dev console:** press **`** (backtick, left of the 1 key) and type **help**. Commands: `money 5000`, `level 5`,
  `rep 90`, `unlock`, `deliver`, `time 17:30`, `night`, `speed 4`, `spawn neon tetra 6`, `fish tetra` (lists
  fish ids), `dirty 80`, `algae 50`, `clean`, `hungry`, `feed`, `sick`, `heal`, `info`, `customer 3`, `clear`.
  Tank commands act on the tank you're looking at (or the nearest one). Up/Down recalls earlier commands.
- **Tank care mini-games:** **Feed by hand** (WASD moves the view, the wheel zooms, right mouse turns it) - hold the mouse to shake flakes in: they float, drift, cling together, soak and sink, and the fish rush up;
  a "Perfect feed" (full fish, little waste) earns reputation. **Gravel vacuum** (WASD moves the view, the wheel zooms, right mouse turns it) - steer the siphon with the
  mouse and hold to push it into the gravel; the dirty water and gunk flow up the tube into a bucket.
  Get it spotless for a bonus. The quick one-click versions are still there.
  The fish have an opinion about the siphon: tetras and other shy ones dart off and bunch up at the far end, corydoras
  and goldfish trail behind it for food it stirs up, big cichlids rush at it, and all of them slowly get used to it.
- **Shelves:** carry a product box to a shelf slot and press E to stock it. Customers take items off shelves.
  The box opens in front of the shelf and every item flies to its spot (hold E for a steady stream). Empty boxes fold
  away by themselves; with a stocker they stay on the floor and the stocker takes them to the cardboard bin.
  With empty hands, E takes one item off a slot into a box and F takes the whole slot, so you can rearrange
  shelves without packing them up. An empty slot takes any product.
- **Fish:** carry a fish box to a tank and press E (one fish) or F (all). Saltwater fish need a saltwater tank; sharks need the Shark Tank.
- **Decorating:** use plant and decoration boxes on a tank. Fish **hide inside** skulls, castles, caves, logs,
  huts and shipwrecks (swimming in and out through the doorway), swim around decorations rather than
  through them, and **peck at and play around** live plants (the plants wiggle when nibbled). Plants and
  decorations have separate limits per tank (a 40 gal tank holds 18 plants and 9 decorations).
- **Equipment:** use filters, LED lights, heaters, air pumps, CO2, gravel/sand, medicine, bacteria starter and
  fertilizer directly on a tank.
- **Algae eaters:** plecos, otos and snails cling to the glass and rasp a clear track through the algae.
- **Tank care:** algae grows on the glass, and the water gets murky from waste and leftover food. Dirty water
  makes fish **sick** (pale with white spots, swimming tilted near the bottom). Sick fish die without
  **medicine**. Dead fish float belly-up and upset customers. Look at a tank and press E to feed, scrub, change
  water, medicate and net out dead fish.
- **Scrub the glass yourself:** algae starts as a thin green haze, then turns into thick patches. Hold the left
  mouse button to press the sponge on and wipe clear tracks through it, rub the dark spots until they pop, and
  keep your streak going for rising chimes. A spotless pane gets a gleam and a little reputation. In a hurry?
  "Quick scrub" and the aquarist still do it for you.
- **Feeding time:** food floats for a moment, then flutters slowly down. Fish dart over and snap it up
  mid-water until they're full; corydoras, plecos, loaches, shrimp and snails pick the leftovers off the
  gravel. Food nobody eats rots and dirties the water.
- **Day / night:** the store opens at 8 AM (flip the sign at the front door). You close it yourself: from 5 PM,
  turning the sign to CLOSED ends the day (you get a reminder at 8 PM, and it closes by itself at midnight). After the last
  customer leaves you get an **end-of-day report**, then sleep to start the next day (auto-save).
- **Filters, food and droppings:** droppings, crumbs and gunk drift around the tank; whatever comes close to a running
  filter gets sucked in. Overfed fish cram their mouths full and spit out chewed flakes.
- **Bills:** electricity, water and rent build up daily and are billed every 3 days. Late bills get fees; very
  late ones cut the power (filters/lights off), shut off the water, or lock you out.
  Running costs grow with the store: rent is $45, $170, $360 and $650 a day with 0-3 expansions (Normal), wages rise
  40% and electricity 25% per expansion.
- **Difficulty:** pick Relaxed, Normal or Hard at New Game. It sets your starting cash ($400 / $300 / $220), how big
  the bills and wages are, how fast suppliers raise their prices as your store levels up (not at all / 2% / 3.5% per
  level), how much over the usual price customers accept, and how hard bad service hits your reputation.
- **Levels and reputation:** level 2 needs $900 in sales, level 3 $3,600, level 4 $8,100, and so on. Reputation takes a
  good store about two weeks to fill, gets harder to earn the higher it is, and bad service costs it quickly.
- **Checkout:** press E at the register to step behind the counter. The till's screen lists every item, its price and the total. Customers put their items on the counter:
  click each one to scan it. Cash customers put their money down: click it, the drawer opens, then click
  bills and coins in the drawer to count the change into the tray (click the tray to put one back) and press
  Enter. Card customers: click the card and type the total on the terminal keypad, or just start typing it with
  your number keys (the card goes in by itself), then OK / Enter. Esc steps away from the register.
- **Filters you can see working:** sponge filters stream bubbles up their lift tube; hang-on-back filters pour a
  waterfall back into the tank that churns the surface and sends bubbles plunging down; canister filters sit
  beside the stand with hoses over the rim and a spray bar pushing a current across the tank. Specks in the
  water drift with the current and get pulled into the intake. If the power goes out, the filters stop.
  Fish react to the current: playful swimmers hang in the jet nose-first, let it sweep them away and swim back;
  small fish get pushed around more than big ones, shy fish keep out of it, and dead fish drift with it.
- **Breeding:** guppies, mollies, platies, swordtails, cherry shrimp and yellow labs get pregnant (their
  bellies swell) and give birth; danios, barbs, corys, kribensis, rams, angelfish, discus,
  bettas, gouramis, clownfish and mystery snails lay egg
  clutches you can see in the tank, which hatch a few hours later. A species breeds when the tank
  has a male and a female, clean water, isn't too full or hungry, and has what it needs (some want live plants
  or a cave). Fry start tiny, hide in plants and caves, and grow into sellable adults over 2-3 days - free stock!
  Bigger fish eat fry, so give babies cover. The tank panel shows each species' breeding status.
- **Parents on guard:** only the kinds that really do it. Kribensis, rams, angelfish and discus raise their fry as a pair,
  betta and gourami fathers mind the bubble nest, clownfish tend only the eggs, a yellow lab mother carries hers in her
  mouth. Guarded fry are eaten far less. Sources and evidence per species are in `scripts/world/brood_care.gd`.
- **Reorder what's low:** one button on the shop computer puts a box of everything running out in your order (it counts
  storage, boxes and trucks on the way); you check it and place it.
- **Food on the bottom:** uneaten flakes flutter down, land on the stones or the sand you see, drift and hop along
  with the filter's current, and slip into the gaps between coarse gravel (never into sand). Near a filter they're
  pulled in; leftovers slowly fall to pieces.
- **Customer jobs:** the work only you can do. From day 3 people text you **special orders** and bring in
  **broken equipment to repair** (sooner if you already have a cashier, an aquarist and a stocker). There is
  something new to fix every day: take it apart, soak the gunk with the spray bottle (hold Space, the water goes where the mouse is; it scrubs off much
  faster wet), scrub every part until it shines, rinse off the suds, swap what is broken for a spare, put it together
  and try it out in the little test aquarium on the bench. Then pack it into a box and tape it shut for a tip, or hand
  it over as it is. Old aquariums come in
  7, 20 and 29 gallons; the job says which before you accept, and the big ones get a bigger brush. From day 5 they want **aquariums built to order**: read what they describe, choose tank, gravel, decoration, plants
  and water care from your own stock, and watch it come together on the workbench. The better it fits, the more
  they pay. Everything is on the jobs board on the right-hand wall of the back room; customers pick it up and pay
  at the till.
- **Every kind follows its own nature:** who likes the current, who avoids it, who eats plants, who only picks at them, who lives in
  caves or among leaves, and where in the water each one feeds is set per species from studies and reference works
  (`scripts/world/fish_nature.gd`, every line marked with how well it is backed).
- **Schooling:** only for schooling fish. New or startled they swim as one, all facing the same way; settled in, they
  drift apart into a loose shoal. Fewer than 6 of a schooling kind are nervous and hide more (`scripts/world/shoal.gd`).
- **Temper:** the shop shows how rough each kind is. Those shown in studies to bully do so in the tank, only to the fish they really go
  for: male bettas fight males, powder blue tangs chase tangs. The bullied hide, eat last and slowly lose health, but never
  die of it. Plants, hiding places and (for tiger barbs) a bigger group calm things down (`scripts/world/fish_temper.gd`).
- **Plants move like plants:** ribbons stream in the filter's current, stiff leaves hardly give, and fish, the siphon and the
  scrub pad push leaves aside (`scripts/world/plant_motion.gd`).
- **Medicine is a dye:** it sinks as a plume, curls into threads in the current, creeps out over the bottom, evens out to a
  blue tint, and fades over the next hours. WASD moves the view, the wheel zooms, the right mouse button turns it, R resets it.
- **Tails swim for real:** the beat follows how fast a fish really goes (about 0.7 body lengths a beat), a wave runs back
  along the body, small fish beat and glide, and the soft fin trails behind in the water.
- **A day is about 12 real minutes** (opening to closing time).
- **Shoppers wait their turn:** one at a time at a shelf or an aquarium, the next ones stand in line behind.
- **Medicine by hand:** hold the left mouse to fill the measuring cup from the bottle to the red line (right mouse pours some back), then
  pour it over the water and watch the colour spread. The right dose, well spread, cures some fish right away. **Quick** does it at once.
- **Courtship:** stand at the glass and watch how each species really does it. Angelfish lock lips and tug
  each other to and fro, clean a leaf, then lay their eggs in rows; clownfish males scrub a spot and fan the
  eggs; betta and gourami males build a bubble nest and wrap themselves around the female under it; cories
  take up their "T"; yellow labs circle; rams and kribensis guard the clutch together; guppy males show off.
- **Your phone (P):** a smartphone with a lock-screen clock and app badges.
  - **FinFeed:** reviews and your own posts. **Camera:** take photos to post.
  - **Messages:** texts from your aquarist (or the tank monitor) when a tank needs care, daily supplier deals, and more.
  - **Weather:** today plus a 3-day forecast. Six kinds of day: sunny, partly cloudy, cloudy, foggy, rain and thunderstorms. Sunny days bring more shoppers; rain and storms keep some at home.
- **Real weather outside:** rain comes and goes in waves, with wind-blown streaks, splashes on the ground, streets that turn dark and glossy, puddles with raindrop ripples that mirror the sky, and drops beading and running down the store windows. The street dries slowly after the rain stops. Foggy mornings hide the far end of the street. Thunderstorms bring lightning bolts, flashing clouds and thunder (a sharp crack when it's close). Rain sounds clear outside and becomes a muffled drumming on the roof indoors. Shoppers walk under umbrellas and fold them at the door.
- **Dev console:** `weather sunny|partly|cloudy|foggy|rainy|storm` and `lightning`, `tp X Z [TURN]` to jump anywhere, and `fps` for a frame-rate / draw-call counter.
- **Browser version:** the town is merged into a few big meshes, sounds are built in the background so the menu opens right away, and the browser starts with lighter lighting (one sun-shadow layer, fewer lamps). Turn "All ceiling lights" back on in Graphics Settings on a strong computer.
  - **Tank Monitor:** every tank's water quality, algae, hunger and sick fish at a glance.
  - **Bank:** balance, today's sales and spending, and paying bills from anywhere.
  - **Orders:** order fish and supplies on the go (10% mobile fee; the store computer has none). Supplier deals discount both.
- **FinFeed:** customers post reviews on a social network after visiting, often with a photo of your tanks.
  Stars depend on their visit (prices, stock, dirty tanks, dead fish, waiting in line, wrong change, pretty
  planted tanks, baby fish). Good reviews win followers, and followers bring more customers. Like posts to
  build your community. Press P or use the computer's FinFeed tab.
- **Your store's FinFeed account:** the **My Store** tab shows your profile (followers, posts, likes, rating)
  and everything you've posted. Press **New Photo Post**, walk up to a tank, frame the shot and left-click to
  take the picture, then add a caption and post it. Clean, decorated tanks full of fish earn the most likes
  and followers; posting too often wears people out.
- **Card payments:** the customer's card slides chip-first into the terminal's slot and pops out when approved.
- **Put furniture anywhere:** carry a new tank, shelf or snack machine into the store and it appears where you look.
  Press V on anything you already have to move it, stock, fish and all. The mouse wheel turns it, F gives a quarter
  turn, the arrow keys nudge it, E puts it down, Q puts it back. Pieces slide flush against walls and each other,
  and turn red where they would block the door or close off part of the shop.
- **Look of the windows:** frosted glass over the store, light cards, smooth pills and switches, clean icons (Phosphor, MIT) and
  the Inter font (OFL). Pictures of fish and products are taken from the game's own models: run `tests/photo_studio.tscn` after
  changing one. The shop computer's wallpaper is a living aquarium: click the water to feed the fish.
- **Decorate your store:** in the computer's **Decorate** tab pick wall paint, a wall mural, trim colour and floor.
  Rugs, potted plants, benches, neon signs and posters you **place yourself**: pick one, walk into the store and
  point at the spot (E places, F turns, Q cancels). Look at anything you placed and press R to move it or put it
  away. Each design is bought once and can be used as often as you like.
- **Hand truck:** in the back room. Look at it and hold E to load nearby boxes (up to 8), press E on the handle to
  push it, Q to let go. At the storage rack, F stores everything on it.
- **Achievements:** 32 goals (sales, perfect change, breeding, cleaning, followers...) that pay small cash bonuses.
  See the computer's Achievements tab.
- **Surfaces:** furniture, doors, racks and the truck wear real paint and metal textures (`scripts/util/surf.gd`, made by
  `tools/surface_art/make_surfaces.py`); the back room is painted block, stained concrete and ceiling tile
  (`shaders/backroom.gdshader`). Graphics Settings > **Detailed surfaces** turns the textures off on weaker computers.
- **Sound:** the repair bench uses real recordings (public domain, listed in `assets/sounds/SOURCES.txt`): bristles that follow the speed of your hand, a ratchet screwdriver, screws dropping, clamps, parts clicking into place. All other sounds and the background music are generated in code: door chime, register, coins and
  bills, splashes, bubbling filters, the delivery truck horn and more. Volume sliders and a mouse sensitivity slider are in the pause menu (Esc).
- **Shoppers carry their stuff:** most take a basket from the rack by the door, fill it with supplies, plants and
  bags of live fish, empty it at the till, and drop it back on the stack on their way out with a paper bag.
- **Snack machine:** stock the retro vending machine with chips, candy and drinks ordered from the computer. Shoppers
  key in a code, the coil turns, the snack drops and they take it out through the flap. The stocker refills it.
- **Display plants:** the starting aquarium is a planted showpiece and its plants aren't for sale. In any tank's panel you
  can keep its plants as scenery or put them up for sale.
- **Quick stocking:** hold E at a shelf or the snack machine to keep putting items on.
- **Feeding time crowd:** hold the food over the water and hungry fish race up, take turns gulping at the surface and
  follow the tub around.
- **People:** customers and staff are goofy cartoon characters: bulging eyes, silly noses, odd bodies and hairdos, with an ink outline.
  They blink, wobble when they walk and move their mouths when they talk. Staff wear a store polo, apron and cap.
- **Saltwater & reef** (Saltwater Reef License, level 3): 20 gal nano reef, 40 gal saltwater, 90 gal reef and
  150 gal reef display tanks; marine fish (clownfish, tangs, chromis, damsels, angelfish, gobies, wrasses,
  lionfish...) and inverts (cleaner/peppermint shrimp, hermit crabs, turbo snails); **corals** (zoanthids, star
  polyps, torch, hammer, frogspawn, duncan, acropora, montipora, brain, leather, kenya tree) and bubble-tip
  anemones that **clownfish live in**. Corals need a **reef light** (Reef LED, Actinic Blue or Pro Reef) and clean
  water, or they fade and **bleach** white and eventually die. Reef gear: protein skimmer (keeps the water
  cleaner), wavemaker (strong visible current), coral food and calcium supplement (faster coral growth), live
  sand, crushed coral, salt mix, RO water, refractometers and test kits.
- **Stingrays:** blue spotted and yellow stingrays glide along the sand with rippling wings (90 gal tanks or
  bigger); cownose rays need the Shark Tank.
- **Jellyfish:** moon, blue blubber, spotted lagoon jellies and Pacific sea nettles pulse and drift in the
  30 gal **Jellyfish Tank** (a kreisel tank: normal filters would suck them in), and nothing else can live there.
- **Sharks** (Shark Permit, level 6): the giant **300 gallon Shark Tank** holds coral catsharks, bamboo and
  epaulette sharks that cruise the bottom, and blacktip reef sharks. Sharks only live in the Shark Tank and
  want **Shark Food** (frozen squid and shrimp chunks); flakes barely count for them.
- **Controls / Keybinds** (main menu or pause menu): click an action, press a new key. A key already in use swaps over; "Reset to defaults" restores everything. On-screen hints follow your keys.
- **Graphics settings** (pause menu or main menu): Low / Medium / High presets, or set shadows, glow,
  anti-aliasing (MSAA and SMAA), AMD FSR upscaling (FSR 2.2 with its Native AA, Quality, Balanced and Performance steps, or FSR 1; the first time FSR 2.2 comes on, its shaders have to be built, which takes up to a minute behind a "Getting FSR 2.2 ready" screen), render resolution, bubble & water effects, how many ceiling lights, a frame rate limit and
  V-Sync one by one. Lower settings help weaker computers. Settings are remembered.
- **Ray-traced tanks** (Graphics settings): the inside of the aquarium glass and the underside of the water are mirrors. The two
  tanks nearest you (one on Medium) reflect the real fish models, fins, mouths and all; tanks further off use simple shapes.
- **HDR** (Graphics settings, Godot 4.7 or newer): comes on by itself when the screen is in HDR mode. On Windows switch that on under
  Settings > System > Display > Use HDR. Lamps, neon, sun and glints then go brighter than white. The settings page says how much
  brighter your screen can go and shows plain white next to HDR white: if both look the same, HDR isn't getting through. The
  game starts on DirectX 12 on Windows, because Vulkan has no HDR there; in Godot's project settings it can be set back.
- **Save & Quit to Main Menu** in the pause menu saves and goes back to the title screen.
- **Save files:** **Download Save File** in the pause menu saves your game to a file on your computer, and
  **Load Save File...** (pause menu or main menu) loads it back, photos included. Handy for the web version if
  you clear your browser data.
- **Growth:** buy more tanks (20/40/75/125 gal, saltwater/reef tanks and the shark tank) and shelves, put them
  wherever you like, buy upgrades (auto-feeders, UV sterilizers, advertising, music, express delivery...), licenses
  (planted, pro equipment, cichlid, reef, exotic, shark) and three store expansions. Hire a
  **Cashier**, **Aquarists** (tank maintenance) and **Stockers** (carry delivery boxes to the storage rack, refill shelves from it and put new products on empty slots)
  from day one; they're paid a daily wage. Aquarists feed, clean, change water, treat sick fish and release
  fish from fish boxes into tanks that have room (same species first); with nothing to do they wait in the back room.
- **Receipt printer:** every sale prints a receipt that feeds out of the printer and goes to the customer.
- **Take over the till any time:** press E at the register while a cashier is working and they'll step into the back room until you're done, then return.
- **Customers have FinFeed accounts:** tap a name to see their page, follow them, and recognize regulars who come back.
- **Back room doors:** the stockroom is behind swinging "Employees Only" doors that open by themselves for you and your staff.
- **Applicants:** three people ask for work every morning (Staff app). Each has two skills, maybe a trait or two and their own pay, and all of
  it changes how they work. A job ad ($25) brings in three people for one job. Staff learn on the job and may ask for a raise.
- **Quieter staff checkout:** when a hired cashier works the till its beeps and coins come from the counter,
  quieter than when you run it yourself.

## Content

- 65 fish species (freshwater community fish, cichlids, bottom dwellers, shrimp, snails, exotics, saltwater fish, inverts, 4 sharks, 3 stingrays and 4 jellyfish).
- 28 live plants, corals and anemones, 15 decorations, 9 substrates, and 100+ store products across 11 categories.

## Project layout

```
scripts/autoload/data.gd   catalog: products, fish, plants, decor, fixtures, upgrades, staff
scripts/autoload/game.gd   state: money, time, bills, orders, save/load
scripts/main.gd            world building and the simulation loop
scripts/player.gd          first-person controller and carrying
scripts/world/             tank, fish, shelf, register, box, truck, customer, employee, item_vis
scripts/ui/hud.gd          HUD and all menus
assets/labels.webp         printed packaging artwork (drawn by tools/label_art/make_labels.js)
shaders/                   fish patterns, swaying plants, floor tiles
tests/                     headless smoke test and screenshot scripts
```

Run the automated smoke test (fast-forwards three days):

```
godot --headless --path . res://tests/smoke_test.tscn
```

The stone surfaces on the gravel come from [ambientCG](https://ambientcg.com) scans (Ground111, Rock020, Rock050; CC0, free for any use).
