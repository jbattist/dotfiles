#!/usr/bin/env bash
# Point common text file types at the micro desktop entry so file managers
# (Luciole) open text files in micro via the ghostty wrapper.
# Idempotent; override target with DEFAULT_EDITOR_DESKTOP=<id>.desktop.

set -euo pipefail

EDITOR_DESKTOP="${DEFAULT_EDITOR_DESKTOP:-micro.desktop}"

if ! [ -f "$HOME/.local/share/applications/$EDITOR_DESKTOP" ] \
   && ! [ -f "/usr/share/applications/$EDITOR_DESKTOP" ]; then
    printf '[!] No %s desktop entry installed; skipping.\n' "$EDITOR_DESKTOP" >&2
    exit 0
fi

TEXT_MIMES=(
    text/plain
    text/markdown
    application/json
    text/x-lua
    text/x-yaml
    application/x-yaml
    text/x-toml
    text/x-python
    application/x-shellscript
    text/x-csrc
    text/x-chdr
    text/x-c++src
    text/x-c++hdr
    text/x-java
    text/x-perl
    text/x-php
    application/x-php
    text/css
    text/x-sql
    text/x-diff
    application/xml
)

for mime in "${TEXT_MIMES[@]}"; do
    xdg-mime default "$EDITOR_DESKTOP" "$mime"
done

update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true

printf '[*] Default editor set to %s for %d text mime types.\n' \
    "$EDITOR_DESKTOP" "${#TEXT_MIMES[@]}"
