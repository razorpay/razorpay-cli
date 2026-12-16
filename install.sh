#!/usr/bin/env bash
set -euo pipefail

BINARY="razorpay"
INSTALL_DIR="$HOME/.local/bin"
BASE_URL="${RAZORPAY_CLI_BASE_URL:-https://razorpay.com/cli/latest}"

# Public half of the release signing key. The release workflow signs each
# checksum manifest with the matching private key (GitHub secret
# RELEASE_SIGNING_KEY); this installer refuses anything it cannot verify.
# The same key is committed as release-signing-key.pub.pem in
# github.com/razorpay/razorpay-cli so this copy can be checked against it.
# Rotating the key means updating both files and the secret together.
RELEASE_SIGNING_PUBLIC_KEY='-----BEGIN PUBLIC KEY-----
MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAE1BpFG59voMtnct8xI1Czup45Ypo5
1u6ADj1Wq81GUNgjUgGXP1RkVi1c0k5fNgHyggHD7iqcAb0wwDaJL5ymiw==
-----END PUBLIC KEY-----'

die() { echo "ERROR: $*" >&2; exit 1; }

# ---------------------------------------------------------------------------
# Detect OS and architecture
# ---------------------------------------------------------------------------
OS="$(uname -s)"
ARCH="$(uname -m)"

case "$OS" in
  Darwin) OS_NAME="mac-os"; CHECKSUM_OS="mac" ;;
  Linux)  OS_NAME="linux";  CHECKSUM_OS="linux" ;;
  *)      die "Unsupported OS: $OS" ;;
esac

case "$ARCH" in
  x86_64)        ARCH_NAME="x86_64" ;;
  arm64|aarch64) ARCH_NAME="arm64" ;;
  *)             die "Unsupported architecture: $ARCH" ;;
esac

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

# ---------------------------------------------------------------------------
# Download and verify
#
# The signed checksum manifest is the source of truth: the version and the
# expected hash both come from it, never from the mutable version marker.
# A release promotion rewrites latest/ one object at a time, so one retry
# covers the brief window where the archive and manifest can disagree.
# ---------------------------------------------------------------------------
command -v openssl >/dev/null 2>&1 || die "openssl is required to verify the release signature."
if command -v sha256sum >/dev/null 2>&1; then
  SHA256_CMD=(sha256sum)
elif command -v shasum >/dev/null 2>&1; then
  SHA256_CMD=(shasum -a 256)
else
  die "Neither sha256sum nor shasum is available; cannot verify the download."
fi

ARCHIVE="${BINARY}_${OS_NAME}_${ARCH_NAME}.tar.gz"
CHECKSUMS="${BINARY}-${CHECKSUM_OS}-checksums.txt"
printf '%s\n' "$RELEASE_SIGNING_PUBLIC_KEY" > "$TMP_DIR/release-signing-key.pub.pem"

# Returns 0 on success and 1 on any failure a retry might fix: the manifest,
# its signature and the archive are separate objects, so during a promotion
# they can briefly disagree. FAILURE records why, for the final error.
FAILURE=""
fetch_and_verify() {
  rm -f "$TMP_DIR/$CHECKSUMS" "$TMP_DIR/$CHECKSUMS.sig" "$TMP_DIR/$ARCHIVE"

  echo "Downloading checksum manifest..."
  curl -fsSL "${BASE_URL}/${CHECKSUMS}" -o "$TMP_DIR/$CHECKSUMS" \
    || { FAILURE="Could not download ${CHECKSUMS}."; return 1; }
  curl -fsSL "${BASE_URL}/${CHECKSUMS}.sig" -o "$TMP_DIR/$CHECKSUMS.sig" \
    || { FAILURE="Signature ${CHECKSUMS}.sig is not published."; return 1; }

  echo "Verifying checksum manifest signature..."
  openssl dgst -sha256 \
    -verify "$TMP_DIR/release-signing-key.pub.pem" \
    -signature "$TMP_DIR/$CHECKSUMS.sig" \
    "$TMP_DIR/$CHECKSUMS" >/dev/null 2>&1 \
    || { FAILURE="Signature verification failed for ${CHECKSUMS}."; return 1; }

  # Find this platform's entry; the file name carries the version.
  local entry
  entry="$(awk -v os="$OS_NAME" -v arch="$ARCH_NAME" \
    '$2 ~ ("^razorpay_[0-9]+\\.[0-9]+\\.[0-9]+_" os "_" arch "\\.tar\\.gz$") { print; exit }' \
    "$TMP_DIR/$CHECKSUMS")"
  [ -n "$entry" ] || die "No entry for ${OS_NAME}/${ARCH_NAME} in signed ${CHECKSUMS}."
  EXPECTED="${entry%% *}"
  VERSIONED_ARCHIVE="${entry##* }"
  VERSION="v${VERSIONED_ARCHIVE#razorpay_}"; VERSION="${VERSION%%_*}"
  [[ "$EXPECTED" =~ ^[0-9a-f]{64}$ ]] || die "Malformed checksum for ${VERSIONED_ARCHIVE} in ${CHECKSUMS}."

  echo "Downloading ${ARCHIVE} (${VERSION})..."
  curl -fsSL "${BASE_URL}/${ARCHIVE}" -o "$TMP_DIR/$ARCHIVE" \
    || { FAILURE="Could not download ${ARCHIVE}."; return 1; }

  echo "Verifying checksum..."
  ( cd "$TMP_DIR" && echo "${EXPECTED}  ${ARCHIVE}" | "${SHA256_CMD[@]}" -c --quiet - ) >/dev/null 2>&1 \
    || { FAILURE="Checksum mismatch for ${ARCHIVE}."; return 1; }
}

if ! fetch_and_verify; then
  echo "${FAILURE} A release may be in progress. Retrying in 10s..."
  sleep 10
  fetch_and_verify || die "${FAILURE} Refusing to install."
fi

# ---------------------------------------------------------------------------
# Extract and install
# ---------------------------------------------------------------------------
echo "Extracting..."
tar -xzf "$TMP_DIR/$ARCHIVE" -C "$TMP_DIR" "$BINARY"
[ -f "$TMP_DIR/$BINARY" ] || die "Archive did not contain the ${BINARY} binary"

mkdir -p "$INSTALL_DIR"
mv "$TMP_DIR/$BINARY" "$INSTALL_DIR/$BINARY"
chmod 755 "$INSTALL_DIR/$BINARY"

# ---------------------------------------------------------------------------
# Ensure ~/.local/bin is in PATH
# ---------------------------------------------------------------------------
if ! echo "$PATH" | tr ':' '\n' | grep -q "^$INSTALL_DIR$"; then
  SHELL_NAME="$(basename "$SHELL")"
  case "$SHELL_NAME" in
    zsh)  PROFILE="$HOME/.zshrc" ;;
    bash) PROFILE="$HOME/.bashrc" ;;
    *)    PROFILE="$HOME/.profile" ;;
  esac

  EXPORT_LINE="export PATH=\"\$HOME/.local/bin:\$PATH\""

  if ! grep -qF '.local/bin' "$PROFILE" 2>/dev/null; then
    echo "" >> "$PROFILE"
    echo "$EXPORT_LINE" >> "$PROFILE"
    echo "Added $INSTALL_DIR to PATH in $PROFILE"
  fi

  echo ""
  echo "NOTE: Run 'source $PROFILE' or open a new terminal for the PATH change to take effect."
fi

INSTALLED_VERSION=$("$INSTALL_DIR/$BINARY" --version 2>/dev/null || echo "unknown")
echo ""
echo "razorpay ${INSTALLED_VERSION} installed to $INSTALL_DIR/$BINARY"
echo "Run 'razorpay configure' to set up your API credentials."
