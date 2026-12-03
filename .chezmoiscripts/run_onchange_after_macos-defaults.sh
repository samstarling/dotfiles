#!/bin/sh
# Dock, Finder and system settings. Edit and run `chezmoi apply` to re-run.
# Deleting a line doesn't undo a setting: set the opposite value instead.
set -e

dock_app() {
    printf '<dict><key>tile-data</key><dict><key>file-data</key><dict><key>_CFURLString</key><string>file://%s/</string><key>_CFURLStringType</key><integer>15</integer></dict></dict></dict>' "$1"
}

# /Applications/Safari.app is a symlink, which the Dock badges as an alias.
defaults write com.apple.dock persistent-apps -array \
    "$(dock_app /System/Volumes/Preboot/Cryptexes/App/System/Applications/Safari.app)" \
    "$(dock_app /Applications/Zed.app)" \
    "$(dock_app /Applications/Ghostty.app)"
# No folders (such as Downloads) beside the Bin.
defaults write com.apple.dock persistent-others -array
defaults write com.apple.dock autohide -bool false

defaults write com.apple.WindowManager StandardHideWidgets -bool true
defaults write com.apple.WindowManager StageManagerHideWidgets -bool true

# The system-wide switch and the menu bar clock's own one.
defaults write NSGlobalDomain AppleICUForce24HourTime -bool true
defaults write com.apple.menuextra.clock Show24Hour -bool true

defaults write com.apple.finder AppleShowAllExtensions -bool true
defaults write com.apple.finder ShowPathbar -bool true

# Each process only picks up its new settings when it restarts.
killall Dock Finder ControlCenter 2>/dev/null || true
