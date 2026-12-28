#!/usr/bin/env bash
# Omni OS — Build the ISO on macOS via Docker (no VM setup needed)
#
# Usage:
#   ./docker/build-on-mac.sh                # auto-detect arch
#   ARCH=amd64 ./docker/build-on-mac.sh     # force amd64 ISO
#
# How it works:
#   1. Checks Docker is installed and running
#   2. Detects your Mac's architecture (Apple Silicon → arm64 ISO, Intel → amd64)
#   3. Builds the build-environment image (first run only, ~5 min)
#   4. Launches the build as a DETACHED container (survives terminal close)
#   5. Follow the logs; the ISO appears in iso/output/ when done
#
# Monitor:   docker logs -f omni-build
# Re-run:    ./docker/build-on-mac.sh   (stops any previous run first)
#
# Requirements: Docker Desktop (https://docker.com) or OrbStack, ~50 GB free.

set -euo pipefail

GREEN='\033[0;32m'; BLUE='\033[0;34m'; RESET='\033[0m'
info()    { echo -e "${BLUE}→${RESET} $*"; }
success() { echo -e "${GREEN}✓${RESET} $*"; }
error()   { echo -e "✗ $*"; exit 1; }

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# ── 1. Docker check ───────────────────────────────────────────────────────────

command -v docker >/dev/null 2>&1 || error \
    "Docker is not installed. Install Docker Desktop (https://docker.com) or OrbStack, then re-run."

docker info >/dev/null 2>&1 || error \
    "Docker is not running. Start Docker Desktop (or OrbStack) and re-run."

# ── 2. Architecture ───────────────────────────────────────────────────────────

if [[ -z "${ARCH:-}" ]]; then
    case "$(uname -m)" in
        arm64)  ARCH="arm64"  ;;
        x86_64) ARCH="amd64"  ;;
        *) error "Unknown architecture: $(uname -m)" ;;
    esac
fi
info "Target architecture: $ARCH"

# ── 3. Build the environment image (cached after first run) ──────────────────

info "Building the build-environment image (first run takes ~5 min)…"
docker build --platform "linux/$ARCH" -t omni-build-env "$REPO_ROOT/docker"
success "Build environment ready"

# ── 4. Launch the build as a detached container ───────────────────────────────
# Detached = the container keeps running even if this terminal closes.
# Logs stream server-side: `docker logs -f omni-build`

docker rm -f omni-build >/dev/null 2>&1 || true

info "Launching build container (detached)…"
docker run -d --name omni-build --privileged \
    -v "$REPO_ROOT":/build \
    -e ARCH="$ARCH" \
    -w /build \
    omni-build-env \
    bash docker/inner-build.sh >/dev/null

success "Build running. Follow it with:"
echo ""
echo "    docker logs -f omni-build"
echo ""
echo "The ISO will appear in iso/output/ when the container finishes"
echo "(check status: docker inspect -f '{{.State.Status}} {{.State.ExitCode}}' omni-build)"
