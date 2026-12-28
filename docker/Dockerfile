# Omni OS — ISO build environment (Linux container)
# Used by docker/build-on-mac.sh so the whole OS builds from macOS with no
# manual VM setup. Works on Apple Silicon (arm64 ISOs) and Intel (amd64).

FROM debian:bookworm

ENV DEBIAN_FRONTEND=noninteractive

# live-build toolchain (per-arch GRUB) + Rust/Tauri build deps — the three
# Tauri apps are compiled inside this container before the ISO build
RUN apt-get update && apt-get install -y \
        live-build debootstrap rsync squashfs-tools xorriso \
        mtools dosfstools \
        git curl wget ca-certificates \
        build-essential pkg-config \
        libwebkit2gtk-4.1-dev libssl-dev libgtk-3-dev librsvg2-dev \
    && if [ "$(dpkg --print-architecture)" = amd64 ]; then \
           apt-get install -y grub-pc-bin grub-efi-amd64-bin; \
       else \
           apt-get install -y grub-efi-arm64-bin; \
       fi \
    && rm -rf /var/lib/apt/lists/*

# Rust toolchain
RUN curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --no-modify-path
ENV PATH="/root/.cargo/bin:${PATH}"

WORKDIR /build
