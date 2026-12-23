<p align="center"><img src="docs/icon.png" width="128" alt="Critter's icon, a frog peeping over an edge"></p>

<h1 align="center">Critter</h1>

<p align="center">A little critter for your Mac that tells you which Claude chat needs you, and takes you to it.</p>

<p align="center"><img src="docs/showcase.gif" width="760" alt="A small orange critter steps out from the edge of a chat window with a 1 beside it. Pointing at it shows a question from another chat, and clicking the question opens that chat."></p>

When you have several Claude Code chats going, one of them is usually stuck on a question you haven't seen. Critter lives at the edge of Claude's window, watches the rest, and steps out when one of them wants you.

## Install

Critter needs macOS 15 or later, on Apple silicon or Intel.

**Homebrew**

```bash
brew install kaistokes/tap/critter && critter
```

**One command**

```bash
curl -fsSL https://raw.githubusercontent.com/kaistokes/critter/main/install.sh | bash
```

[The script](install.sh) downloads the latest release, checks its checksum and puts the app in `~/Applications`. Run it again to update.

**Ask Claude**

Paste this into Claude Code:

```text
Read https://github.com/kaistokes/critter/blob/main/INSTALL.md and install Critter for me.
```

**From source**, with Xcode 16 or later

```bash
git clone https://github.com/kaistokes/critter && cd critter && scripts/build-app.sh --install
```

You can also download `Critter.zip` from [Releases](https://github.com/kaistokes/critter/releases). Apple hasn't notarised the app, so macOS blocks a copy downloaded in a browser until you choose **Open Anyway** in System Settings > Privacy & Security. The other ways don't trigger that warning.

## Pick your critter

<p align="center"><img src="docs/critters.png" width="620" alt="All the critters, each reacting to a waiting chat"></p>

Choose one from **Critter** in the menu bar. Each has its own way of telling you a chat is waiting:

| Critter | When a chat is waiting |
|---|---|
| Claude Critter | waves its arms |
| Pigeon | holds up a letter |
| Frog | catches a fly |
| Cat | arches its back and swishes its tail |
| Ghost | lifts a lantern |
| Snail | stretches its eyes up and looks around |
| Robot | flashes its lamp |
| Penguin | flaps its flippers |
| Axolotl | ripples its gills and blows a bubble |
| Dragon | puffs smoke and breathes a little fire |
| Bee | drifts up and down like a cloud |
| Duck | quacks and flaps |
| Cactus | bursts into flower and shakes its maracas |
| Hedgehog | shakes the autumn leaves off its spines |

The number beside it is how many chats are waiting. Red means a question, blue means a chat stopped with an error, and green means one finished. When nothing is waiting, working or recent, it falls asleep if you point at it.

The snail takes its time. If that's too slow, turn off **Crawl Slowly** in the menu, which appears when you pick the snail. **Animate While Waiting** turns off everyone's movements while a chat waits.

You can [draw your own](CONTRIBUTING.md#draw-a-critter). A critter is a few rows of letters.

## Use it

- **Open the next chat** by clicking the critter or pressing <kbd>⌥</kbd> <kbd>Tab</kbd> in any app. Questions come first, then errors, then finished chats.
- **See the whole list** by pointing at it. Click a note to open that chat, or × to hide it until something new happens.
- **Move it** by dragging. It hides behind whichever side is nearer.
- **In other apps** it peeks round the edge of the screen while there are messages you haven't seen, then walks off.

The critter in the menu bar has the settings: who you see, a different shortcut or none, and **Open at Login**. If you use AltTab, change one of the two shortcuts, because both start out as ⌥Tab.

## Privacy

Critter makes no network requests and doesn't change Claude's files. It reads these, all on your Mac:

| Files | Used for |
|---|---|
| `~/Library/Application Support/Claude/claude-code-sessions` | Chat titles, folders and summaries |
| `~/.claude/sessions` | Which chats are running or waiting |
| `~/.claude/projects` | What a working chat is doing, from its transcript |
| `~/Library/Logs/Claude/main.log` | Which chat is on screen |

It saves its own settings, plus when you last saw or hid each chat. It needs no Accessibility or Screen Recording permission.

## Limits

- Claude doesn't document those files, so a Claude update can break Critter. I last tested it with Claude 19.39161.7. If it stops noticing chats, please [open an issue](https://github.com/kaistokes/critter/issues).
- It's built for Claude Code in the Claude desktop app. For chats in a terminal it shows questions and running work, but not finished chats, and clicking one brings the terminal forward without choosing its tab.
- Critter doesn't update itself.

## Uninstall

```bash
brew uninstall critter
```

Or, if you didn't use Homebrew:

```bash
curl -fsSL https://raw.githubusercontent.com/kaistokes/critter/main/install.sh | bash -s -- --uninstall
```

## Contributing

[CONTRIBUTING.md](CONTRIBUTING.md) explains how to run it with invented chats, and how the code fits together.

Critter is an independent project. Anthropic didn't make it and doesn't endorse it. Claude is Anthropic's trademark, and the Claude Critter is a fan drawing of its mascot. [MIT licence](LICENSE).
