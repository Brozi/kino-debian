#!/usr/bin/env bash
set -euo pipefail

# Passed automatically by Brozi/make-deb's reusable workflow
: "${DEB_PACKAGE_NAME:?Set DEB_PACKAGE_NAME to the Debian package name}"
: "${DEB_SOURCE_DIR:?Set DEB_SOURCE_DIR to the staging directory}"

# --- Package-specific settings ---
# Override BIN_NAME if the compiled binary differs from package_name
BIN_NAME="${BIN_NAME:-${DEB_PACKAGE_NAME}}"

# Path to the main package (the main.go file) relative to upstream/ (e.g., "." or "./cmd/${BIN_NAME}")
GO_MAIN_PKG="./cmd/kino"

# Go toolchain version: "auto" downloads the latest stable release from go.dev,
# or pin a specific version in X.Y.Z format (e.g., "1.24.0")
GO_VERSION="${GO_VERSION:-auto}"

# Set to "1" if the project requires cgo / C libraries
CGO_ENABLED="${CGO_ENABLED:-0}"

# Build-time system dependencies (add C library -dev packages here when CGO_ENABLED=1;
# build-essential and pkg-config are added automatically when CGO_ENABLED=1)
APT_PACKAGES=()
# APT_PACKAGES+=(libsqlite3-dev libpcap-dev)

# Extra flags passed to `go build` (e.g., -tags "netgo osusergo" or -mod=vendor)
GO_BUILD_ARGS=(-trimpath)

# Linker flags passed via -ldflags (leave empty to keep defaults/debug symbols)
# Example with version injection (adjust the import path to match upstream):
#   GO_LDFLAGS="-s -w -X main.version=${PACKAGE_VERSION:?Set PACKAGE_VERSION}"
GO_LDFLAGS="-s -w"
# ---------------------------------

if [[ "${CGO_ENABLED}" == "1" ]]; then
  APT_PACKAGES=(build-essential pkg-config "${APT_PACKAGES[@]+"${APT_PACKAGES[@]}"}")
fi

if ((${#APT_PACKAGES[@]} > 0)); then
  apt-get update
  DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    "${APT_PACKAGES[@]}"
fi

GO_INSTALL_DIR="${GO_INSTALL_DIR:-/usr/local}"
export PATH="${GO_INSTALL_DIR}/go/bin:${PATH}"

if [[ "${GO_VERSION}" == "auto" ]]; then
  TARGET_GO="$(curl -fsSL "https://go.dev/VERSION?m=text" | head -n1 | tr -d '[:space:]')"
else
  TARGET_GO="go${GO_VERSION#go}"
fi

if [[ ! "${TARGET_GO}" =~ ^go[0-9]+\.[0-9]+(\.[0-9]+)?(rc[0-9]+|beta[0-9]+)?$ ]]; then
  echo "::error::Invalid Go version '${TARGET_GO}'."
  exit 1
fi

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "${TMP_DIR}"' EXIT

INSTALLED_GO=""
if command -v go >/dev/null 2>&1; then
  INSTALLED_GO="$(go version | awk '{print $3}')"
fi

if [[ "${INSTALLED_GO}" != "${TARGET_GO}" ]]; then
  HOST_ARCH="$(dpkg --print-architecture)"
  case "${HOST_ARCH}" in
  amd64 | arm64) GO_ARCH="${HOST_ARCH}" ;;
  *)
    echo "::error::Unsupported host architecture '${HOST_ARCH}' for Go toolchain download."
    exit 1
    ;;
  esac

  GO_TARBALL="${TARGET_GO}.linux-${GO_ARCH}.tar.gz"
  GO_URL="https://go.dev/dl/${GO_TARBALL}"

  EXPECTED_SHA256="$(
    curl -fsSL "https://go.dev/dl/?mode=json&include=all" |
      perl -MJSON::PP -e '
          my $target = shift @ARGV;
          local $/;
          my $releases = decode_json(<STDIN>);
          for my $rel (@$releases) {
            for my $f (@{ $rel->{files} // [] }) {
              if (($f->{filename} // "") eq $target) {
                print $f->{sha256} // "";
                exit 0;
              }
            }
          }
          die "Checksum not found for $target\n";
        ' "${GO_TARBALL}"
  )"

  if [[ ! "${EXPECTED_SHA256}" =~ ^[0-9a-f]{64}$ ]]; then
    echo "::error::Invalid or missing SHA-256 checksum for ${GO_TARBALL}: '${EXPECTED_SHA256}'"
    exit 1
  fi

  curl -fsSL "${GO_URL}" -o "${TMP_DIR}/${GO_TARBALL}"
  printf '%s  %s\n' "${EXPECTED_SHA256}" "${TMP_DIR}/${GO_TARBALL}" | sha256sum --check -

  rm -rf "${GO_INSTALL_DIR}/go"
  tar -C "${GO_INSTALL_DIR}" -xzf "${TMP_DIR}/${GO_TARBALL}"
fi

# Allow go.mod's `go` / `toolchain` directive to fetch another version if needed
export GOTOOLCHAIN="${GOTOOLCHAIN:-auto}"
export CGO_ENABLED

BUILD_CMD=(go build)
if ((${#GO_BUILD_ARGS[@]} > 0)); then
  BUILD_CMD+=("${GO_BUILD_ARGS[@]}")
fi
if [[ -n "${GO_LDFLAGS}" ]]; then
  BUILD_CMD+=("-ldflags=${GO_LDFLAGS}")
fi
BUILD_CMD+=(-o "${TMP_DIR}/${BIN_NAME}" "${GO_MAIN_PKG}")

(
  cd upstream
  "${BUILD_CMD[@]}"
)

rm -rf "${DEB_SOURCE_DIR}"
install -Dm755 "${TMP_DIR}/${BIN_NAME}" \
  "${DEB_SOURCE_DIR}/usr/bin/${BIN_NAME}"

install -Dm644 "upstream/config.example.yaml" \
  "${DEB_SOURCE_DIR}/usr/share/doc/${DEB_PACKAGE_NAME}/examples/config.example.yaml"

# Package specific check for theme.example:
# the file exists on main, but not in the latest tag yet
if [[ -f "upstream/theme.example.yaml" ]]; then
  install -Dm644 "upstream/theme.example.yaml" \
    "${DEB_SOURCE_DIR}/usr/share/doc/${DEB_PACKAGE_NAME}/examples/theme.example.yaml"
fi

# Optional package assets (uncomment and adjust paths per repository):
# install -Dm644 "upstream/completions/${BIN_NAME}.bash" \
#   "${DEB_SOURCE_DIR}/usr/share/bash-completion/completions/${BIN_NAME}"

test -x "${DEB_SOURCE_DIR}/usr/bin/${BIN_NAME}"
