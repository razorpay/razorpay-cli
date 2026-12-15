#!/usr/bin/env bash
set -euo pipefail

BINARY="razorpay"
INSTALL_DIR="$HOME/.local/bin"
BASE_URL="${RAZORPAY_CLI_BASE_URL:-https://razorpay.com/cli/latest}"

# Identity that signs the checksum manifest: the release workflow of this
# repository, run from a v* tag, authenticated through GitHub's OIDC issuer.
SIGNING_IDENTITY_REGEXP='^https://github\.com/razorpay/razorpay-cli/\.github/workflows/release\.yml@refs/tags/v[0-9]+\.[0-9]+\.[0-9]+$'
SIGNING_OIDC_ISSUER='https://token.actions.githubusercontent.com'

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
# Verify the checksum manifest signature (Sigstore) when cosign is available
# ---------------------------------------------------------------------------
if command -v cosign >/dev/null 2>&1; then
  echo "Verifying checksum manifest signature..."
  curl -fsSL "${BASE_URL}/${CHECKSUMS}.sigstore.json" -o "$TMP_DIR/$CHECKSUMS.sigstore.json" \
    || die "Signature bundle ${CHECKSUMS}.sigstore.json is not published for ${VERSION}. Refusing to install."
  cosign verify-blob \
    --bundle "$TMP_DIR/$CHECKSUMS.sigstore.json" \
    --certificate-identity-regexp "$SIGNING_IDENTITY_REGEXP" \
    --certificate-oidc-issuer "$SIGNING_OIDC_ISSUER" \
    "$TMP_DIR/$CHECKSUMS" >/dev/null \
    || die "Signature verification failed for ${CHECKSUMS}. Refusing to install."
else
  echo "NOTE: cosign not found; skipping signature verification of the checksum manifest."
  echo "      Install cosign (https://docs.sigstore.dev) to verify the release signature."
fi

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
