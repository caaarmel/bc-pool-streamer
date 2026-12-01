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
- On branch `claude/name-and-icon` (2026-12-01), in a pull request:
  - Our name ("Pool Streamer", a working name) and an icon made from the Billiards Collective mark with a red live dot.
  - The extras hidden. Settings shows only Streams, Scenes, Camera, Moblink, DJI devices, GoPro and Recordings. The quick buttons are Mute, Lock screen, Portrait, Reload browser widgets, Snapshot and Instant replay on the first page, with Mic, Record, Bitrate, Grid, DJI devices and GoPro on the second. The Moblin store button is gone from the main screen.
  - A **Scoreboard** screen at the top of Settings: pick the Billiards Collective bracket (it lists the events that are on, from tournaments.billiardscollective.com; you tap one, then tap a team to follow, or a table, or the event's stream tables), CenTex, UPL, Quick Courier (Trinity), a Rack Em App table, or paste any other link, then "Put it on the stream". It keeps one web page overlay at 1920x1080 and adds it to every scene, so nobody opens Scenes or Widgets.
  - "Show all settings" at the bottom of Settings brings everything back. Nothing was deleted.

## Next up
1. Carmel tries the cut-down app on the iPad and says what is still too much or now missing.
2. Main screen: camera with the scoreboard, Go live, Mute, Zoom, Lock. Nothing else.
3. One setup screen in plain words: where the stream goes and the scoreboard link.
4. Landscape and portrait.
5. A full test stream before the ACS playoffs (Dec 5-6).

## Waiting on Carmel
- The app icon: the Billiards Collective design system has its own app icons (`bc-app-icon`) and says nothing is added to the cube and no other colours are used. The current icon is the mark with a red dot added by Claude, which breaks both. Swap to the brand's own icon?
- One place for the scoreboard (2026-12-01): the teal Score button beside the gear opens the whole Scoreboard screen: which scoreboard, who to follow, and where it sits in portrait. It is no longer in Settings. Built and installed; not yet seen on the iPad.
- DigitalPool works like the bracket (2026-12-01): choose "DigitalPool tournament", paste the tournament's link or the match link a player is texted (or tap a listed tournament), then follow a match, a player or a table. It uses `stream.billiardscollective.com` (bc-broadcast's follow links). The live addresses were checked from the Mac against the practice tournament; not yet tried on the iPad. Limits: only tournaments loaded on a deck plus the practice tournament can be followed. Its tall portrait layout is live (caaarmel/bc-broadcast#42, merged 2026-12-01) and takes the same layout choices as the bracket's; checked in a browser, not yet seen on the iPad.
- Moblink is back in Settings (Carmel, 2026-12-01).
- The camera screen has three places to go (the icons, the gear, the red Setup button) and that is confusing (Carmel, 2026-12-01). Proposed, not built: icons for what you touch during a stream, the gear for what you set once, and the red button only ever for going live.
- Portrait works on the iPad (Carmel's screenshot, 2026-12-01): the Portrait button gives a real vertical stream and the bracket's tall scoreboard (caaarmel/bc-bracket#32, merged and live) lines up over the camera. It can't be switched while live or recording. The thin white line with an arrow across the screen is Moblin's chat divider. It was hidden, then put back because Carmel uses it to line up the shot. The tall scoreboard was in the way of the table (Carmel); a smaller one near the top is in caaarmel/bc-bracket#33, not merged. Still open: tall layouts for the other scoreboards (CenTex, UPL, Quick Courier; Rack Em App's is theirs).
- The Scoreboard screen still lists Carmel's own sources by name (CenTex, UPL, Quick Courier). For a players' app it should be organised by where the match lives (a Billiards Collective bracket, DigitalPool, Rack Em App, any link). Which of her own stay on the list is her call.
- The app's real name.
- A look at the cut-down app: what is still too much, what is missing.
- Player branding: what a player would put on their own stream (name, photo, logo, sponsors), and whether it comes from their profile in our bracket or is typed into the app.

## Decisions
- 2026-12-01: CueScore and DigitalPool are two different organisations and must be two separate choices in the app, never one combined option (Carmel). Each now has its own choice, its own tournament list and its own pick.
- 2026-12-01: Links can be shared to the app from the iOS share sheet and turned into a scoreboard (Carmel). Built: a share extension ("Pool Streamer" in the share sheet) hands the link to the app, which opens the Score screen on it. Carmel's first try from the share sheet did not carry the link over (2026-12-01). It now goes through storage the app and its share piece both reach (an app group, which the free account does allow): the share piece saves the link, and the app picks it up when it comes to the front, whether or not the share piece manages to open the app itself. Not yet tried again on the iPad.
- 2026-12-01: CueScore is live as a second scorekeeper (caaarmel/bc-broadcast#43, merged). A cuescore.com tournament link pasted into the app is recognised; checked from the Mac on the live address with the finished San Antonio Women's Open. Only tournaments listed for following work, and a series' own page (probilliardseries.com) is not readable. Matches in sets show sets, with the set's racks when the scorer enters them. Not yet seen on a live CueScore event.
- 2026-12-01: The way in for a player is the event being shared with them, not a match link: at events scored on CueScore (the Pro Billiard Series, for one) there are tablets at the tables and no link per match. The app should recognise whose event it is from the link and go from there (Carmel). Built for our bracket, DigitalPool and Rack Em App: one "Were you sent a link?" box at the top of the Score screen, then "Which one is you?". CueScore joins when its source is live in `bc-broadcast`.
- 2026-12-01: Add a second scorekeeper beside DigitalPool, in the same formats (Carmel). Her example, the Pro Billiard Series, is scored on CueScore (cuescore.com), which has a public data address. It is being added as a source in `bc-broadcast` by the session that built the follow page; this app then needs little more than a new label, since it already talks to the follow page and not to DigitalPool itself.
- 2026-12-01: The DigitalPool portrait scoreboard works on the iPad (Carmel). The layout choices only show on a portrait stream, since a wide stream's bar isn't adjustable, and there is no "Middle" for up or down: the dead centre of the picture is never the place for a scoreboard (Carmel).
- 2026-12-01: For the rest of this working session, pull requests are merged as soon as they are ready, without asking first, unless Carmel says otherwise (Carmel). It does not carry over to later sessions.
- 2026-12-01: The DigitalPool scoreboard needs a portrait layout too (Carmel). It is to match the bracket's: tall by itself, small, with the same placement choices.
- 2026-12-01: The score and the score's layout must not be two settings in two places (Carmel). Both now live behind the Score button.
- 2026-12-01: Pasting a DigitalPool tournament link must work like the Billiards Collective bracket, not show DigitalPool's own page (Carmel).
- 2026-12-01: Yes to Moblink (Carmel).
- 2026-12-01: Bring back Bitrate, Instant replay, Snapshot and Grid (Carmel). Which page each sits on is Claude's call.
- 2026-12-01: The Scoreboard button is the heart of the app and its icon was not obvious (Carmel). It is now filled in teal with "Score" under it (Claude's call on the look).
- 2026-12-01: Carmel asked whether ready-made scenes like Back, Front and PiP make sense for players who aren't technical. Claude's view: yes, three with plain names and no scene editing. The names are short: Table, Me, Both (Carmel). Not built.
- 2026-12-01: Reload browser widgets belongs on the first page of buttons (Carmel).
- 2026-12-01: Placement buried in Settings is not usable, least of all in portrait; it belongs on the camera screen (Carmel).
- 2026-12-01: Top middle is not a standard place for the scoreboard, and the right place depends on where the table is in the shot, so the streamer must be able to move it (Carmel). Three pickers with fixed choices, starting at top left, are Claude's call.
- 2026-12-01: Keep the white line on the camera screen; it helps line up the shot (Carmel).
- 2026-12-01: Portrait has less room, so the streamer should be able to adjust how the scoreboard looks (Carmel). Proposed, not built: a few fixed choices (size, top or bottom, how much detail), not a free editor (Claude).
- 2026-12-01: The aim is to draw every scoreboard in our own design from the original score data, as was done for CenTex and UPL from DigitalPool (Carmel). Proposed, not built: one scoreboard page with sources feeding it and looks on top (Claude).
- 2026-12-01: Sharing or pasting a match link, like the one DigitalPool texts a player, should be enough: the app offers to follow that match, a player in it, or the tournament and then a player or table (Carmel). The practice tournament is `tuesday-night-9-ball-tablet-test` on DigitalPool. `bc-broadcast`'s reader already accepts its tournament link and its tournament-builder link, and reads its players, tables and matches (checked 2026-12-01, read-only). Not built; still needed is the exact form of the match link DigitalPool texts a player.
- 2026-12-01: DoggedIt Live Streaming was free. Carmel's read is that it stalled because its developer had no incentive to keep it going, not because streamers wouldn't use it (Carmel). So the open question for this app is what pays for its upkeep, not whether to charge for the download.
- 2026-12-01: The app needs a real portrait mode for people's phones (Carmel).
- 2026-12-01: This is an app for players to use, not one tailored to Carmel and her own events. CenTex can stay because those are her tournaments. DigitalPool belongs on the Scoreboard screen as a source: an easy way to read the tournament from its link, with the same follow-a-table and follow-a-player choices as the Billiards Collective bracket (Carmel). Not built; it needs a follow link and a public list in `bc-broadcast` first.
- 2026-12-01: CenTex should work the same way as the bracket: follow a table or follow a player (Carmel). Not built. It is work in `bc-broadcast` first (a follow link on the overlay and a public list of tables and players), then a small change here.
- 2026-12-01: The two bracket pull requests the app depends on (caaarmel/bc-bracket#30 for tables, #31 for teams) were merged and are live (Carmel). On the practice event the team and table links answer with the right match; not yet seen over the camera.
- 2026-12-01: On a bracket the streamer follows a team or a player first, the stronger reason to use the app; a local streamer who stays put follows a table. Both are offered, teams listed first (Carmel).
- 2026-12-01: The Billiards Collective bracket gets the easiest path on the Scoreboard screen, and Quick Courier follows the same way later (Carmel). The app reads the bracket's public event list; nothing was changed in `bc-bracket` (Claude's call).
- 2026-12-01: Putting an overlay on has to be as simple as it can be, for our own overlays: CenTex, the Billiards Collective bracket, Quick Courier and UPL (Carmel).
- 2026-12-01: Beyond the scoreboard, a player should be able to promote and brand themselves on their stream, not only show themselves shooting pool (Carmel). Not built yet.
- 2026-12-01: Buttons that aren't needed all the time go on the second page (Carmel). Which ones go where is Claude's call.
- 2026-12-01: The icon is based on the Billiards Collective mark and design (Carmel). The red live dot is Claude's addition.
- 2026-12-01: Too many buttons and too many settings; the gimmicky ones just take up space. DJI (her Osmo) and GoPro stay, because she uses them (Carmel).
- 2026-12-01: Hidden things sit behind Moblin's own "Show all settings" switch instead of a new one, so the change to Moblin's code stays small (Claude's call).
- 2026-12-01: Working name "Pool Streamer", so it's never mixed up with stock Moblin on the iPad. Easy to change (Claude's call, waiting on Carmel).
- 2026-12-01: The app's bundle name is `com.billiardscollective.poolstreamer`, from `bc-mobile-streamer/docs/mac-setup.md`.

## Gotchas
- The share extension is a new target in the project file (`PoolStreamerShare`, folder `Pool Streamer Share`), added by hand next to Moblin's own. When bringing in Moblin's updates, expect the project file to need a careful merge.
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
