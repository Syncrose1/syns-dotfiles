# Syn's dotfiles

Syn's desktop, installable on any Arch-based machine (CachyOS recommended) with one command:

```bash
curl -fsSL https://raw.githubusercontent.com/Syncrose1/syns-dotfiles/main/install.sh | bash
```

Run the same command again on an installed machine for a menu: update, arrange monitors,
shortcuts, restore a backup.

## What you get

| Layer | What | Where it comes from |
|---|---|---|
| Base | Hyprland config, fish, kitty, foot, fuzzel, fonts, matugen theming | [end-4's illogical-impulse](https://github.com/end-4/dots-hyprland), installed by its own installer at a pinned commit |
| Shell | Bar, launcher, panels, notifications, lock screen, Settings | [pctrade's end4-pC](https://github.com/pctrade/end4-pC) at a pinned commit, plus two patches (below) |
| Syn's layer | **Monitor Settings** (nwg-displays, in the launcher), workspaces that follow monitors, host file per machine, Zen as browser, adaptive pointer, translucent kitty, font fallback, Syn's end4-pC look | this repo |

The patches to end4-pC:

1. **Screen translator without Google Cloud** (Super+Shift+T): text is read offline with
   tesseract and translated with translate-shell. No API key or account. (translate-shell uses
   public web translators, so the text itself does leave the machine.) More languages:
   `sudo pacman -S tesseract-data-<lang>`.
2. **Weather without GPS**: when no city is set, the location comes from your IP address
   (geoclue never gets a fix on most desktops).
3. **Bar scrolling by thirds**: scroll over the left third of the bar for brightness, the right
   third for volume (end4-pC only had thin strips in the top corners). Clicks pass through.
4. **Window title on one line**: the faint app name above it is gone, so the title sits on the
   bar's centre line with everything else.
5. **Cheatsheet (Super+/)**: ii's keybind cheatsheet, which end4-pC dropped, ported back. It lists
   the live binds by category (a description starting `Category:` puts a bind under that heading),
   so your own binds in `custom/` show up too.
6. **First run keeps a configured wallpaper**: end4-pC's first start no longer replaces a wallpaper
   that's already set (the installer sets one).

## Options

Pass them after `bash -s --` when piping, e.g. `curl ... | bash -s -- --dry-run`.

| Option | |
|---|---|
| `--dry-run` | show what would happen, change nothing |
| `--yes` | accept every default without asking |
| `--no-packages` | install no packages: ii's files only, no dependencies, no system upgrade, no sudo for ii |
| `--reinstall-base` | run ii's installer again even if this machine already has the pinned version |
| `--uninstall` | restore the configs from a backup |

## What it does, in order

1. Fetches end-4's dots-hyprland at the pinned commit (`files/ii-COMMIT`).
2. **Backs up** everything it may replace to `~/.local/state/syns-dotfiles/backups/<time>/`
   (the first backup and the three newest are kept).
3. Stops and offers to uninstall a previous shell (Noctalia, Caelestia, DMS, HyprPanel...).
4. Runs **ii's own installer**. ii does a full system upgrade first, so its Quickshell build
   matches your Qt. Around it, the installer handles what ii gets wrong for an existing setup:
   - removes the stock `quickshell` package first (ii's build conflicts with it, and ii's
     installer answers pacman's "remove it?" with No);
   - keeps other configs in `~/.config/quickshell/` (ii's installer replaces the whole folder);
   - keeps fish's saved variables (ii overwrites them with an old copy);
   - takes ii's `hypridle.conf` when ii leaves it as `.new`.
5. Clones end4-pC at the pinned commit (`files/end4-pC/COMMIT`) and applies the patches.
   Local edits you made to end4-pC are kept in a `git stash`, never thrown away.
6. Installs Syn's layer into `~/.config/hypr/custom/`, kitty's block, the font fallback.
7. Creates `custom/hosts/<hostname>.lua` from your monitors (and NVIDIA, if it drives a display).
8. Applies Syn's end4-pC look on the first install (asks first), sets the keyboard layout from
   the system (`localectl`), turns weather on, and sets the idle timings: lock after 30 minutes,
   screen off after 10, no automatic sleep (change them in end4-pC Settings). **On the first install only**, sets the default
   wallpaper (`~/Pictures/Wallpapers/4k_sakura_mountains.jpg`); after that it never touches your
   background.
9. Reloads Hyprland and starts end4-pC.

At the login screen choose **Hyprland**, not the UWSM session (ii's requirement).

## Your own changes

- `~/.config/hypr/custom/extra/*.lua`: your Hyprland additions. Loaded last, in name order,
  never touched by the installer. Give binds a description like `"Apps: Obsidian"` to list them
  under that heading in the cheatsheet.
- `~/.config/hypr/custom/hosts/<hostname>.lua`: this machine's monitors and environment.
  `syns-host-init --force` recreates it.
- **Monitor Settings** (search "monitor" in the launcher): arrange displays, resolution, refresh
  rate, scale. It saves to `~/.config/hypr/monitors.lua`, which loads after the host file and wins.
- end4-pC Settings (Super+Escape): bar, panels, colours, keyboard layout, Hyprland look.
  end4-pC writes Hyprland settings to `hyprland/shellOverrides/main.lua`, which loads after
  `custom/`, so change those there, not in Lua.

Personal things (your own apps, binds, project hooks) don't belong in this repo: keep them in
`custom/extra/`, installed by a separate private add-on.

## Maintaining

| Task | |
|---|---|
| Save this machine's end4-pC look into the repo | `tools/snapshot-end4pc` (uses end4-pC's own preset filter: no keys, paths or personal settings) |
| Rebuild the end4-pC patches after changing end4-pC | `tools/refresh-patches` |
| Move to a newer ii or end4-pC | update `files/ii-COMMIT` / `files/end4-pC/COMMIT`, check the patches still apply, test |

Testing without touching the live session: a throwaway `HOME` (and `XDG_*_HOME`) with
`SYNS_NO_HYPR=1` and `--no-packages`; `SYNS_II_REPO` / `SYNS_E4_REPO` point the clones at local
copies.

The Noctalia-era version of this repo is tagged `noctalia-final`.

## Credits

Wallpaper `4k_sakura_mountains.jpg`: artwork by **Afera XV** (signed on the image), upscaled and
cropped to 3840×2160. All rights remain with the artist; it will be removed on request.


[end-4](https://github.com/end-4/dots-hyprland) for illogical-impulse,
[pctrade](https://github.com/pctrade/end4-pC) for end4-pC (both GPL-3.0).
