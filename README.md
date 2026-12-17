# Branch Rush

Leap between branches, slide through hollow trunks and race your ghost in a first-person squirrel game. Up to eight squirrels can team up for a Ring Rally or gather acorns before winter.

## [Play in your browser](https://gollyjer.github.io/BranchRush/)

Choose **Time trials → Sunbreak** for a first run. All three trails and **Backyard solo** with optional Cat Chase are playable in a WebGL 2 browser. For multiplayer, download a game build below. Browsers cannot join the game's direct UDP sessions.

- **Phone or tablet** — Turn to landscape. Push the left stick forward, swipe to steer and tap **Jump** at the last gold arrow. Sliding starts on for trials. Tap **Sliding** to stand up for tighter turns.
- **Computer** — Hold **W + Shift**, steer with the mouse and press **Space** to jump. Press **P** to pause or resume.

Use the bottom-right button on the main menu to switch between touch and mouse controls. Records and ghosts stay in this browser when site storage is available.

## Download and play

| Download | After downloading |
| --- | --- |
| [Android · 64-bit](https://github.com/GollyJer/BranchRush/releases/download/v0.2.0/BranchRush-Android.apk) | Open the signed APK on Android 7 or newer and tap **Install**. If prompted, allow installs from the app you used to open the APK. |
| [Windows · 64-bit](https://github.com/GollyJer/BranchRush/releases/latest/download/BranchRush-Windows.zip) | Right-click the ZIP, choose **Extract All**, then open `BranchRush.exe`. |
| [macOS · Apple silicon and Intel](https://github.com/GollyJer/BranchRush/releases/latest/download/BranchRush-macOS.zip) | Unzip and open **Branch Rush.app**. |
| [Linux · x86-64](https://github.com/GollyJer/BranchRush/releases/latest/download/BranchRush-Linux.zip) | Extract the ZIP and run `./BranchRush.x86_64` in the extracted directory. |

These standalone builds work without Steam or Godot. The Windows build is unsigned and the Mac app is ad hoc signed without notarization. Your system may show a publisher warning. [Release history and file checksums](https://github.com/GollyJer/BranchRush/releases)

![A red squirrel in a teal scarf leaps across the forest canopy](assets/title.png)

## Android controls

Play in landscape. Try **Time trials → Sunbreak** first. Push the left stick forward, swipe across the open area to look around and tap **Jump** at the last gold arrow. Sliding starts on for trails. Tap **Sliding** to stand up for tighter turns and **Slide** to tuck again. **Reset** takes you back to the checkpoint. The pause menu includes a steady camera option.

In the Backyard, tap **Turn** to face the other way, **Throw** to toss an acorn and the perk names along the bottom to buy upgrades. The flying squirrel can hold **Jump** to glide and tap **Pounce** or **Trap**. In Saboteur, tap **Bell** at home and then tap a name to vote.

## Ring Rally

Choose **Play with friends**. One player hosts a direct game and clicks **Mode** once from Co-op for **Rally · Sunbreak**. Keep clicking to try the other two trails. Everyone needs the same version.

The crew has **90 seconds** to fly through every gold ring and get at least one squirrel across the finish. Any teammate can grab a missed ring. You can follow a friend through a turn without bumping into them. If rings are missing when you finish, you return to the approach to the first one the crew needs. Press **R** to retry a jump from the last checkpoint. The team clock keeps running.

## Time trials

Select **Time trials** and choose a trail. The clock starts with your first movement or jump. Hold W and Shift together to build speed. Steer with the mouse and use A and D to correct your line. Leap near the last gold arrow with Space. A lower limb offers a way around some gaps. Five acorns give a burst of speed.

Release Shift to turn more sharply while coasting. Jump at the lip for extra reach, then hold Shift as you land downhill to carry more speed. Gold rings give another burst. Earn a **trail crown** by collecting every ring, finishing within the gold time and avoiding resets in one run. Press **V** during play for a steady camera.

| Trail | Length | Gold | Silver | Bronze |
| --- | ---: | ---: | ---: | ---: |
| Sunbreak | 466 m | 19 s | 28 s | 45 s |
| Foxglove Hollow | 667 m | 27 s | 40 s | 64 s |
| Stormcrow Ridge | 890 m | 35 s | 51 s | 85 s |

Press **R** to return to the last checkpoint with the clock running. **T** restarts the whole trail. A fall also resets you at the last checkpoint. Finish once to save your fastest time and race your ghost on the same computer. Split times compare your pace with that run. A negative split means you're ahead.

## Backyard

Fill the Great Hollow before winter. A solo run takes 45 acorn points in ten minutes. Each additional crew member adds 20 to the goal. Golden acorns count for three and rescue a dizzy teammate.

- **Backyard solo** lets you race your personal best with the house cat on or off.
- **Co-op** supports up to eight squirrels. The host can choose Cat chase to add the house cat.
- **Tag** needs at least two players. The chaser is marked in red. Landing a pounce shortens the wait for the next one.
- **Saboteur** needs at least four players. A hidden flying squirrel wins by catching the whole crew at once or running out the clock. The Saboteur can bank acorns to steal up to two stash points every 20 seconds. A correct majority vote wins the run for the crew. A wrong majority vote costs up to five points.

### Play with friends

1. Use the same release on each device. Open **Play with friends** and pick a name.
2. One player selects **Host direct game** and shares their address with the group.
3. Everyone else enters that address and selects **Join direct game**. The host picks a mode and starts the run.

The easiest setup is on the same local network. Across the internet, the host needs a reachable address on UDP port 27483. The standalone builds use direct connections without matchmaking or Steam invites.

## Backyard controls

| Input | Action |
| --- | --- |
| WASD or arrows, mouse | Move and look from your squirrel’s eyes. Every run starts in first person |
| Ctrl or Shift | Slide downhill and keep momentum uphill |
| Space | Jump. The flying squirrel can hold to glide |
| Q, right mouse | Turn around, look behind |
| E | Throw one acorn in the direction your squirrel faces |
| 1, 2, 3 | Buy speed, jump or carrying upgrades. Chasers upgrade pounces and traps in the third slot |
| Left mouse, F | Pounce or set a trap as the flying squirrel |
| B, then number keys | Call a vote at the Great Hollow, then select a player |
| Esc, M, F11 | Menu, mute, fullscreen |

Bank by entering the teal ring or throwing through it. Running into a trunk climbs it. Mushrooms launch you back into the canopy. Run through a dizzy squirrel to help them up. Perks reset with every run.

## Development

Open `project.godot` in Godot 4.5.2. For local Steam integration testing, use the GodotSteam MultiplayerPeer 4.16.2 editor and matching 4.5.1 templates. Development builds use test App ID 480 unless Steam supplies `SteamAppId`.

```sh
godot --headless --import
godot --headless -s tests/run.gd
godot --headless -s tests/trials.gd
godot --headless -s tests/multiplayer.gd
godot --headless -s tests/rally.gd
godot --headless -s tests/live.gd
godot --headless -s tests/touch.gd
```

Run the network tests one at a time with UDP port 27483 free. They exercise four backyard peers, shared ring captures, and two complete game scenes playing a rally and rematch.

To package all three desktop builds on Linux, install the Godot 4.5.2 export templates, Bash, zip and unzip. Run `scripts/package.sh` from the checkout. Set `GODOT` to the editor executable if it is outside your PATH. The ZIP files appear in `build/releases/`.

The **Desktop release** workflow builds and tests all three platforms. A manual run on a branch produces test artifacts. Pushing a version tag such as `v0.1.0` also publishes the packages and checksums to GitHub Releases after the startup checks pass.

### Android packaging

Configure the Android and Java SDK paths in Godot 4.5.2 and install its Android export templates. On Linux, put JDK 17 and Android SDK Build Tools 35.0.0 on your PATH. The Android preset exports an unsigned APK for ARM64 and x86-64. Run `scripts/package-android.sh` to test touch input, export, sign, verify and write the APK and SHA-256 file to `build/releases/`.

Set `BRANCH_RUSH_KEY_DIR` to a private directory outside the repository containing a PKCS#12 keystore named `release.p12` with alias `branchrush` and a file named `pass` containing its password. Keep a secure backup. Use the same key and increase `version/code` for updates. The desktop workflow does not sign Android releases.

### Live browser preview

Install the Godot 4.5.2 web export templates and Python 3.10 or newer. From the checkout you want to edit, run `python3 scripts/preview.py` and open [the local preview](http://127.0.0.1:4780/). Set `GODOT` to the editor executable if it is outside your PATH. Use `--port` to run a second checkout on another port.

Save a change in `game/`, `assets/` or `web/` to refresh connected tabs. Existing GDScript edits reuse the exported assets. A failed Godot build keeps the previous version playable and prints the error in the terminal. The preview restarts the current trail or Backyard mode from the beginning. Click once to recapture the mouse after a restart. A manual refresh returns to the main menu.

The server listens only on loopback. It follows the working files, including uncommitted edits. Stop it with Ctrl+C. GitHub Pages uses the separate release build below.

### Web publishing

With the Godot 4.5.2 web export templates installed, run `scripts/package-web.sh` on Linux. Serve `build/web/` over HTTP or HTTPS with the `application/wasm` MIME type for WebAssembly. The single-threaded export works on static hosting without cross-origin isolation headers.

The **Browser game** workflow builds and deploys to GitHub Pages on game changes to the `public` branch. Run it manually on that branch to republish. Only the generated web folder is deployed.
