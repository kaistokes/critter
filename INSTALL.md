# Installing Critter with an AI assistant

These steps are for an assistant installing Critter at its user's request. Critter is a macOS menu bar app that shows which Claude Code chats need attention.

1. Check that `sw_vers -productVersion` is 15 or later. If it isn't, stop and tell the user.
2. Tell the user what you're about to run, then use one of these:
   - If `brew` is installed: `brew install kaistokes/tap/critter && critter`
   - Otherwise: `curl -fsSL https://raw.githubusercontent.com/kaistokes/critter/main/install.sh | bash`

   Neither needs `sudo`. If the user wants to check the script first, show them `install.sh`.
3. Check that it started: `pgrep -x Critter`
4. Tell the user:
   - macOS asks whether Critter may send notifications. They're only used when the critter has nowhere to stand.
   - ⌥Tab opens the next waiting chat. They can change that from the critter in the menu bar.
   - **Open at Login** is in the same menu, and it's off to begin with. Leave that choice to them.

If something fails, show the user the error. Don't turn off Gatekeeper or any other macOS security setting.
