#!/bin/bash
#
# XiYuan Mailbox Alpha Release Script
#
# Usage: ./scripts/release.sh [alpha|beta|rc]
#

set -e

VERSION=$(cat VERSION)
RELEASE_TYPE=${1:-alpha}
RELEASE_DIR="/tmp/xiyuan-release"
PACKAGE_NAME="xiyuan-mailbox-${VERSION}"

echo "========================================="
echo "  XiYuan Mailbox Release Script"
echo "========================================="
echo ""
echo "  Version: ${VERSION}"
echo "  Type:    ${RELEASE_TYPE}"
echo ""

# Create release directory
echo "[1/5] Creating release directory..."
rm -rf "${RELEASE_DIR}"
mkdir -p "${RELEASE_DIR}"

# Copy files
echo "[2/5] Copying files..."
cp -r . "${RELEASE_DIR}/"

# Clean build artifacts
echo "[3/5] Cleaning build artifacts..."
cd "${RELEASE_DIR}"
rm -rf ext/build
rm -rf lua-5.5.0
rm -f *.log
find . -name "*.o" -delete
find . -name "*.so" -delete
find . -name "*.bak" -delete
find . -name "*~" -delete

# Build C extensions
echo "[4/5] Building C extensions..."
if [ -f "build/Makefile" ]; then
    make -f build/Makefile build || echo "  (Build warnings expected)"
fi

# Create tarball
echo "[5/5] Creating release package..."
cd /tmp
rm -f "${PACKAGE_NAME}.tar.gz"
tar -czvf "${PACKAGE_NAME}.tar.gz" xiyuan-release/

echo ""
echo "========================================="
echo "  Release Complete!"
echo "========================================="
echo ""
echo "  Package: /tmp/${PACKAGE_NAME}.tar.gz"
echo "  Size:   $(du -h ${PACKAGE_NAME}.tar.gz | cut -f1)"
echo ""
echo "  SHA256: $(sha256sum ${PACKAGE_NAME}.tar.gz | cut -d' ' -f1)"
echo ""
echo "  Contents:"
tar -tzvf "${PACKAGE_NAME}.tar.gz" | head -20
echo "  ... (total $(tar -tzvf ${PACKAGE_NAME}.tar.gz | wc -l) files)"
echo ""
