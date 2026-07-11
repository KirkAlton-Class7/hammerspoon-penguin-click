# Penguin Click

Penguin Click is a Hammerspoon Spoon that brings Linux/X11-style primary
selection behavior to macOS.

Select text with the mouse, then middle-click to paste that selection without
overwriting the normal macOS clipboard.

## Features

- Captures selected text in an independent in-memory Penguin Click selection.
- Middle-click pastes the Penguin Click selection.
- Keeps native `Cmd+C` / `Cmd+V` clipboard behavior separate.
- Provides a menu bar control for capture, paste, clear, inspect, and debug.

## Installation

See [PenguinClick.spoon/INSTALLATION.md](PenguinClick.spoon/INSTALLATION.md)
for setup, permissions, mouse configuration, verification, debugging, update,
and uninstall instructions.

## Usage

1. Select text with the mouse.
2. Middle-click where you want to paste it.

The normal macOS clipboard remains unchanged. For example, `Cmd+V` can still
paste `Apple` while middle-click pastes a later mouse selection like `Banana`.

## Hotkeys

- `Cmd+Option+Ctrl+C`: Clear the Penguin Click selection.
- `Cmd+Option+Ctrl+I`: Inspect the current Penguin Click selection preview.

## Files

- [PenguinClick.spoon/init.lua](PenguinClick.spoon/init.lua) contains the implementation.
- [PenguinClick.spoon/assets/](PenguinClick.spoon/assets/) contains the menu bar icons.
- [PenguinClick.spoon/INSTALLATION.md](PenguinClick.spoon/INSTALLATION.md) contains setup and troubleshooting details.

## How It Works

macOS does not provide a public API for retrieving the current text selection.
After a mouse selection, Penguin Click briefly sends `Cmd+C`, reads the
pasteboard, and immediately restores the previous clipboard contents. When
available, Hammerspoon's raw pasteboard APIs are used, with a plain-text
fallback.

The Penguin Click selection is stored as plain text in Lua memory and is never
written to disk.

Capture is skipped when:

- Secure Input is enabled.
- The active application is listed in `ignoredApps`.
- The drag is below the movement threshold.
- Copy times out or returns empty text.
