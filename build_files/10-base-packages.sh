#!/bin/bash
set -euxo pipefail

#
# Base
#

pkgs=(
    blas
    bzip2-libs
    glibc-langpack-en
    lapack
    libxcrypt-compat
    newt
    polkit
    sudo

    # Bootloader
    systemd-boot-unsigned

    # Radio 
    bluez
    NetworkManager
    NetworkManager-wifi
    wpa_supplicant

    # Hardware support
    dracut
    dracut-config-generic
    upower
    atheros-firmware
    qcom-firmware

    # CLI tools
    binutils
    btop
    btrfs-progs
    cabextract
    curl
    distrobox
    evtest
    fuse
    gdisk
    git
    htop
    jq
    lsb_release
    lsof
    parted
    python-unversioned-command
    python3-gobject
    python3-websocket-client
    rsync
    tailscale
    unzip
    wireguard-tools
    xz

    # Audio
    alsa-lib
    alsa-ucm
    alsa-utils
    pipewire
    pipewire-alsa
    pipewire-pulseaudio
    pipewire-utils
    pulseaudio-utils
    wireplumber

    # Graphics - see 12-armada-packages.sh for mesa
    openal-soft
    SDL2_gfx
    SDL2_image
    SDL2_ttf
    sdl2-compat
    vulkan-loader
    vulkan-tools

    # FEX dependencies - see 12-armada-packages.sh for the main package
    erofs-fuse
    erofs-utils
    fuse-libs
    fuse-overlayfs
    squashfs-tools
    squashfuse

    # Steam extras - see 12-armada-packages.sh for the main package
    steam-devices
    steam-notif-daemon
)

# --refresh: a local build's /var/cache mount can hold stale repo metadata.
dnf5 -y install --refresh --nogpgcheck \
    --repofrompath 'terra,https://repos.fyralabs.com/terra$releasever' \
    terra-release

dnf5 -y install --refresh --setopt=install_weak_deps=False "${pkgs[@]}"


#
# Desktop
#

# GNOME Desktop
gnome_excludes=(
    # Software updates - handled by bootc in Steam
    gnome-software
    PackageKit
    PackageKit-glib

    # Power policy - armada-powerd and steamos-manager own it
    power-profiles-daemon
    tuned
    tuned-ppd

    # First-run apps
    gnome-initial-setup
    gnome-tour

    # Terra's cardwire also provides switcheroo-control for gnome-shell, but
    # gamescope-session launches Steam through it and fails without cardwired.
    cardwire
)

gnome_pkgs=(
    gnome-shell
    gnome-session-wayland-session
    gnome-settings-daemon
    gnome-control-center
    gnome-keyring
    gnome-keyring-pam
    gnome-backgrounds
    gnome-bluetooth
    xdg-desktop-portal-gnome
    xdg-desktop-portal-gtk
    xdg-user-dirs-gtk
    adwaita-icon-theme
    adwaita-mono-fonts
    adwaita-sans-fonts
    glib-networking
    gvfs
    gvfs-mtp
    gvfs-smb

    # Core apps
    gnome-system-monitor
    gnome-text-editor
    loupe
    nautilus
    ptyxis
)

dnf5 -y install --setopt=install_weak_deps=False \
    "${gnome_excludes[@]/#/--exclude=}" "${gnome_pkgs[@]}"

desktop_pkgs=(
    # Login Manager
    sddm
    seatd

    # On-screen keyboard for the SDDM greeter when autologin fails
    qt6-qtvirtualkeyboard

    # Session packages
    dbus-broker
    dbus-x11
    desktop-file-utils
    gtk-update-icon-cache
    xdg-terminal-exec
    xdg-user-dirs

    # Desktop extras
    gtk2
    gtk4
    libadwaita
    libappindicator
    libdbusmenu-gtk3
    xorg-x11-server-Xwayland
    zenity

    # SMB
    libsmbclient
    cifs-utils

    # Miscellaneous
    cage
    firefox
    heroic-games-launcher
    waydroid
    wl-clipboard
    wlr-randr

    # Extra fonts
    google-noto-color-emoji-fonts
    google-noto-sans-arabic-vf-fonts
    google-noto-sans-cjk-fonts
    google-noto-sans-devanagari-vf-fonts
    google-noto-sans-hebrew-vf-fonts
    google-noto-sans-mono-fonts
    google-noto-sans-thai-vf-fonts
    google-noto-sans-vf-fonts
)

dnf5 -y install --setopt=install_weak_deps=False "${desktop_pkgs[@]}"

#
# Multimedia
#

dnf5 -y install --setopt=install_weak_deps=False \
    --repofrompath 'negativo-multimedia,https://negativo17.org/repos/multimedia/fedora-$releasever/$basearch/' \
    --setopt=negativo-multimedia.gpgcheck=0 \
    --setopt=negativo-multimedia.repo_gpgcheck=0 \
    ffmpeg \
    ffmpeg-libs \
    gstreamer1-plugin-libav \
    gstreamer1-plugins-ugly \
    libavcodec \
    libfdk-aac \
    libldac

# Install the remaining plugins from Fedora; Negativo17's full -bad package
# pulls a large soundfont payload that Armada does not need.
dnf5 -y install --setopt=install_weak_deps=False \
    gstreamer1-plugin-dav1d \
    gstreamer1-plugin-openh264 \
    gstreamer1-plugins-bad-free \
    gstreamer1-plugins-good

#
# Flatpak setup
#

dnf5 -y install --setopt=install_weak_deps=False \
    --repofrompath 'copr-ublue-os-packages,https://download.copr.fedorainfracloud.org/results/ublue-os/packages/fedora-$releasever-$basearch/' \
    --setopt=copr-ublue-os-packages.gpgcheck=0 \
    --setopt=copr-ublue-os-packages.repo_gpgcheck=0 \
    bazaar \
    flatpak

mkdir -p /etc/flatpak/remotes.d
curl --retry 3 -fsSL -o /etc/flatpak/remotes.d/flathub.flatpakrepo \
    https://dl.flathub.org/repo/flathub.flatpakrepo
