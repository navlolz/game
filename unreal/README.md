# Aquarium Shop Simulator (Unreal Engine 5)

A C++ port of the Godot game in the folder above. Like the Godot version, everything is built from code
(engine basic shapes and coloured materials), so the project has no art assets to import. The Godot
version is untouched and still works.

> **Status: not compiled yet.** This version was written without Unreal Engine available, so the first build
> on your computer may show compile errors. Copy the errors (the first few lines are enough) back to Claude
> and they'll get fixed.

## Opening the project

You need:

- **Unreal Engine 5.3 or newer** (from the Epic Games Launcher).
- A C++ compiler:
  - **Windows:** Visual Studio 2022 with the **"Game development with C++"** workload (in the Visual Studio
    Installer, also tick a Windows 10/11 SDK and the .NET Framework 4.8 SDK if they aren't already).
  - **Mac:** Xcode.

Then:

1. Open `unreal/FishStore/FishStore.uproject` (double-click it, or **Browse** for it in the Epic Games
   Launcher's Unreal Engine > Library tab).
2. Unreal asks to build the missing **FishStore** module: click **Yes**. The first build takes a few minutes.
   - If it says the build failed, right-click `FishStore.uproject` > **Generate Visual Studio project files**,
     open `FishStore.sln`, choose **Development Editor**, and build (Ctrl+Shift+B). The **Error List** shows
     what went wrong.
3. The first time the editor opens, a small Python script (`Content/Python/init_unreal.py`) creates two
   materials in `Content/FishStore/Materials`. Leave them there. If the Output Log says it couldn't make them,
   check that the **Python Editor Script Plugin** is enabled (Edit > Plugins), then restart the editor.
4. Press **Play**. The game starts on its main menu.

In the editor, **Esc** stops Play-in-Editor, so use **Tab** to open the game's pause menu (Esc works in a
packaged build or when you play in **Standalone Game** mode).

## Controls

Same as the Godot version: WASD move, Shift sprint, C crouch (or hold Ctrl), Space jump, mouse look,
E / left click interact, F / right click secondary, Q drop, R pack up a shelf or empty tank, P phone,
H help, Tab or Esc menu. Keys can be rebound in Menu > Controls.

## Saves

The save file uses the same format as the Godot version (`aquarium_shop_save.json`). Unreal keeps it in
`unreal/FishStore/Saved/SaveGames/`. Copy a save from the Godot version there to continue a store in Unreal,
and the other way round.

## What's ported

- The whole store simulation: time of day, weather, customers and their wishes, prices, checkout with cash
  change and card terminal, deliveries by truck, boxes, shelves, the storage rack, tanks with water quality,
  algae, hunger, sickness, medicine, plants and corals, decorations, equipment, breeding and fry.
- Staff (cashier, aquarist, stocker), bills, licenses, upgrades, expansions, decorating, achievements,
  FinFeed reviews and photo posts, phone apps (messages, weather, tank monitor, bank, mobile orders).
- Procedural fish with their colour patterns, swimming, schooling and feeding.

## Not ported yet

- The hand-feeding and gravel-vacuum mini-games (the quick Feed and Water change buttons do the job).
- Sound effects and music.
- Rain/snow particles and lightning (weather still changes the sky, fog and customer numbers).
- The phone camera (photo posts are made from the tank care screen instead), save file import/export
  buttons, the graphics settings screen and the developer console.
- The Godot shaders (fish pattern textures, swaying plants, tiled floor); simpler stand-ins are used.

## Changing the catalog

Fish, products, prices and everything else in the catalog live in the Godot project's
`scripts/autoload/data.gd`. The Unreal version reads a copy in `Content/Data/catalog.json`. After changing
`data.gd`, regenerate the copy from the repository root with Godot 4.3+:

```
godot --headless --path . --script res://tools/export_catalog.gd
```

## Code layout (`Source/FishStore/`)

| File | Port of | What it does |
| --- | --- | --- |
| `FSCatalog` | `data.gd` | loads `catalog.json` |
| `FSGame` | `game.gd` | money, time, weather, bills, orders, staff, keybinds, save/load |
| `FSStore` | `main.gd`, `social.gd` | builds the world; customers, deliveries, staff tasks, FinFeed |
| `FSTank` | `tank.gd`, `fish.gd` | tank simulation and visuals |
| `FSShelf`, `FSBox`, `FSRegister`, `FSTruck` | same names | world objects |
| `FSPeople` | `walker.gd`, `customer.gd`, `employee.gd` | customers and staff |
| `FSPlayer` | `player.gd` | first-person controller |
| `FSHUD` | `hud.gd`, `phone.gd` | all on-screen UI |
| `FSNav` | (Godot navmesh) | grid path finding for customers and staff |
| `FSMk` | `util/mk.gd` | shape and material helpers; Godot metres (Y up) to Unreal centimetres (Z up) |
