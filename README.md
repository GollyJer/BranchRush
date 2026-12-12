# Branch Rush

Leap between branches, slide through hollow trunks and race your ghost in a first-person squirrel game. Or get up to eight friends together to gather acorns before winter.

## Download and play

| Download | After downloading |
| --- | --- |
| [Windows · 64-bit](https://github.com/GollyJer/BranchRush/releases/latest/download/BranchRush-Windows.zip) | Right-click the ZIP, choose **Extract All**, then open `BranchRush.exe`. |
| [macOS · Apple silicon and Intel](https://github.com/GollyJer/BranchRush/releases/latest/download/BranchRush-macOS.zip) | Unzip and open **Branch Rush.app**. |
| [Linux · x86-64](https://github.com/GollyJer/BranchRush/releases/latest/download/BranchRush-Linux.zip) | Extract the ZIP and run `./BranchRush.x86_64` in the extracted directory. |

These standalone builds work without Steam or Godot. The Windows build is unsigned and the Mac app is ad hoc signed without notarization. Your system may show a publisher warning. [Release history and file checksums](https://github.com/GollyJer/BranchRush/releases)

![A red squirrel in a teal scarf leaps across the forest canopy](assets/title.png)

## Time trials

Select **Time trials** and choose a trail. The clock starts with your first movement or jump. Hold W and Shift together to build speed. Steer with the mouse and use A and D to correct your line. Leap near the last gold arrow with Space. A lower limb offers a way around some gaps. Five acorns give a burst of speed.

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
- **Tag** needs at least two players. Everyone knows who the flying squirrel is.
- **Saboteur** needs at least four players. A hidden flying squirrel wins by catching the whole crew at once or running out the clock. A majority vote against the correct squirrel wins the run for the crew.

### Play with friends

1. Use the same release on each computer. Open **Play with friends** and pick a name.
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
```

The multiplayer check uses four local peers and needs UDP port 27483 free.

To package all three desktop builds on Linux, install the Godot 4.5.2 export templates, Bash, zip and unzip. Run `scripts/package.sh` from the checkout. Set `GODOT` to the editor executable if it is outside your PATH. The ZIP files appear in `build/releases/`.

The **Desktop release** workflow builds and tests all three platforms. A manual run on a branch produces test artifacts. Pushing a version tag such as `v0.1.0` also publishes the packages and checksums to GitHub Releases after the startup checks pass.
