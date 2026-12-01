# Pool Streamer (our simplified copy of Moblin)

Status: Building
Last updated: 2026-12-01
Repo: caaarmel/bc-pool-streamer  ·  Live at: Carmel's iPad mini only (installed from her Mac)

## What this is
Our own copy of Moblin, the free streaming app for iPhone and iPad, cut down to what a pool streamer needs: the camera with the scoreboard, Go live, Mute, Zoom, Lock. The plan and the requirements live in `caaarmel/bc-mobile-streamer` (`docs/plan.md` phase 0, `docs/SPEC-001_requirements.md`). Moblin's own code and MIT license notice stay as they are.

## Current state
- Plain Moblin builds on Carmel's MacBook (Xcode 27.2) and runs on her iPad mini (6th generation), signed with her free Personal Team (2026-12-01).
- The whole app built on the free account, watch parts included. Nothing was left out.

## In progress
- Our name ("Pool Streamer", a working name) and a first icon (an 8-ball on felt with a red live dot), on branch `claude/name-and-icon` (2026-12-01).

## Next up
1. Hide everything a pool streamer doesn't need. Hide, don't delete, so Moblin's updates stay easy to bring in.
2. Main screen: camera with the scoreboard, Go live, Mute, Zoom, Lock. Nothing else.
3. One setup screen in plain words: where the stream goes and the scoreboard link.
4. Landscape and portrait.
5. A full test stream before the ACS playoffs (Dec 5-6).

## Waiting on Carmel
- The app's real name, and whether the first icon is fine for now.
- What felt like too much in Moblin the weekend of Nov 8, before anything is hidden.

## Decisions
- 2026-12-01: Working name "Pool Streamer" and a first-pass icon, so it's never mixed up with stock Moblin on the iPad. Both are easy to change (Claude's call, waiting on Carmel).
- 2026-12-01: The app's bundle name is `com.billiardscollective.poolstreamer`, from `bc-mobile-streamer/docs/mac-setup.md`.

## Gotchas
- **The 7-day limit.** With a free Apple ID the app stops opening 7 days after an install and has to be installed again from the Mac. Last install: 2026-12-01, so it stops on 2026-12-08.
- `Config/User.xcconfig` holds the Team ID and is kept out of git. The build fails without it; make it from `User.template.xcconfig`.
- Xcode needs Apple's Metal Toolchain, a separate download: `xcodebuild -downloadComponent MetalToolchain`.
- The first install on a device needs the developer trusted on the iPad: Settings → General → VPN & Device Management.
- Never the iOS simulator (Moblin's own rule, `AGENTS.md`). Build for the iPad over the cable.
- Some cables only charge. If the Mac doesn't see the iPad, try another cable or port before anything else.

## How to run / deploy
Nothing deploys. On the Mac, with the iPad plugged in and unlocked:

```sh
xcodebuild build -project Moblin.xcodeproj -scheme Moblin -configuration Debug \
  -destination 'id=<the iPad's id from: xcrun devicectl list devices>' \
  -allowProvisioningUpdates -allowProvisioningDeviceRegistration
xcrun devicectl device install app --device <id> <path to the built Moblin.app>
```
