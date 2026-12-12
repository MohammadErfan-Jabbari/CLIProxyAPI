#!/usr/bin/env bash
# Deterministic release build for CLIProxyAPI with cgo plugin support enforced.
# Without CGO_ENABLED=1, Go silently compiles the stub loader without .so plugin support.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT_DIR="${1:-$ROOT/dist}"
VERSION="${VERSION:-$(git -C "$ROOT" describe --tags --always --dirty)}"
COMMIT="$(git -C "$ROOT" rev-parse --short HEAD)"
BUILD_DATE="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
BIN="$OUT_DIR/cli-proxy-api-linux-amd64"
SUMS="$OUT_DIR/cli-proxy-api-SHA256SUMS"

mkdir -p "$OUT_DIR"

echo "==> Running unit tests (CGO_ENABLED=1)"
(cd "$ROOT" && CGO_ENABLED=1 go test ./...)

echo "==> Building $BIN (version=$VERSION commit=$COMMIT)"
(
  cd "$ROOT"
  CGO_ENABLED=1 go build \
    -ldflags "-s -w -X 'main.Version=$VERSION' -X 'main.Commit=$COMMIT' -X 'main.BuildDate=$BUILD_DATE'" \
    -o "$BIN" ./cmd/server
)

echo "==> Verifying plugin loader is linked into binary"
if ! nm -D "$BIN" 2>/dev/null | grep -q 'dlopen' && ! strings "$BIN" | grep -q 'pluginhost: plugin loaded'; then
  echo "ERROR: built binary is missing cgo plugin loader support" >&2
  exit 1
fi
"$BIN" --help 2>&1 | head -n 5 || true

(cd "$OUT_DIR" && sha256sum "$(basename "$BIN")" > "$(basename "$SUMS")")
cat "$SUMS"
