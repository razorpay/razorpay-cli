#!/usr/bin/env bash
set -euo pipefail

BINARY="razorpay"
INSTALL_DIR="$HOME/.local/bin"
BASE_URL="${RAZORPAY_CLI_BASE_URL:-https://razorpay.com/cli/latest}"

# Public half of the release signing key. The release workflow signs each
# checksum manifest with the matching private key (GitHub secret
# RELEASE_SIGNING_KEY); this installer refuses anything it cannot verify.
# Rotating the key means updating this block and the secret together.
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
# Resolve the published version (strict semver only)
# ---------------------------------------------------------------------------
VERSION="$(curl -fsSL "${BASE_URL}/version" | tr -d '[:space:]')"
VERSION_NUM="${VERSION#v}"
[[ "$VERSION_NUM" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "Published version '${VERSION}' is not a valid release version"

# ---------------------------------------------------------------------------
# Download archive and checksum manifest
# ---------------------------------------------------------------------------
ARCHIVE="${BINARY}_${OS_NAME}_${ARCH_NAME}.tar.gz"
VERSIONED_ARCHIVE="${BINARY}_${VERSION_NUM}_${OS_NAME}_${ARCH_NAME}.tar.gz"
CHECKSUMS="${BINARY}-${CHECKSUM_OS}-checksums.txt"

echo "Downloading ${ARCHIVE} (${VERSION})..."
curl -fsSL "${BASE_URL}/${ARCHIVE}"   -o "$TMP_DIR/$ARCHIVE"
curl -fsSL "${BASE_URL}/${CHECKSUMS}" -o "$TMP_DIR/$CHECKSUMS"

# ---------------------------------------------------------------------------
# Verify the checksum manifest signature before trusting anything in it
# ---------------------------------------------------------------------------
command -v openssl >/dev/null 2>&1 || die "openssl is required to verify the release signature."

echo "Verifying checksum manifest signature..."
curl -fsSL "${BASE_URL}/${CHECKSUMS}.sig" -o "$TMP_DIR/$CHECKSUMS.sig" \
  || die "Signature ${CHECKSUMS}.sig is not published for ${VERSION}. Refusing to install."
printf '%s\n' "$RELEASE_SIGNING_PUBLIC_KEY" > "$TMP_DIR/release-signing-key.pub.pem"
openssl dgst -sha256 \
  -verify "$TMP_DIR/release-signing-key.pub.pem" \
  -signature "$TMP_DIR/$CHECKSUMS.sig" \
  "$TMP_DIR/$CHECKSUMS" >/dev/null 2>&1 \
  || die "Signature verification failed for ${CHECKSUMS}. Refusing to install."

# ---------------------------------------------------------------------------
# Verify the archive checksum before touching its contents
# ---------------------------------------------------------------------------
echo "Verifying checksum..."
EXPECTED="$(awk -v f="$VERSIONED_ARCHIVE" '$2 == f { print $1 }' "$TMP_DIR/$CHECKSUMS")"
[[ "$EXPECTED" =~ ^[0-9a-f]{64}$ ]] || die "No checksum for ${VERSIONED_ARCHIVE} in ${CHECKSUMS}"

if command -v sha256sum >/dev/null 2>&1; then
  SHA256_CMD=(sha256sum)
elif command -v shasum >/dev/null 2>&1; then
  SHA256_CMD=(shasum -a 256)
else
  die "Neither sha256sum nor shasum is available; cannot verify the download."
fi
( cd "$TMP_DIR" && echo "${EXPECTED}  ${ARCHIVE}" | "${SHA256_CMD[@]}" -c --quiet - ) \
  || die "Checksum mismatch for ${ARCHIVE}. Refusing to install."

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
