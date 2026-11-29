# NixOS laptop configuration

Reproducible NixOS configuration for the `laptop` host and user `n1ckerr0r`.
The flake builds the operating system, desktop, development environment,
services and the embedded Home Manager profile as one configuration.

## Quick start

The checkout path is intentionally fixed. Clone the repository together with
all nested repositories:

```sh
git clone --recurse-submodules \
  git@github.com:n1ckerr0r/nixos-configuration.git \
  /home/n1ckerr0r/nixos-config
cd /home/n1ckerr0r/nixos-config
```

Evaluate and build before switching the running system:

```sh
nix flake check
nix build .#nixosConfigurations.laptop.config.system.build.toplevel
sudo nixos-rebuild switch --flake .#laptop
```

Format tracked Nix files with:

```sh
nix fmt
```

## Architecture

`flake.nix` pins external inputs and exports `nixosConfigurations.laptop`.
`hosts/laptop/default.nix` is the composition root. It imports hardware and
network settings, reusable system modules and the Home Manager profile.

```text
flake.nix
├── hosts/laptop/                 host hardware, network and module imports
├── assets/                       wallpapers required by system and user links
├── modules/
│   ├── apps/                     desktop/CLI apps and external integrations
│   ├── desktop/                  Niri, Noctalia, GTK, portals and SDDM
│   ├── dev/                      editors, tools and language toolchains
│   ├── input/                    keyboard, keyd and tablet
│   ├── services/                 audio, databases, Docker, monitoring, etc.
│   ├── boot.nix
│   ├── core.nix
│   └── users/
└── home/n1ckerr0r/
    ├── profile.nix              Home Manager packages and MIME defaults
    ├── desktop/                 user-session modules and helper programs
    ├── dotfiles.nix             map from repository files to $HOME
    └── dotfiles/                nested dotfiles repository
```

System packages and services stay in Nix modules. Editable application settings
live in the dotfiles repository and are exposed with Home Manager
`mkOutOfStoreSymlink`, so editing the live config edits the repository file.

The NixOS flake does not read files from Git submodules while evaluating. Assets
needed by the system live in the main repository; submodules are used only as
editable runtime sources for Home Manager links.

## Four repositories

The tree contains exactly four Git repositories:

| Repository | Local path | Parent |
| --- | --- | --- |
| `nixos-configuration` | repository root | — |
| `dotfiles` | `home/n1ckerr0r/dotfiles` | `nixos-configuration` |
| `vscode-configuration` | `home/n1ckerr0r/dotfiles/vscode` | `dotfiles` |
| `nvim-configuration` | `home/n1ckerr0r/dotfiles/nvim` | `dotfiles` |

VS Code and Neovim are submodules of `dotfiles`; `dotfiles` is a submodule of
the NixOS repository. Commit from the deepest repository outward:

```sh
git -C home/n1ckerr0r/dotfiles/vscode add -A
git -C home/n1ckerr0r/dotfiles/vscode commit

git -C home/n1ckerr0r/dotfiles add vscode nvim
git -C home/n1ckerr0r/dotfiles commit

git add home/n1ckerr0r/dotfiles
git commit
```

After pulling changes, synchronize nested repositories with:

```sh
git submodule update --init --recursive
```

## Important decisions

### Fixed checkout path

The repository must remain at `/home/n1ckerr0r/nixos-config`.
`home/n1ckerr0r/dotfiles.nix` deliberately uses that location for editable
out-of-store links. Moving or renaming the checkout will break those links even
if the Nix configuration itself still evaluates.

### Programs outside Nix

All integration for intentionally manual software is centralized in
`modules/apps/manual.nix`:

- AdGuard VPN CLI must exist at `/opt/adguardvpn_cli/adguardvpn-cli`.
- Live System Captions must exist at
  `/home/n1ckerr0r/bin/live-system-captions`.

Nix supplies checked wrappers and the desktop integration, but does not install
or update these two programs. New manual prerequisites must be added to the same
module and documented here.

Yandex Browser and Claude Desktop are different: their flakes repackage the
official DEB releases into Nix derivations, so they remain declarative and do
not use host `apt` or `dpkg`.

### Cisco Packet Tracer

Packet Tracer 9 is installed through nixpkgs, but Cisco requires downloading its
installer manually. Before rebuilding, download `CiscoPacketTracer_900_Ubuntu_64bit.deb`
from [Cisco Networking Academy](https://www.netacad.com/resources/lab-downloads),
then add it to the Nix store:

```sh
nix-prefetch-url --type sha256 file://$HOME/Downloads/CiscoPacketTracer_900_Ubuntu_64bit.deb
```

The package checks the installer against the hash pinned in nixpkgs. After the
rebuild, start it from the application menu or run `packettracer9`.

### DEB packages

The NixOS host does not support installing packages directly with `apt` or
`dpkg`. Use the Debian Distrobox helper instead:

```sh
debbox install ~/Downloads/package.deb
debbox enter
```

Packages installed this way live inside the `debian` container, not in the
NixOS root filesystem. Prefer a path under `$HOME`; host `/tmp` is not a stable
shared package location.

### AdGuard VPN routing

`adguardvpn-sites` keeps only explicit domain bypasses. The former RU-wide
address-list downloader, marker, timer and cached routes were removed because
country-wide routing is unnecessary.

Add a domain or a URL to the bypass list (the command prompts for sudo):

```sh
adguardvpn-exclude 'https://example.ru/page'
adguardvpn-sites add api.example.ru
adguardvpn-sites list
adguardvpn-sites status api.example.ru
adguardvpn-sites remove api.example.ru
```

Entries are stored in `/var/lib/adguardvpn-bypass/domains` and persist across
reboots. Rules are applied on changes and refreshed every 30 minutes. The exact
hostname and its `www` variant are resolved; subdomains are not automatically
included, so add any other hostnames a site needs separately. Routing is based
on resolved IP addresses, so sites sharing an IP can also bypass the VPN, and
DNS changes can take until the next refresh to be reflected. Browser-specific
DNS or cached addresses can produce different results. `status` reports the
routes for currently resolved addresses, not every connection a site makes.

Yandex Browser uses an independent direct route. It connects to a loopback-only
Dante SOCKS proxy; connections owned by the dedicated `dante` user match a
higher-priority `uidrange` rule and select the normal `main` routing table before
AdGuard VPN's catch-all rule. Dante and its `wlp2s0` binding must remain for this
browser-specific route on the laptop.

### Generated and mutable files

Runtime caches, logs, Zsh completion dumps, Home Manager backups and application
state do not belong in Git. GTK settings are generated by Home Manager. OBS
state is intentionally unmanaged because OBS replaces its configuration file
atomically and would break an editable symlink.

### Start command

There is one `start` command, defined in `modules/start.nix`. It mutes the
default audio sink, then opens the normal application set and moves to the
configured Niri workspace.
