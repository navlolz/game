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
3. Optional: make a "2x Cash" **Game Pass** in the dashboard (Monetization > Passes), then put its
   id in `Config.lua` → `C.DOUBLE_CASH_PASS_ID` and rebuild (see below).

## How to play

- **Order stock** at the ORDER computer on the counter (fish, supplies, upgrades, staff).
- A truck brings your order; boxes appear on the yellow **delivery pad** out front.
- **E** to pick up a box, carry it to a **shelf** (supplies) or a **tank** (fish, plants, decorations,
  filters, heaters, lights, gravel). **G** drops it. Spare boxes go in **storage** at the back.
- Customers pick fish from tanks and items from shelves, then queue at the **register**: press E there
  to check them out (or hire a Cashier).
- Look after tanks: **E** feed, hold **F** to clean, **R** to remove dead fish or treat sick ones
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
