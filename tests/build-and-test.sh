#!/usr/bin/env bash
set -euo pipefail

repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

topdir="$work/rpmbuild"
mkdir -p "$topdir"/{BUILD,BUILDROOT,RPMS,SOURCES,SPECS,SRPMS}
cp "$repo_root/SPECS/filesystem.spec" "$topdir/SPECS/filesystem.spec"

build_rpm() {
    local spec=$1
    rpmbuild -bb \
        --define "_topdir $topdir" \
        --define "PKG_RELEASE .mewl" \
        "$spec"
}

build_rpm "$topdir/SPECS/filesystem.spec"
rpm_v1=$(find "$topdir/RPMS" -type f -name 'filesystem-1-*.rpm' -print -quit)
[[ -n "$rpm_v1" ]] || { echo "Version 1 RPM was not produced" >&2; exit 1; }

# Build a second version from the identical spec to exercise RPM upgrade
# behaviour without changing the package's source tree or installed files.
sed 's/^Version:[[:space:]]*1$/Version:        1.1/' \
    "$topdir/SPECS/filesystem.spec" > "$topdir/SPECS/filesystem-upgrade.spec"
build_rpm "$topdir/SPECS/filesystem-upgrade.spec"
rpm_v2=$(find "$topdir/RPMS" -type f -name 'filesystem-1.1-*.rpm' -print -quit)
[[ -n "$rpm_v2" ]] || { echo "Version 1.1 RPM was not produced" >&2; exit 1; }

bash "$repo_root/tests/test-installed-rpm.sh" "$rpm_v1" "$rpm_v2"
