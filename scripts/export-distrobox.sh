#!/bin/sh
# Export MXVK GPU Vision applications from Distrobox to the host desktop.
# Run this script from inside the Distrobox container.

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
ICON_SRC="$REPO_DIR/flatpak/io.github.lostjared.MXVK.GPU.Vision.png"
ICON_DIR="$HOME/.local/share/icons"
ICON_PATH="$ICON_DIR/mxvk-vision.png"

# Install the icon to the user icon directory
mkdir -p "$ICON_DIR"
cp "$ICON_SRC" "$ICON_PATH"
echo "Installed icon to $ICON_PATH"

# Export the Qt interface
distrobox-export --bin "$(command -v mxvk-gpu)" \
    --export-path "$HOME/.local/bin"

# Create a .desktop file for the interface
DESKTOP_DIR="$HOME/.local/share/applications"
mkdir -p "$DESKTOP_DIR"
cat > "$DESKTOP_DIR/mxvk-gpu.desktop" << EOF
[Desktop Entry]
Name=MXVK GPU Vision
Comment=MXVK GPU Vision GPU Shader Effects Interface
Exec=$HOME/.local/bin/mxvk-gpu
Icon=$ICON_PATH
Terminal=false
Type=Application
Categories=AudioVideo;Graphics;
Keywords=shader;gpu;video;effects;cuda;
EOF
echo "Created $DESKTOP_DIR/mxvk-gpu.desktop"

# Export the MIDI map tool
distrobox-export --bin "$(command -v midi-map)" \
    --export-path "$HOME/.local/bin"

cat > "$DESKTOP_DIR/mxvk-midi-map.desktop" << EOF
[Desktop Entry]
Name=MXVK GPU Vision MIDI Map
Comment=MIDI Controller Mapping Tool for MXVK GPU Vision
Exec=$HOME/.local/bin/midi-map
Icon=$ICON_PATH
Terminal=false
Type=Application
Categories=AudioVideo;Audio;Midi;
Keywords=midi;controller;mapping;mxvk;
EOF
echo "Created $DESKTOP_DIR/mxvk-midi-map.desktop"

# Update the desktop database if available
if command -v update-desktop-database > /dev/null 2>&1; then
    update-desktop-database "$DESKTOP_DIR" 2>/dev/null || true
fi

echo "Export complete. Applications should appear in your host application menu."
