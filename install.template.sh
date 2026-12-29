#!/bin/bash
# Installs Mindmic @VERSION@ in the Applications folder:
#   curl -fsSL https://github.com/rohitctrl/mindmic.app/releases/latest/download/install.sh | bash
# It downloads the app from the same release page, checks that it is the file we published,
# and opens it. It asks for no password. Your Mindmic settings and transcripts stay as they are.
set -euo pipefail

main() {
    local url="${MINDMIC_URL:-https://github.com/rohitctrl/mindmic.app/releases/download/v@VERSION@/MindMic-@VERSION@.zip}"
    local folder="${MINDMIC_FOLDER:-/Applications}"
    local app="$folder/MindMic.app"

    [ "$(uname -s)" = Darwin ] && [ "$(sysctl -n hw.optional.arm64 2>/dev/null)" = 1 ] || stop "Mindmic needs a Mac with Apple silicon."
    [ "$(sw_vers -productVersion | cut -d. -f1)" -ge 14 ] || stop "Mindmic needs macOS 14 or newer."
    [ -w "$folder" ] || stop "You can't add apps to $folder. Use the normal download instead: https://github.com/rohitctrl/mindmic.app/releases"
    ! pgrep -qf "^$app/Contents/MacOS/" || stop "Mindmic is open. Quit it, then run this again."

    # In the same folder, so the last step is one quick move.
    work=$(mktemp -d "$folder/.mindmic-install.XXXXXX")
    trap 'rm -rf "$work"' EXIT

    echo "Downloading Mindmic @VERSION@..."
    curl -fL --progress-bar -o "$work/app.zip" "$url" || stop "The download failed. Nothing was changed."
    echo "@SHA256@  $work/app.zip" | shasum -a 256 -c - >/dev/null 2>&1 || stop "The download is not the file we published. Nothing was changed."
    ditto -x -k "$work/app.zip" "$work"
    codesign --verify --deep --strict -R '=identifier "com.rohitk.mindmic" and certificate leaf = H"@CERTIFICATE@"' "$work/MindMic.app" 2>/dev/null ||
        stop "The app is not signed by Mindmic. Nothing was changed."

    if [ -e "$app" ]; then mv "$app" "$work/old.app"; fi
    if ! mv "$work/MindMic.app" "$app"; then
        if [ -e "$work/old.app" ]; then mv "$work/old.app" "$app"; fi
        stop "Mindmic could not be installed. Nothing was changed."
    fi
    echo "Mindmic @VERSION@ is installed in $folder."
    [ -n "${MINDMIC_DO_NOT_OPEN:-}" ] || open "$app"
}

stop() { echo "$1" >&2; exit 1; }

# On the last line, so a download that breaks off halfway runs nothing.
main
