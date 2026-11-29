#!/bin/sh
# Apply the Linux 7.3 API fixes to the open-app-filter source after
# `make package/feeds/packages/open-app-filter/prepare`.
set -e
TOP=$(cd "$(dirname "$0")/.." && pwd)
PATCH="$TOP/patches/open-app-filter-001-linux-7.3.patch"
BUILD=$(find "$TOP/build_dir" -maxdepth 3 -type d -name 'open-app-filter-*' | head -n1)
[ -n "$BUILD" ] || { echo "open-app-filter build dir not found; run make package/feeds/packages/open-app-filter/prepare first" >&2; exit 1; }
patch -p1 -d "$BUILD" < "$PATCH"
echo "patched: $BUILD"
