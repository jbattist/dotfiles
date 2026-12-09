#!/usr/bin/env bash
set -euo pipefail
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
. "$ROOT/scripts/package-lib.sh"

mapfile -t manifests < <(list_package_manifests)
contains interactive "${manifests[@]}"
contains work-apps "${manifests[@]}"
contains gaming "${manifests[@]}"
contains desktop-niri "${manifests[@]}"
contains desktop-umbriel "${manifests[@]}"
contains noctalia-greeter "${manifests[@]}"
if contains shell "${manifests[@]}"; then exit 1; fi
if contains README.md "${manifests[@]}"; then exit 1; fi
packages=$(resolve_manifests interactive work-apps)
grep -qx obsidian <<<"$packages"
grep -qx slack-desktop <<<"$packages"
niri_pkgs=$(resolve_manifests desktop-niri)
umbriel_pkgs=$(resolve_manifests desktop-umbriel)
for pkg in niri xdg-desktop-portal-gnome xwayland-satellite; do
  grep -qx "$pkg" <<<"$niri_pkgs"
  if grep -qx "$pkg" <<<"$umbriel_pkgs"; then exit 1; fi
done
for pkg in umbriel xdg-desktop-portal-umbriel xdg-desktop-portal-gtk; do
  grep -qx "$pkg" <<<"$umbriel_pkgs"
  if grep -qx "$pkg" <<<"$niri_pkgs"; then exit 1; fi
done
for pkgs in "$niri_pkgs" "$umbriel_pkgs"; do
  for pkg in jq noctalia vicinae-bin pipewire pipewire-alsa pipewire-pulse wireplumber gst-plugin-pipewire libpulse xorg-xwayland flameshot cliphist gnome-network-displays; do
    grep -qx "$pkg" <<<"$pkgs"
  done
  if grep -qx greetd <<<"$pkgs" || grep -Eq '^(umbriel-git|xdg-desktop-portal-umbriel-git)$' <<<"$pkgs"; then exit 1; fi
done
greeter_pkgs=$(resolve_manifests noctalia-greeter)
grep -qx noctalia-greeter <<<"$greeter_pkgs"
grep -qx greetd <<<"$greeter_pkgs"
if resolve_manifests notes >/dev/null 2>&1; then exit 1; fi

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
cat >"$TMP/fzf" <<'MOCK'
#!/usr/bin/env bash
printf '%s\n' interactive work-apps
MOCK
cat >"$TMP/pacman" <<'MOCK'
#!/usr/bin/env bash
if [[ "$1" == -Qi ]]; then exit 1; fi
printf 'pacman %s\n' "$*" >>"$MOCK_LOG"
MOCK
cat >"$TMP/yay" <<'MOCK'
#!/usr/bin/env bash
printf 'yay %s\n' "$*" >>"$MOCK_LOG"
MOCK
cat >"$TMP/sudo" <<'MOCK'
#!/usr/bin/env bash
printf 'sudo %s\n' "$*" >>"$MOCK_LOG"
if [[ "$1" == pacman ]]; then exit 0; fi
exec "$@"
MOCK
cat >"$TMP/systemctl" <<'MOCK'
#!/usr/bin/env bash
case "$1" in
  show) printf 'loaded\n';;
  is-enabled|is-active) exit 0;;
esac
MOCK
chmod +x "$TMP/fzf" "$TMP/pacman" "$TMP/yay" "$TMP/sudo" "$TMP/systemctl"
export MOCK_LOG="$TMP/log"
: >"$MOCK_LOG"
PATH="$TMP:$PATH" bash "$ROOT/2-install-pkgs.sh" >"$TMP/out"
grep -q 'Selected manifests: interactive work-apps' "$TMP/out"
grep -q '^sudo pacman -Syu --noconfirm$' "$MOCK_LOG"
grep -q '^yay -S --needed --noconfirm obsidian$' "$MOCK_LOG"
grep -q '^yay -S --needed --noconfirm slack-desktop$' "$MOCK_LOG"
if grep -q '^sudo sed ' "$MOCK_LOG"; then exit 1; fi

for desktop in desktop-niri desktop-umbriel; do
  printf '#!/usr/bin/env bash\nprintf "%%s\\n" %s\n' "$desktop" >"$TMP/fzf"
  chmod +x "$TMP/fzf"
  : >"$MOCK_LOG"
  PATH="$TMP:$PATH" bash "$ROOT/2-install-pkgs.sh" >"$TMP/$desktop.out"
  grep -q "Selected manifests: $desktop" "$TMP/$desktop.out"
  if [[ "$desktop" == desktop-umbriel ]]; then
    grep -q '^yay -S --needed --noconfirm umbriel$' "$MOCK_LOG"
    grep -q '^yay -S --needed --noconfirm xdg-desktop-portal-umbriel$' "$MOCK_LOG"
    if grep -Eq '^yay -S --needed --noconfirm (niri|umbriel-git|xdg-desktop-portal-umbriel-git)$' "$MOCK_LOG"; then exit 1; fi
  else
    grep -q '^yay -S --needed --noconfirm niri$' "$MOCK_LOG"
    if grep -Eq '^yay -S --needed --noconfirm (umbriel|umbriel-git|xdg-desktop-portal-umbriel)$' "$MOCK_LOG"; then exit 1; fi
  fi
done

cat >"$TMP/fzf" <<'MOCK'
#!/usr/bin/env bash
exit 130
MOCK
chmod +x "$TMP/fzf"
: >"$MOCK_LOG"
PATH="$TMP:$PATH" bash "$ROOT/2-install-pkgs.sh" >"$TMP/cancel"
grep -q 'nothing changed' "$TMP/cancel"
[[ ! -s "$MOCK_LOG" ]]
printf 'ok\n'
