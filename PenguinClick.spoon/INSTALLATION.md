# Penguin Click Installation

Penguin Click is a Hammerspoon Spoon. Install it by placing the
`PenguinClick.spoon` directory in Hammerspoon's `Spoons` folder, then loading it
from `~/.hammerspoon/init.lua`.

## Requirements

- macOS
- Hammerspoon
- A mouse button mapped to Middle Click
- Hammerspoon Accessibility permission

## Install Hammerspoon

If Hammerspoon is not already installed:

```sh
brew install --cask hammerspoon
```

Open Hammerspoon once after installation so macOS can register it.

## Install Penguin Click

Choose one installation method.

### Option 1: Manual Install

Manual install is best when you want predictable file placement or you are
working from a Git repository.

Copy the Spoon into Hammerspoon's Spoon directory:

```sh
mkdir -p ~/.hammerspoon/Spoons
cp -R PenguinClick.spoon ~/.hammerspoon/Spoons/
```

If you are installing from the current local copy, the target path should be:

```text
~/.hammerspoon/Spoons/PenguinClick.spoon
```

### Option 2: Import With Hammerspoon

Double-click `PenguinClick.spoon` in Finder to import it with Hammerspoon.

> [!NOTE]
> Importing a Spoon is not the same as opening a normal folder. Finder hands the
> `.spoon` bundle to Hammerspoon, and Hammerspoon imports the physical Spoon
> into `~/.hammerspoon/Spoons/`. If you double-click a working copy from a repo,
> that file bundle will be moved into Hammerspoon's Spoon directory.

## Load the Spoon

Add this to `~/.hammerspoon/init.lua`:

```lua
hs.loadSpoon("PenguinClick")
spoon.PenguinClick:start()
```

If your `init.lua` also installs the Hammerspoon command-line tool, keep that
near the top:

```lua
pcall(function()
  hs.ipc.cliInstall()
end)

hs.loadSpoon("PenguinClick")
spoon.PenguinClick:start()
```

Reload Hammerspoon from the menu bar, or run this in the Hammerspoon Console:

```lua
hs.reload()
```

## Grant macOS Permissions

Penguin Click needs Hammerspoon to observe mouse events and send copy/paste
keystrokes.

1. Open **System Settings**.
2. Go to **Privacy & Security -> Accessibility**.
3. Enable **Hammerspoon**.
4. If input events do not work, remove Hammerspoon from Accessibility and add it
   again.

Depending on your macOS version, Hammerspoon may also request **Input
Monitoring** or **Automation** permissions. Allow those if prompted.

## Configure Middle Click

Penguin Click listens for mouse button `2`, which is the standard middle-click
button number in Hammerspoon.

For a Logitech MX Anywhere 3S or similar mouse:

1. Open your mouse configuration software.
2. Pick the physical button you want to use.
3. Assign that button to **Middle Click**.
4. Reload Hammerspoon.
5. Select text, then press the mapped middle-click button.

If paste does not work, turn on debug from the Penguin Click menu, middle-click
once, and check the Hammerspoon Console for:

```text
Mouse button event: N
```

If no event appears, recheck macOS permissions. If `N` is not `2`, remap that
physical mouse button to Middle Click in your mouse software.

## Verify Behavior

Use this quick check to confirm Penguin Click is separate from the normal macOS
clipboard.

1. Select `Apple` and press `Cmd+C`.
2. Select `Banana` with the mouse.
3. Press `Cmd+V`.
4. Confirm macOS pastes `Apple`.
5. Middle-click.
6. Confirm Penguin Click pastes `Banana`.

## Hotkeys

- `Cmd+Option+Ctrl+C`: Clear the Penguin Click selection.
- `Cmd+Option+Ctrl+I`: Inspect the current Penguin Click selection preview.

## Debugging

Use the Penguin Click menu bar icon for quick checks:

- **Capture Current Selection** manually captures the active selection.
- **Inspect Penguin Click Text** previews the stored selection.
- **Paste Penguin Click Text** tests paste behavior without the mouse button.
- **Clear Penguin Click Text** resets the stored value.
- **Toggle Debug** enables debug logging.

Debug logs are written to:

```text
~/.hammerspoon/penguin_click.log
```

## Update

Replace the installed Spoon directory with the newer copy:

```sh
rm -rf ~/.hammerspoon/Spoons/PenguinClick.spoon
cp -R PenguinClick.spoon ~/.hammerspoon/Spoons/
```

Then reload Hammerspoon:

```lua
hs.reload()
```

## Uninstall

Remove the loader lines from `~/.hammerspoon/init.lua`:

```lua
hs.loadSpoon("PenguinClick")
spoon.PenguinClick:start()
```

Then remove the Spoon directory:

```sh
rm -rf ~/.hammerspoon/Spoons/PenguinClick.spoon
```

Reload Hammerspoon after removal.
