# Gravity Flip → Playdate Catalog (no local SDK needed)

You can't install the Playdate SDK, so we compile the `.pdx` in the cloud with
GitHub Actions, download it, and upload that file to the Playdate Catalog.

## A) Build the .pdx in the cloud (one-time setup)

1. Create a new repo on **github.com** (e.g. `gravity-flip-playdate`).
2. Upload the contents of this `GravityFlip-Playdate/` folder so the repo root contains:
   ```
   Source/main.lua
   Source/pdxinfo
   .github/workflows/build-pdx.yml
   ```
   (Easiest without git: on the repo page → "Add file" → "Upload files" → drag the
   folder contents in. Upload the `.github` folder too — if GitHub hides it, create
   the file manually via "Add file → Create new file" and paste the path
   `.github/workflows/build-pdx.yml`.)
3. The build runs automatically on push. Open the **Actions** tab → latest run →
   **Artifacts** → download **GravityFlip-pdx** → unzip to get `GravityFlip.pdx`.
   (You can also re-run it anytime via "Run workflow".)

If the compile step shows an error in the log, send me the log text and I'll fix the code.

## B) Submit to the Playdate Catalog

1. Go to **play.date** and sign in with your Panic account (the Catalog
   submission area is under your developer account).
2. Start a **new Catalog submission** and upload `GravityFlip.pdx`
   (zip it if the form asks for a `.zip`).
3. Fill in the listing — title, description, category, price (free or paid).
   You can reuse the text from your App Store `store-listing.md`.
4. Upload the required art (Catalog shows the exact sizes in the form):
   - app/launch icon + a Catalog card image + a few gameplay screenshots.
   - I can generate 1-bit card art + screenshots for you on request.
5. Submit. Panic reviews Catalog games before they go live.

## Notes
- The `.pdx` built on Linux is the correct, device-ready format for Catalog.
- Sideloading to your own Playdate (to test first) is also possible: play.date →
  account → **Sideload**, upload the same `.pdx`.
- Bundle ID is set in `Source/pdxinfo` (`com.nikolai.gravityflip.playdate`).
