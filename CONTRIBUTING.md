# Contributing

You need Xcode 16 or later.

```bash
swift test
swift run Critter --demo   # invented chats; only the studio saves anything or opens Claude
swift build && python3 bench/server.py   # every critter in a browser page, with pretend chats to set it off
swift run Critter --dump   # prints your real chats and their states
```

`--dump` shows your chat titles, so remove them before you paste its output into an issue.

## How it fits together

| Folder | Does |
|---|---|
| `Sources/CritterCore` | Reads Claude's files and decides each chat's state and who is next. Foundation only. |
| `Sources/Critter` | The critter, its notes, the menu bar, notifications and the shortcut. |

A `Snapshot` is every chat worth showing at one moment. `Poller` takes one each second while Claude is in front, and every three seconds otherwise. `WaitingQueue` puts the chats in order, `NewsDesk` decides what counts as news, and `Lookout` moves the critter.

The studio is a folder that the app and Claude share. `StudioGuide` is what Claude reads, `StudioTool` is the `critter` script it runs, `DesignFile` checks what it drew, and `Studio` shows it. Set `CRITTER_STUDIO` to another folder to try it without touching your own critters.

## Draw a critter

This is for critters that come with the app. To make one for yourself, use the studio.

Every critter is a `Design` in `Sources/Critter/Design.swift`. It's made of rows of letters, one per cell, up to 20 wide and 17 tall:

```swift
body: [
    "...GGGG......GGGG",
    "..GWWWWG....GWWWWG",
    "..GEEWWGGGGGGEEWWG",
```

`paints` gives each letter a colour, and a dot is empty. A design needs a body, a body for when a chat is waiting, a sleeping pose and three sets of legs. Face it left, or straight ahead. It can also have an `act`, a list of `Beat`s that loops while it's out and a chat is waiting, a `pace` below 1 to walk slower, and `leans` to peek sideways. Add it to `Design.all`, and the menu and tests pick it up. `swift run Critter --lineup docs/critters.png` redraws the picture in the README.

## Releasing

1. Change `VERSION`.
2. Run `scripts/package.sh`. It builds for Apple silicon and Intel, then writes `dist/` and `Formula/critter.rb`.
3. Record the scene again if the scene changed: `swift scripts/record-showcase.swift build/Critter.app/Contents/MacOS/Critter docs/showcase.gif`
4. Commit, then publish the files: `gh release create "v$(cat VERSION)" dist/Critter.zip dist/Critter.zip.sha256`
5. Copy `Formula/critter.rb` to `Formula/` in `kaistokes/homebrew-tap`.
