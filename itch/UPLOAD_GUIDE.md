# Putting Aquarium Shop Simulator on itch.io

Everything in this folder is ready to upload:

| File | What it's for |
| --- | --- |
| `cover.png` | Cover image (630×500, itch.io's size) |
| `screenshots/*.png` | Screenshots for the page (upload them in order) |
| `STORE_PAGE.md` | Title, tagline, tags and description to paste in |

The game builds come from GitHub (step 1).

## 1. Get the game builds

Open the repository on GitHub → **Actions** → **Build itch.io release** → the latest green run →
download **itch-builds** at the bottom. Unzip it once; inside are four zips. Upload those four zips to
itch.io as they are (don't unzip them):

- `aquarium-shop-simulator-windows.zip`
- `aquarium-shop-simulator-macos.zip`
- `aquarium-shop-simulator-linux.zip`
- `aquarium-shop-simulator-web.zip` (the browser version)

To build them on your own computer instead, install Godot 4.3 with its export templates and run
`GODOT=/path/to/godot tools/build_release.sh`; the zips land in `export/itch/`.

## 2. Make an itch.io account

Sign up at itch.io, then go to **Settings → Payments** and connect PayPal or Stripe so you can get paid.
If you're under 18, a parent or guardian has to own the payment account.
itch.io also asks for tax info (a short form) before your first payout.

## 3. Create the project

Dashboard → **Create new project**, then fill it in from `STORE_PAGE.md`:

1. Title, project URL (`aquarium-shop-simulator`), short description.
2. **Kind of project:** Downloadable, or HTML if you want it playable in the browser (see step 4).
3. **Pricing:** see "Price" below.
4. **Uploads:** upload the three desktop zips and tick the matching platform box on each
   (Windows / macOS / Linux).
5. Paste the description, set the genre to **Simulation**, add the tags.
6. Upload `cover.png` and the screenshots.
7. Save as **Draft**, check the page, then set it to **Public**.

## 4. Browser version: free demo or not?

Anything playable in the browser on itch.io can be played **for free** by anyone, so if you charge money,
**don't** upload the web zip as playable yet. Two options:

- **Paid game (recommended once you have a demo):** upload only the desktop zips. Later, a free demo that
  stops after a few days can go in the browser to pull people in.
- **Free with donations (fastest way to get players):** set Kind of project to HTML, upload the web zip,
  tick "This file will be played in the browser", set the viewport to **1280×720** and turn on
  **Fullscreen button** and **Click to launch in fullscreen**. Set Pricing to "No payments" or
  "Donations" (or $0 with a suggested amount).

**Important:** the full game is also free on your GitHub Pages site (probably `navlolz.github.io/game`, built from
the `docs/` folder). If you sell it on itch.io, turn that off (repository Settings → Pages) or replace it
with a demo, or people can just play it there for free.

## Price

Small indie store simulators on itch.io usually sell for **$3-$10**. A good start:
**$4.99**, with "Allow people to pay more" turned on. You can run a launch sale (Edit game → Sales),
for example 40% off for the first week.

## 5. Get people to see it

- Post a short clip of fish swimming / the checkout to r/IndieGaming, r/aquariums, r/simulationgames,
  TikTok and YouTube Shorts. Aquarium fans love seeing planted tanks.
- Join an itch.io game jam or "cozy games" bundle when one comes up.
- Answer every comment on the itch.io page; ratings and comments help the game show up in itch.io's
  browse pages.

## Updating the game later

Push a tag like `v1.0.1` and GitHub builds the zips and makes a Release. To send updates to itch.io
automatically: in itch.io get an API key (Settings → API keys), add it to the GitHub repository as the
secret `BUTLER_API_KEY`, and add a repository variable `ITCH_GAME` set to `yourname/aquarium-shop-simulator`.
