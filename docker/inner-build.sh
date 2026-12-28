#!/usr/bin/env bash
# Omni OS — inner build steps, meant to run INSIDE the build container
# (docker/build-on-mac.sh launches it detached via `docker run -d`).
#
# IMPORTANT: the repo bind-mount from macOS is mounted noexec, which breaks
# debootstrap ("Cannot install into target ... mounted with noexec"). So we
# rsync the source into container-local /work (ext4, exec OK), build there,
# and copy the ISO back out to the mounted repo when done.

set -euo pipefail

ARCH="${ARCH:-amd64}"

echo "=== [0/4] Copying source into container-local /work ==="
rm -rf /work
mkdir -p /work
rsync -a --exclude target --exclude .git --exclude 'iso/build' --exclude 'iso/output' /build/ /work/

echo "=== [1/4] Compiling Tauri apps (arch: $ARCH) ==="
cd /work
for app in assistant apps/settings apps/launcher; do
    echo "--- cargo build --release: $app"
    (cd "$app" && cargo build --release)
done

echo "=== [2/4] Staging apps into the ISO ==="
STAGE=iso/config/includes.chroot
rm -rf "$STAGE"
mkdir -p "$STAGE/usr/local/bin" "$STAGE/usr/share/applications"
install -m755 assistant/target/release/omni-assistant    "$STAGE/usr/local/bin/"
install -m755 apps/settings/target/release/omni-settings "$STAGE/usr/local/bin/"
install -m755 apps/launcher/target/release/omni-launcher "$STAGE/usr/local/bin/"
cp apps/desktop-files/*.desktop "$STAGE/usr/share/applications/"
chmod -R a+rX "$STAGE"

echo "=== [3/4] Building the ISO (live-build) ==="
cd iso
./build-iso.sh

echo "=== [4/4] Copying the ISO back to the mounted repo ==="
mkdir -p /build/iso/output
cp output/*.iso output/*.sha256 output/*.md5 /build/iso/output/ 2>/dev/null || true

echo ""
echo "=== BUILD COMPLETE ==="
ls -lh /build/iso/output/
