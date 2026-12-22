#!/usr/bin/env bash
# Syn's dotfiles: Syn's desktop, installable on any Arch machine.
# Today that is end-4's illogical-impulse (ii) as the base, pctrade's end4-pC as the shell,
# and a thin layer of Syn's settings on top. Personal things (own apps, binds, host files) are
# not in here: they go in custom/extra/ via a separate private add-on.
#
#   curl -fsSL https://raw.githubusercontent.com/Syncrose1/syns-dotfiles/main/install.sh | bash
#
# Options (pass after "bash -s --" when piping):
#   --yes             accept every default without asking
#   --dry-run         show what would happen, change nothing
#   --no-packages     install no packages (ii's files only, no dependencies or system upgrade)
#   --reinstall-base  run ii's installer again even if this machine already has the pinned version
#   --uninstall       restore the configs from a backup
#   --help            show this help
#
# Everything it replaces is backed up to ~/.local/state/syns-dotfiles/backups/<timestamp>/ first.

set -euo pipefail

REPO="Syncrose1/syns-dotfiles"
BRANCH="${SYNS_DOTFILES_BRANCH:-main}"
STATE="$HOME/.local/state/syns-dotfiles"
II_REPO="${SYNS_II_REPO:-https://github.com/end-4/dots-hyprland.git}"   # override: tests
E4_REPO="${SYNS_E4_REPO:-https://github.com/pctrade/end4-pC.git}"
E4_DIR="$HOME/.config/quickshell/end4-pC"
EXTRA_PACKAGES=(git jq tesseract tesseract-data-eng translate-shell imagemagick nwg-displays)
OUR_BINS=(syns-host-init)
# Scripts the Noctalia-era Syn's Noctalia put in ~/.local/bin (backed up, then removed)
OLD_BINS=(bar-scroll desktop-widgets-everywhere lock-screen lock-theme noctalia-keeper ocr-region sync-cachyos-config)

YES=false DRY=false NOPKG=false UNINSTALL=false REINSTALL=false
usage() { sed -n '2,17p' "$0" 2>/dev/null | sed 's/^# \{0,1\}//' || echo "Syn's dotfiles installer (see the README)"; }
for arg in "$@"; do
    case "$arg" in
        --yes|-y) YES=true ;;
        --dry-run) DRY=true ;;
        --no-packages) NOPKG=true ;;
        --reinstall-base) REINSTALL=true ;;
        --uninstall) UNINSTALL=true ;;
        --help|-h) usage; exit 0 ;;
        *) echo "Unknown option: $arg (try --help)"; exit 1 ;;
    esac
done

# ---------- output helpers ----------
if [ -t 1 ]; then B=$'\e[1m' D=$'\e[2m' G=$'\e[32m' Y=$'\e[33m' R=$'\e[31m' C=$'\e[36m' N=$'\e[0m'; else B= D= G= Y= R= C= N=; fi
step() { printf '\n%s==> %s%s\n' "$B$C" "$1" "$N"; }
info() { printf '    %s\n' "$1"; }
ok()   { printf '    %s✓%s %s\n' "$G" "$N" "$1"; }
warn() { printf '    %s!%s %s\n' "$Y" "$N" "$1"; }
die()  { printf '%sError:%s %s\n' "$R" "$N" "$1" >&2; exit 1; }

# Prompts read from the terminal, so they work under "curl ... | bash"
TTY=/dev/tty
HAVE_TTY=false; { : <"$TTY"; } 2>/dev/null && HAVE_TTY=true   # exists AND opens (not under cron/ssh -T)
ask() { # ask "Question" [default Y|N]
    local q=$1 def=${2:-Y} reply
    if $YES; then [ "$def" = Y ]; return; fi
    if ! $HAVE_TTY; then [ "$def" = Y ]; return; fi
    local hint="[Y/n]"; [ "$def" = N ] && hint="[y/N]"
    printf '    %s?%s %s %s ' "$Y" "$N" "$q" "$hint" >"$TTY"
    read -r reply <"$TTY" || reply=""
    reply=${reply:-$def}
    [[ "$reply" =~ ^[Yy] ]]
}
read_tty() { local r; read -r r <"$TTY" || r=""; printf '%s' "$r"; }
run() { # run a command, or print it in dry-run mode
    if $DRY; then printf '    %s[dry-run]%s %s\n' "$D" "$N" "$*"; else "$@"; fi
}
has() { command -v "$1" >/dev/null 2>&1; }
installed_pkg() { pacman -Qq "$1" >/dev/null 2>&1; }

# ---------- preflight ----------
[ "$(id -u)" -eq 0 ] && die "Run this as your normal user, not root (it uses sudo when needed)."
has pacman || die "This needs an Arch-based system with pacman (CachyOS recommended)."
has curl || die "curl is required."
has git || { $NOPKG && die "git is required."; info "Installing git first..."; run sudo pacman -S --needed --noconfirm git; }

SUDO=(sudo)
[ -n "${SUDO_ASKPASS:-}" ] && SUDO=(sudo -A)   # remote/unattended runs

# A Hyprland session running for this user? (also found when connected over SSH)
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
[ -n "${SYNS_NO_HYPR:-}" ] && unset HYPRLAND_INSTANCE_SIGNATURE   # tests: never touch a live session
if [ -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && [ -z "${SYNS_NO_HYPR:-}" ]; then
    for sig in $(ls -t "$XDG_RUNTIME_DIR/hypr" 2>/dev/null); do
        if HYPRLAND_INSTANCE_SIGNATURE=$sig hyprctl version >/dev/null 2>&1; then export HYPRLAND_INSTANCE_SIGNATURE=$sig; break; fi
    done
fi
IN_HYPR=false
has hyprctl && [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && hyprctl version >/dev/null 2>&1 && IN_HYPR=true
if $IN_HYPR && [ -z "${WAYLAND_DISPLAY:-}" ]; then
    hpid=$(pgrep -u "$(id -u)" -x Hyprland | head -1 || true)
    [ -n "$hpid" ] && export WAYLAND_DISPLAY=$(tr '\0' '\n' <"/proc/$hpid/environ" 2>/dev/null | sed -n 's/^WAYLAND_DISPLAY=//p')
    [ -n "${WAYLAND_DISPLAY:-}" ] || export WAYLAND_DISPLAY=$(ls "$XDG_RUNTIME_DIR" | grep -E '^wayland-[0-9]+$' | head -1)
fi

INSTALLED=false
[ -f "$STATE/installed" ] && INSTALLED=true

# ---------- menu (when already installed) ----------
menu_keys() {
    step "Keyboard shortcuts (end-4's, plus a few of Syn's)"
    cat <<'KEYS' | sed 's/^/    /'
Super (tap)          Launcher; type < to search keybinds     Super+/          Cheatsheet: every keybind
Super+Return         Terminal                                Super+W          Browser
Super+E              Files                                   Super+Q          Close window
Super+1..0           Workspace                               Super+Shift+1..0 Move window there
Super+Shift+S        Screenshot a region                     Super+Shift+X    Copy text from a region (OCR)
Super+Shift+T        Translate what's on screen (offline OCR, no API key)
Super+V              Clipboard history                       Ctrl+Super+T     Wallpaper
Super+Escape         end4-pC Settings                        Super+L          Lock
Ctrl+Super+Shift+D   Light / dark mode
Ctrl+Alt+Up/Down/0   Kitty opacity (0 resets)
KEYS
    step "Your config"
    cat <<'CMDS' | sed 's/^/    /'
~/.config/hypr/custom/extra/*.lua      Your own Hyprland additions (never touched by the installer)
~/.config/hypr/custom/hosts/<host>.lua This machine's monitors and env (syns-host-init writes it)
end4-pC Settings (Super+Escape)       Bar, panels, colours, keyboard layout, Hyprland look
Monitor Settings (launcher)           Arrange displays, resolution, refresh rate, scale (saves monitors.lua)
syns-host-init [--force]              Recreate this machine's host file from its monitors
CMDS
}
menu_monitors() {
    if $IN_HYPR && has nwg-displays; then info "Opening Monitor Settings..."; nwg-displays >/dev/null 2>&1 &
    else warn "Run this from inside Hyprland, or open Monitor Settings from the launcher."; fi
}
update_label="" update_list=""
check_updates() { # what's new on GitHub since this machine's install (silent when offline)
    local latest installed json n
    latest=$(curl -fsSL -m 6 -H "Accept: application/vnd.github.sha" "https://api.github.com/repos/$REPO/commits/$BRANCH" 2>/dev/null) || return 0
    installed=$(cat "$STATE/installed-commit" 2>/dev/null || true)
    if [ "$latest" = "$installed" ]; then update_label="${G}(up to date)${N}"
    elif [ -n "$installed" ] && json=$(curl -fsSL -m 6 "https://api.github.com/repos/$REPO/compare/$installed...$latest" 2>/dev/null); then
        n=$(printf '%s' "$json" | jq '.commits | length')
        if [ "$n" = 0 ]; then update_label="${G}(up to date)${N}"; return 0; fi
        update_label="${Y}($n new change$([ "$n" = 1 ] || echo s))${N}"
        update_list=$(printf '%s' "$json" | jq -r '.commits | reverse | .[:6][] | "- " + (.commit.message | split("\n")[0])')
    else update_label="${Y}(update available)${N}"; fi
}
UPDATE=false
if $INSTALLED && ! $YES && ! $DRY && ! $UNINSTALL && $HAVE_TTY; then
    check_updates
    while :; do
        printf '\n%sSyn'"'"'s dotfiles%s %sare installed. What would you like to do?%s\n' "$B" "$N" "$D" "$N"
        info "1) Update $update_label"
        [ -n "$update_list" ] && printf '%s\n' "$update_list" | sed "s/^/         $D/; s/$/$N/"
        info "2) Arrange monitors"
        info "3) Show keyboard shortcuts and where your config lives"
        info "4) Restore a backup / uninstall"
        info "q) Quit"
        printf '    %s?%s Choice: ' "$Y" "$N" >"$TTY"
        case "$(read_tty)" in
            1) UPDATE=true; break ;;
            2) menu_monitors ;;
            3) menu_keys ;;
            4) UNINSTALL=true; break ;;
            q|Q|"") exit 0 ;;
            *) warn "Not an option" ;;
        esac
    done
fi

# ---------- uninstall ----------
if $UNINSTALL; then
    step "Restoring your previous configs"
    mapfile -t backups < <(ls -1d "$STATE"/backups/*/ 2>/dev/null | sort)
    [ ${#backups[@]} -gt 0 ] || die "No backup found in $STATE/backups."
    pick=${backups[0]%/}   # default: the oldest, from before the first install
    if [ ${#backups[@]} -gt 1 ] && ! $YES && $HAVE_TTY; then
        info "Backups (one per install run):"
        for i in "${!backups[@]}"; do
            label=""; [ "$i" -eq 0 ] && label="  <- before the first install (default)"
            info "  $((i + 1))) $(basename "${backups[$i]}")$label"
        done
        printf '    %s?%s Restore which? [1] ' "$Y" "$N" >"$TTY"
        n=$(read_tty)
        [[ "$n" =~ ^[0-9]+$ ]] && [ "$n" -ge 1 ] && [ "$n" -le ${#backups[@]} ] && pick=${backups[$((n - 1))]%/}
    fi
    info "Backup: ${pick/#$HOME/~}"
    ask "Restore this backup over your current configs?" Y || exit 0
    while IFS= read -r rel; do
        [ -n "$rel" ] || continue
        run rm -rf "${HOME:?}/$rel"
        if [ -e "$pick/files/$rel" ]; then
            run mkdir -p "$(dirname "$HOME/$rel")"
            run cp -a "$pick/files/$rel" "$HOME/$rel"
        fi
        ok "$rel"
    done <"$pick/manifest"
    info "Packages were left installed (ii's uninstaller: ~/.local/state/syns-dotfiles/dots-hyprland/setup uninstall)."
    $IN_HYPR && run hyprctl reload >/dev/null
    printf '\n%sRestored.%s Log out and back in to start the restored desktop.\n' "$G" "$N"
    exit 0
fi

printf '%sSyn'"'"'s dotfiles%s %s(end-4'"'"'s ii + pctrade'"'"'s end4-pC + Syn'"'"'s layer)%s\n' "$B" "$N" "$D" "$N"
$DRY && warn "Dry run: nothing will be changed."

# ---------- get the repo files ----------
script_dir=$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd || true)
if [ -n "$script_dir" ] && [ -d "$script_dir/files/hypr/custom" ]; then
    SRC="$script_dir/files"
else
    TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
    curl -fsSL "https://codeload.github.com/$REPO/tar.gz/refs/heads/$BRANCH" | tar -xz -C "$TMP" || die "Could not download $REPO."
    SRC=$(echo "$TMP"/*/files)
fi
II_COMMIT=$(cat "$SRC/ii-COMMIT")
E4_COMMIT=$(cat "$SRC/end4-pC/COMMIT")

# A pinned checkout: clone once, then fetch only when the pinned commit is missing
pinned_checkout() { # pinned_checkout <repo-url> <dir> <commit> [--recursive]
    local url=$1 dir=$2 commit=$3 rec=${4:-}
    if [ ! -d "$dir/.git" ]; then
        run git clone -q $rec "$url" "$dir" || return 1
    fi
    $DRY && [ ! -d "$dir/.git" ] && return 0
    git -C "$dir" cat-file -e "$commit^{commit}" 2>/dev/null || run git -C "$dir" fetch -q origin || return 1
    run git -C "$dir" checkout -q -f "$commit" || return 1
    [ -n "$rec" ] && run git -C "$dir" submodule update -q --init --recursive
    return 0
}

# ---------- end-4's repo (needed for the backup list) ----------
step "end-4's illogical-impulse (pinned at ${II_COMMIT:0:8})"
II_DIR="$STATE/dots-hyprland"
run mkdir -p "$STATE"
pinned_checkout "$II_REPO" "$II_DIR" "$II_COMMIT" --recursive || die "Could not fetch end-4's dots-hyprland."
ok "Fetched"

# ---------- backup ----------
TS=$(date +%Y%m%d-%H%M%S)
BACKUP="$STATE/backups/$TS"
MANAGED=(.config/illogical-impulse .config/quickshell .local/state/quickshell/user)
if [ -d "$II_DIR/dots/.config" ]; then
    for d in $(ls -A "$II_DIR/dots/.config"); do MANAGED+=(".config/$d"); done
else
    MANAGED+=(.config/hypr .config/fish .config/fontconfig .config/kitty .config/foot .config/fuzzel .config/matugen)
fi
for b in "${OUR_BINS[@]}" "${OLD_BINS[@]}"; do MANAGED+=(".local/bin/$b"); done
MANAGED+=(.local/share/applications/nwg-displays.desktop)
MANAGED+=(.local/state/noctalia .config/noctalia .config/qylock .local/share/qylock .local/share/quickshell-lockscreen)
mapfile -t MANAGED < <(printf '%s\n' "${MANAGED[@]}" | awk '!seen[$0]++')   # once each: a second cp -a would nest
step "Backing up your current configs"
run mkdir -p "$BACKUP/files"
$DRY || printf '%s\n' "${MANAGED[@]}" >"$BACKUP/manifest"
saved=0
for rel in "${MANAGED[@]}"; do
    [ -e "$HOME/$rel" ] || continue
    saved=$((saved + 1))
    if $DRY; then printf '    %s[dry-run]%s back up ~/%s\n' "$D" "$N" "$rel"; continue; fi
    mkdir -p "$(dirname "$BACKUP/files/$rel")"
    cp -a "$HOME/$rel" "$BACKUP/files/$rel"
done
ok "Saved $saved item(s) to ${BACKUP/#$HOME/~} (undo with --uninstall)"
# Keep the first backup (from before Syn's dotfiles) and the three most recent; drop the rest
if ! $DRY; then
    mapfile -t all < <(ls -1d "$STATE"/backups/*/ 2>/dev/null | sort)
    if [ ${#all[@]} -gt 4 ]; then
        for ((i = 1; i < ${#all[@]} - 3; i++)); do rm -rf "${all[$i]:?}"; done
        info "Pruned $(( ${#all[@]} - 4 )) older backup(s) (kept the original and the 3 newest)"
    fi
fi

# ---------- the desktop this replaces ----------
# Noctalia (and the Noctalia-era Syn's Noctalia), plus other Quickshell/AGS shells that clash.
# ii's own packages (illogical-impulse-*) are the base now, so they're never treated as rivals.
RIVAL_RE='^(noctalia-shell|cachyos-hypr-noctalia|caelestia-(shell|cli|meta)|dms-shell.*|dux-shell|hyprpanel|ags-hyprpanel-git)$'
rivals=$(pacman -Qq | grep -E "$RIVAL_RE" | tr '\n' ' ' || true)
if [ -n "$rivals" ] || pgrep -x noctalia >/dev/null 2>&1; then
    step "The desktop shell this replaces"
    if [ -f "$XDG_RUNTIME_DIR/noctalia-keeper.pid" ] || pgrep -f noctalia-keeper >/dev/null 2>&1; then
        run pkill -f noctalia-keeper || true; ok "Stopped noctalia-keeper (it would restart Noctalia)"
    fi
    if [ -n "$rivals" ]; then
        info "Installed: $rivals"
        if ! $NOPKG && ask "Uninstall these so they can't clash with end4-pC? (their configs are in the backup)" Y; then
            # plain -R: their dependencies (Hyprland, kitty, fonts...) stay installed
            run "${SUDO[@]}" pacman -R --noconfirm $rivals && ok "Removed" || warn "Couldn't remove some; continuing"
        else
            warn "Kept them installed; they're stopped below and won't start at login"
        fi
    fi
    [ -f /etc/pacman.d/hooks/cachyos-hypr-noctalia-sync.hook ] \
        && run "${SUDO[@]}" rm -f /etc/pacman.d/hooks/cachyos-hypr-noctalia-sync.hook && ok "Removed the old CachyOS-sync pacman hook"
fi

# ---------- ii: the base ----------
step "Installing end-4's ii (the base)"
II_DONE=$(cat "$STATE/ii-commit" 2>/dev/null || true)
if [ "$II_DONE" = "$II_COMMIT" ] && [ -d "$HOME/.config/hypr/hyprland" ] && ! $REINSTALL; then
    ok "Already installed at ${II_COMMIT:0:8} (use --reinstall-base to run ii's installer again)"
else
    # ii builds its own Quickshell (illogical-impulse-quickshell-git), which conflicts with the stock
    # package; its installer answers pacman's "remove quickshell?" with No and fails, so do it first.
    if ! $NOPKG && installed_pkg quickshell && ! installed_pkg illogical-impulse-quickshell-git; then
        info "ii replaces the stock 'quickshell' package with its own build (nothing else needs the stock one)."
        ask "Remove the stock quickshell package now?" Y && run "${SUDO[@]}" pacman -Rdd --noconfirm quickshell
    fi
    # ii's installer syncs the whole ~/.config/quickshell (deleting other configs in it) and replaces
    # fish's saved variables with an old copy. Keep both aside and put them back afterwards.
    KEEP="$STATE/keep-$TS"
    run mkdir -p "$KEEP/quickshell"
    for q in $(ls -A "$HOME/.config/quickshell" 2>/dev/null); do
        [ "$q" = ii ] || run mv "$HOME/.config/quickshell/$q" "$KEEP/quickshell/"
    done
    [ -f "$HOME/.config/fish/fish_variables" ] && run cp -a "$HOME/.config/fish/fish_variables" "$KEEP/"
    $NOPKG || info "ii runs a full system upgrade first, so its Quickshell is built against your current Qt."
    info "ii's installer now asks its own questions (the defaults are fine)."
    # --no-packages: only ii's file step, which (unlike the full install) needs no sudo
    if $NOPKG; then ii_args=(install-files); else ii_args=(install); fi
    $YES && ii_args+=(--force)
    ii_ok=true
    if $DRY; then info "[dry-run] (cd $II_DIR && ./setup ${ii_args[*]})"
    elif $HAVE_TTY; then (cd "$II_DIR" && ./setup "${ii_args[@]}" <"$TTY") || ii_ok=false
    else (cd "$II_DIR" && ./setup "${ii_args[@]}" --force </dev/null) || ii_ok=false; fi
    # Put the kept things back whatever happened
    for q in $(ls -A "$KEEP/quickshell" 2>/dev/null); do
        run rm -rf "${HOME:?}/.config/quickshell/$q"; run mv "$KEEP/quickshell/$q" "$HOME/.config/quickshell/"
    done
    [ -f "$KEEP/fish_variables" ] && run cp -a "$KEEP/fish_variables" "$HOME/.config/fish/fish_variables"
    $DRY || rmdir "$KEEP/quickshell" "$KEEP" 2>/dev/null || true
    $ii_ok || die "ii's installer didn't finish. Fix what it reported, then run this again (your backup: ${BACKUP/#$HOME/~})."
    $DRY || echo "$II_COMMIT" >"$STATE/ii-commit"
    ok "ii installed"
fi
# ii writes hypridle.conf.new beside an existing one; take ii's (it locks through the shell)
if [ -f "$HOME/.config/hypr/hypridle.conf.new" ]; then
    run mv -f "$HOME/.config/hypr/hypridle.conf.new" "$HOME/.config/hypr/hypridle.conf" && ok "Using ii's hypridle config"
fi

# ---------- end4-pC: the shell ----------
step "pctrade's end4-pC (pinned at ${E4_COMMIT:0:8}, with Syn's patches)"
if [ -d "$E4_DIR/.git" ] && [ -n "$(git -C "$E4_DIR" status --porcelain 2>/dev/null)" ]; then
    # Only Syn's patches from a previous run? Then just undo them. Anything else is the user's own
    # work: keep it in a stash rather than lose it.
    ours=false
    others=$(git -C "$E4_DIR" status --porcelain | grep -v -E ' (modules/common/models/gCloud/|modules/ii/screenTranslator/|scripts/screenTranslate/|services/Weather\.qml|modules/ii/bar/BarContent\.qml|modules/ii/bar/ActiveWindow\.qml|modules/ii/cheatsheet/|services/CheatsheetBinds\.qml|modules/common/Config\.qml|panelFamilies/IllogicalImpulseFamily\.qml|services/FirstRunExperience\.qml)' || true)
    if [ -z "$others" ] && git -C "$E4_DIR" apply -R --check "$SRC"/end4-pC/patches/*.patch 2>/dev/null; then ours=true; fi
    if $ours; then
        run git -C "$E4_DIR" checkout -q -f -- . && run git -C "$E4_DIR" clean -fdq -- scripts/screenTranslate modules/ii/cheatsheet services/CheatsheetBinds.qml
    else
        run git -C "$E4_DIR" stash push -q -u -m "syns-dotfiles $TS" && warn "Your own end4-pC changes are saved: git -C ${E4_DIR/#$HOME/~} stash list"
    fi
fi
pinned_checkout "$E4_REPO" "$E4_DIR" "$E4_COMMIT" || die "Could not fetch end4-pC."
for p in "$SRC"/end4-pC/patches/*.patch; do
    if $DRY; then info "[dry-run] apply $(basename "$p")"
    else git -C "$E4_DIR" apply "$p" || die "Patch $(basename "$p") doesn't apply to end4-pC ${E4_COMMIT:0:8}."; fi
done
ok "Installed: screen translator without an API key, weather by IP, bar scroll by thirds, centred window title, cheatsheet (Super+/)"

# ---------- packages for the layer ----------
step "Packages"
missing=()
for p in "${EXTRA_PACKAGES[@]}"; do installed_pkg "$p" || missing+=("$p"); done
if [ ${#missing[@]} -eq 0 ]; then ok "All installed: ${EXTRA_PACKAGES[*]}"
elif $NOPKG; then warn "Skipping (--no-packages). Missing: ${missing[*]}"
elif ask "Install ${missing[*]}?" Y; then
    run "${SUDO[@]}" pacman -S --needed --noconfirm "${missing[@]}" && ok "Installed" || warn "Some failed; the translator needs tesseract and translate-shell"
fi

# ---------- Syn's layer ----------
step "Syn's layer"
H="$HOME/.config/hypr"
run mkdir -p "$H/custom/extra" "$H/custom/hosts" "$HOME/.local/bin"
for f in variables env general rules keybinds execs; do run cp "$SRC/hypr/custom/$f.lua" "$H/custom/$f.lua"; done
for b in "${OUR_BINS[@]}"; do run install -m755 "$SRC/bin/$b" "$HOME/.local/bin/$b"; done
ok "Hyprland layer in ~/.config/hypr/custom/ (your own additions go in custom/extra/)"
# Monitor Settings: nwg-displays under a name you'd search for; it saves to monitors.lua, which ii loads
run mkdir -p "$HOME/.local/share/applications"
run cp "$SRC/applications/nwg-displays.desktop" "$HOME/.local/share/applications/nwg-displays.desktop"
has nwg-displays && ok "Monitor Settings (search \"monitor\" in the launcher)" \
    || warn "Monitor Settings needs nwg-displays (sudo pacman -S nwg-displays)"

# Kitty: Syn's block after ii's config (replaced, never duplicated)
KC="$HOME/.config/kitty/kitty.conf"
if [ -f "$KC" ]; then
    if $DRY; then info "[dry-run] add Syn's block to kitty.conf"
    else sed -i '/^# --- Syn.s overrides/,/^# --- end Syn.s overrides ---/d' "$KC"; printf '\n' >>"$KC"; cat "$SRC/kitty/overrides.conf" >>"$KC"; fi
    ok "Kitty: translucent, Ctrl+Alt+Up/Down/0 for opacity"
fi
run mkdir -p "$HOME/.config/fontconfig"
run cp "$SRC/fontconfig/fonts.conf" "$HOME/.config/fontconfig/fonts.conf"
$DRY || fc-cache -f >/dev/null 2>&1 || true
ok "Fonts: Google Sans Flex as the fallback for apps that don't read GTK/Qt settings"

# Leftovers from the Noctalia-era layout (all in the backup). user/helios.lua belongs to HELIOS: kept.
HOST=${SYNS_DOTFILES_HOST:-$(cat /etc/hostname 2>/dev/null || hostname)}
if [ -f "$H/user/hosts/$HOST.lua" ] && [ ! -f "$H/custom/hosts/$HOST.lua" ]; then
    run cp "$H/user/hosts/$HOST.lua" "$H/custom/hosts/$HOST.lua" && ok "Moved this machine's host file to custom/hosts/"
fi
old=""
for o in config noctalia.lua user/shared.lua user/vars.lua user/hosts; do [ -e "$H/$o" ] && old="$old $o"; done
for b in "${OLD_BINS[@]}"; do [ -e "$HOME/.local/bin/$b" ] && old="$old ~/.local/bin/$b"; done
if [ -n "$old" ]; then
    for o in config noctalia.lua user/shared.lua user/vars.lua user/hosts; do [ -e "$H/$o" ] && run rm -rf "${H:?}/$o"; done
    for b in "${OLD_BINS[@]}"; do [ -e "$HOME/.local/bin/$b" ] && run rm -f "$HOME/.local/bin/$b"; done
    ok "Cleared the old Syn's Noctalia files:$old (in the backup)"
    [ -f "$BACKUP/files/.config/hypr/user/shared.lua" ] && \
        warn "Personal binds from user/shared.lua aren't carried over: move what you need into custom/extra/*.lua"
fi

# This machine's monitors
step "This machine ($HOST)"
if [ -f "$H/custom/hosts/$HOST.lua" ]; then ok "Using custom/hosts/$HOST.lua"
elif $IN_HYPR && ! $DRY; then "$HOME/.local/bin/syns-host-init" | sed 's/^/    /'
else info "Created automatically from your monitors (and NVIDIA, if present) at first login"; fi

# ---------- end4-pC settings ----------
step "end4-pC settings"
CFG="$HOME/.config/illogical-impulse/config.json"
# Stop the shell while its config changes: it writes its own copy back and would undo the edit
if $IN_HYPR && has qs; then
    for c in end4-pC ii; do run qs kill -c "$c" >/dev/null 2>&1 || true; done
fi
apply_look=false
if [ ! -s "$CFG" ]; then apply_look=true
elif ! $INSTALLED; then ask "Apply Syn's look to end4-pC (bar, panels, colours)? Yours is in the backup" Y && apply_look=true
elif ! $UPDATE; then ask "Re-apply Syn's look over your end4-pC settings? (yours are in the backup)" N && apply_look=true
fi
# Default wallpaper: only on the first install, never again (updates and re-runs keep yours)
WP="$HOME/Pictures/Wallpapers/4k_sakura_mountains.jpg"
set_wallpaper=false
if ! $INSTALLED && [ -f "$SRC/wallpapers/4k_sakura_mountains.jpg" ]; then
    set_wallpaper=true
    run mkdir -p "$HOME/Pictures/Wallpapers"
    [ -f "$WP" ] || run cp "$SRC/wallpapers/4k_sakura_mountains.jpg" "$WP"
fi
KB=$(localectl status 2>/dev/null | awk -F': *' '/X11 Layout/ {print $2}' | cut -d, -f1)
KB=${KB:-us}
if $DRY; then info "[dry-run] update $CFG (look: $apply_look, keyboard: $KB)"
else
    mkdir -p "$(dirname "$CFG")"
    [ -s "$CFG" ] || echo '{}' >"$CFG"
    base="$CFG"; tmp=$(mktemp)
    if $apply_look; then jq -s '.[0] * .[1]' "$CFG" "$SRC/end4-pC/look.json" >"$tmp" && cat "$tmp" >"$CFG"; fi
    # Machine settings: keyboard from the system, weather on and located by IP unless a city is set
    if $set_wallpaper; then jq --arg wp "$WP" '.background.wallpaperPath = $wp' "$CFG" >"$tmp" && cat "$tmp" >"$CFG"; fi
    jq --arg kb "$KB" '.hyprland.input.kbLayout = $kb
        | .bar.weather.enable = true
        | if ((.bar.weather.city // "") == "") then .bar.weather.enableGPS = false else . end' "$CFG" >"$tmp" && cat "$tmp" >"$CFG"
    rm -f "$tmp"
fi
$apply_look && ok "Applied Syn's look" || ok "Kept your end4-pC settings"
ok "Keyboard layout: $KB (from the system; change it in end4-pC Settings)"
$set_wallpaper && ok "Wallpaper: 4k_sakura_mountains (artwork by Afera XV; set once, yours from now on)"
# end4-pC writes Hyprland settings to shellOverrides/main.lua (loaded after custom/); sync the layout now
SO="$H/hyprland/shellOverrides/main.lua"
if [ -f "$SO" ] && [ -f "$E4_DIR/scripts/hyprland/hyprconfigurator.py" ]; then
    run python3 "$E4_DIR/scripts/hyprland/hyprconfigurator.py" --file "$SO" --set input:kb_layout "$KB" >/dev/null
fi

# Idle timings: end4-pC keeps them in its config and writes them to hypridle.conf only when changed in
# Settings, so ii's file (lock 5 min, sleep 15 min) would win. Write Syn's (lock 30 min, no sleep) with
# end4-pC's own tool whenever Syn's look is applied; updates keep this machine's choice.
HI="$H/hypridle.conf"; HIC="$E4_DIR/scripts/hyprland/hypridleconfigurator.py"
if $apply_look && [ -f "$HI" ] && [ -f "$HIC" ] && [ -s "$CFG" ]; then
    lk=$(jq -r '.hyprland.idle.lock // 1800' "$CFG"); so=$(jq -r '.hyprland.idle.screenOff // 600' "$CFG"); sp=$(jq -r '.hyprland.idle.suspend // 0' "$CFG")
    run python3 "$HIC" --file "$HI" --lock "$lk" --screen-off "$so" --suspend "$sp" >/dev/null \
        && ok "Idle: lock after $((lk / 60)) min, screen off after $((so / 60)) min, $([ "$sp" -gt 0 ] && echo "sleep after $((sp / 60)) min" || echo "no automatic sleep")"
fi

# ---------- login ----------
dm_on=false
for dm in sddm gdm ly greetd lightdm plasmalogin; do systemctl is-enabled "$dm" >/dev/null 2>&1 && dm_on=true; done
if ! $dm_on && ! $NOPKG; then
    step "Login manager"
    if ask "No login manager is enabled. Install and enable SDDM?" Y; then
        run "${SUDO[@]}" pacman -S --needed --noconfirm sddm && run "${SUDO[@]}" systemctl enable sddm && ok "SDDM enabled"
    fi
fi

# ---------- apply ----------
step "Applying"
if $IN_HYPR; then
    if pgrep -x noctalia >/dev/null 2>&1; then run pkill -x noctalia && ok "Stopped Noctalia"; fi
    for pat in hyprpanel waybar swaync dunst mako; do
        pgrep -x "$pat" >/dev/null 2>&1 && { run pkill -x "$pat"; info "Stopped $pat"; }
    done
    run hyprctl reload >/dev/null && ok "Hyprland reloaded"
    # A reload drops the workspace-to-monitor rules, which are only rebuilt at login and on hotplug
    $DRY || { sleep 1; hyprctl eval 'SYNS_PLACE_WORKSPACES()' >/dev/null 2>&1 || true; }
    errs=$($DRY || hyprctl configerrors 2>/dev/null | grep -v '^\s*$' || true)
    [ -n "${errs:-}" ] && warn "Hyprland reported: $errs"
    run hyprctl dispatch 'hl.dsp.exec_cmd("qs -c end4-pC")' >/dev/null && ok "end4-pC started"
    if $set_wallpaper && [ -x "$E4_DIR/scripts/colors/switchwall.sh" ]; then
        run hyprctl dispatch "hl.dsp.exec_cmd(\"sleep 3; '$E4_DIR/scripts/colors/switchwall.sh' '$WP'\")" >/dev/null && ok "Wallpaper applied (colours follow it)"
    fi
    if has hypridle; then
        pkill -x hypridle >/dev/null 2>&1 || true
        run hyprctl dispatch 'hl.dsp.exec_cmd("hypridle")' >/dev/null && ok "hypridle restarted (Super+L locks through end4-pC)"
    fi
    pkill -USR1 -x kitty 2>/dev/null || true
else
    info "Log in to the Hyprland session to see everything."
fi

if ! $DRY; then
    date -Is >"$STATE/installed"
    if [ "$SRC" = "${script_dir:-}/files" ] && git -C "$script_dir" rev-parse HEAD >/dev/null 2>&1; then
        git -C "$script_dir" rev-parse HEAD >"$STATE/installed-commit"
    else
        curl -fsSL -m 6 -H "Accept: application/vnd.github.sha" "https://api.github.com/repos/$REPO/commits/$BRANCH" \
            >"$STATE/installed-commit.tmp" 2>/dev/null && mv "$STATE/installed-commit.tmp" "$STATE/installed-commit" || rm -f "$STATE/installed-commit.tmp"
    fi
fi

printf '\n%sDone.%s Tap Super for the launcher (type < for every keybind), Super+Escape for Settings.\n' "$G$B" "$N"
printf '%sAt the login screen choose "Hyprland", not the UWSM session. Run this again any time for the menu.%s\n' "$D" "$N"
