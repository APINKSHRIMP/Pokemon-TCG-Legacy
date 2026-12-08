# Putting the game on your iPhone (no Mac, no paid developer account)

How it works:
1. **GitHub builds the app shell once.** A free GitHub Mac machine compiles the Godot
   engine into an iPhone app with your project settings but **no game data**. It only
   checks out `project.godot`, the export presets and the icon, so no assets or `.import`
   files ever go to GitHub.
2. **Your PC adds the game.** `make_ipa.py` exports the game data (about 3.7 GB) with
   your local Godot and puts it into the shell. This takes about 2 minutes.
3. **Sideloadly installs it** over USB, signed with your normal Apple ID. A free Apple
   ID's signature lasts **7 days**, then you re-sign it (about 1 minute). Saves are kept.

For later game updates you only repeat step 2 and the Sideloadly install. You only need a
new shell if you change the Godot version or the project's display settings.

---

## A. Get the shell (once)

1. On github.com, open the repo and go to the **Actions** tab, then **iOS shell build**.
   Click **Run workflow** and then the green **Run workflow** button. It takes about 10 minutes.
2. Open the finished run, scroll to **Artifacts** and download **PokemonTCGLegacy-shell**
   (a `.zip`). Leave it zipped.

If a run fails, open the step with the red ✗ and send Claude the error text.

## B. Build the full app on your PC

In PowerShell, from the project folder:

```powershell
py -3 .github\ios\make_ipa.py "$env:USERPROFILE\Downloads\PokemonTCGLegacy-shell.zip"
```

That saves the shell and writes `C:\PKM TCG LEGACY\iOS Builds\PokemonTCGLegacy.ipa`.
After the first time, you don't need to pass the shell again:

```powershell
py -3 .github\ios\make_ipa.py
```

It briefly adds the iOS preset to `export_presets.cfg` and `project.godot` and restores
both as soon as Godot finishes. Avoid saving project settings in the editor during those
2 minutes.

## C. One-time PC setup for installing

1. Install **Sideloadly** from its official site (sideloadly.io). Its download page says
   which Apple drivers Windows needs. Typically that's iTunes and iCloud from apple.com,
   **not** the Microsoft Store versions.
2. Plug the iPhone in with a cable, unlock it and tap **Trust** on the phone.

## D. Install with Sideloadly

1. Open Sideloadly and drag `PokemonTCGLegacy.ipa` onto it.
2. **iDevice**: your iPhone. **Apple account**: your normal Apple ID email.
3. Optional, under **Advanced options**: set **App name** to `Pokémon TCG Legacy`.
4. Click **Start**. Type your Apple ID password and 2FA code into Sideloadly yourself.

## E. One-time iPhone setup

1. **Settings → Privacy & Security → Developer Mode → On**. The phone restarts. Confirm **Turn On**.
2. **Settings → General → VPN & Device Management**, tap your Apple ID, then **Trust**.
3. Open the game. Pair your controller in **Settings → Bluetooth** as usual.

## Every 7 days

The app stops opening when the signature expires. Install the **same `.ipa` again** with
Sideloadly and the same Apple ID. Saves are kept. Sideloadly can also refresh it
automatically over Wi-Fi while the PC is on.

## Notes

- **Save backups:** saves live in the app's Documents folder, which shows up in the
  **Files** app under *On My iPhone*.
- **Free Apple ID limits:** up to 3 sideloaded apps at once, re-sign every 7 days.
- **Files:** `.github/workflows/ios_build.yml` (shell build), `.github/ios/ios_preset.cfg`
  (bundle ID, version, files to leave out), `.github/ios/make_ipa.py` (PC step).
