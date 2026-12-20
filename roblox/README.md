# Fish Store Tycoon (Roblox spin-off)

A multiplayer fish-store tycoon for Roblox, a spin-off of the Godot fish-store game.
Up to 6 players share one street; each gets their own store.

## Open it in Roblox Studio

1. Install **Roblox Studio** (free) from https://create.roblox.com and sign in.
2. Download **`FishStoreTycoon.rbxlx`** from this folder.
3. In Studio: **File > Open from File...** and pick `FishStoreTycoon.rbxlx`.
4. Press **Play** (F5) to test it. To test with friends' stores side by side, use
   **Test > Clients and Servers** with 2-3 players.

Everything (the street, stores, tanks, fish, customers) is built by the scripts when the game
starts, so the editor looks empty until you press Play.

### Saving progress
Saving uses Roblox DataStores. While testing in Studio, turn on
**Home > Game Settings > Security > Enable Studio Access to API Services**, or progress won't save
(the game still runs). Saving works automatically once the game is published.

## Publish it

1. **File > Publish to Roblox**, give it a name, description and icon.
2. On https://create.roblox.com/dashboard/creations open the experience and set it to **Public**.
3. Set up the shop (next section) so you can earn Robux.

## Making money (Robux → real money)

The game already has a **SHOP** button and a Shop tab on the store computer. Every item is switched
off until you give it an id, so nothing is for sale until you set it up.

**1. Create the items** at https://create.roblox.com/dashboard/creations → your experience →
**Monetization**:

| Kind | Key in `Config.lua` | What the buyer gets | Suggested price |
|---|---|---|---|
| Game Pass | `double_cash` | 2x money from every sale, forever | 449 R$ |
| Game Pass | `vip` | +10% money, customers come 25% more often, gold VIP sign and name tag | 349 R$ |
| Game Pass | `free_cashier` | a free cashier from day 1, no wages | 199 R$ |
| Game Pass | `instant_delivery` | orders arrive in 3 seconds | 149 R$ |
| Developer Product | `cash_small` / `cash_medium` / `cash_large` | 1,000 / 6,000 / 30,000 store cash (can be bought again) | 49 / 199 / 599 R$ |
| Developer Product | `spa_day` | cleans every tank and cures all sick fish | 75 R$ |

Passes: **Passes → Create a Pass**. Products: **Developer Products → Create**. Copy each new id.

**2. Paste the ids** into `src/shared/Config.lua` (`C.GAME_PASSES` and `C.DEV_PRODUCTS`, the `id = 0`
fields), then run `python3 build.py` and reopen the place (or edit the scripts straight in Studio).
Prices shown in-game are read from Roblox, so you only set them in the dashboard.

**3. Free extras that also pay you:**
- **Premium Payouts:** Roblox pays you automatically for time Premium members spend in your game.
  Premium players also get +10% cash in-game, which encourages them to play.
- **Private servers:** Monetization → Private Servers → set a monthly price (for example 100 R$).
- **Daily login reward:** a 7-day streak of free cash (starting on the second day you play) keeps players coming back. It's free; players
  don't pay for it.

**4. Cashing out (DevEx):** Robux become real money through the Developer Exchange
(https://create.roblox.com/dashboard/devex). Roblox keeps 30% of each sale. To cash out you need
at least 30,000 earned Robux, to be 13 or older, a verified email and ID, and an account in good
standing. Check the DevEx page for the current rate and rules.

Keep it fair: sell perks and shortcuts, never anything you can only get by paying, and don't push
players to buy. Roblox can remove games and stop payouts for manipulative monetization.

## Phones and slow devices

The game is set up to run on phones:
- **Streaming** is on, so each device only loads the area around its player.
- **Fish detail:** fish get full detail only in tanks near the camera. Tanks further away use 3-part fish that update every other frame. Distant tanks aren't animated at all. On phones these distances are shorter.
- **Screen size:** the interface scales down to fit small screens, and the store computer fills most of a phone screen.
- **Phone controls:** keyboard hints are hidden on phones. Use the on-screen prompt buttons instead.

## How to play

- **Order stock** at the ORDER computer on the counter (fish, supplies, upgrades, staff).
- A truck brings your order; boxes appear on the yellow **delivery pad** out front.
- **E** to pick up a box, carry it to a **shelf** (supplies) or a **tank** and press **E** there to use it (fish, plants,
  decorations, filters, heaters, lights, gravel). **G** drops it. Spare boxes go in **storage** at the back.
- Customers pick fish from tanks and items from shelves, then queue at the **register**: press E there
  to check them out (or hire a Cashier).
- Look after tanks: **Q** feed, hold **F** to clean, **R** to remove dead fish or treat sick ones
  (needs Fish Medicine). Dirty tanks make fish sick; sick fish die; customers hate dead fish.
- Livebearers (guppies, platies, mollies, swordtails) have babies in clean, fed tanks.
- The store closes at 8 PM: you get a report of sales, bills (rent, electricity, water) and wages.
- Sales give XP. Levels unlock new fish, supplies, upgrades and staff.

## Editing the game

All the code is in `src/`:

| File | What it does |
|---|---|
| `src/shared/Config.lua` | All numbers: fish, products, prices, upgrades, staff, bills, day length |
| `src/shared/FishModel.lua` | Builds the fish models |
| `src/server/init.server.lua` | Server start: plots, players, clock, saving |
| `src/server/Stores.lua` | Store logic: tanks, shelves, boxes, deliveries, staff, night report |
| `src/server/Customers.lua` | Customer AI |
| `src/server/Builder.lua` | Builds the town, store buildings, tanks, shelves, truck |
| `src/server/Npc.lua` | Customer/staff avatars and walking |
| `src/server/Save.lua` | DataStore saving |
| `src/client/Client.client.lua` | HUD, order computer, report, notifications, swimming fish |

After editing, run `python3 build.py` to rebuild `FishStoreTycoon.rbxlx`.
If you use **Rojo** (`rojo serve`), `default.project.json` syncs `src/` straight into Studio.
