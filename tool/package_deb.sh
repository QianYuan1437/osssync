#!/usr/bin/env bash
set -euo pipefail
version=$1
root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
install -d "$root/DEBIAN" "$root/usr/lib/osssync" "$root/usr/bin" "$root/usr/share/applications"
cp -a build/linux/x64/release/bundle/. "$root/usr/lib/osssync/"
ln -s ../lib/osssync/osssync "$root/usr/bin/osssync"
install -Dm644 assets/icons/cloud.png "$root/usr/share/pixmaps/osssync.png"
cat > "$root/usr/share/applications/osssync.desktop" <<'DESKTOP'
[Desktop Entry]
Type=Application
Name=OSS Sync
Comment=Synchronize files with Alibaba Cloud OSS
Exec=osssync
Icon=osssync
Terminal=false
Categories=Utility;FileTransfer;
DESKTOP
cat > "$root/DEBIAN/control" <<EOF
Package: osssync
Version: $version
Architecture: amd64
Maintainer: Ronald Joe
Section: utils
Priority: optional
Depends: libgtk-3-0, libsecret-1-0, libayatana-appindicator3-1, libstdc++6, libblkid1, zenity
Description: Desktop file synchronization for Alibaba Cloud OSS
EOF
mkdir -p dist
pkg="dist/osssync_${version}_amd64.deb"
dpkg-deb --root-owner-group --build "$root" "$pkg"
test "$(dpkg-deb -f "$pkg" Version)" = "$version"
test -x "$root/usr/bin/osssync"
