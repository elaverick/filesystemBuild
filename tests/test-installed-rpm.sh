#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 2 ]]; then
    echo "Usage: $0 filesystem-1.rpm filesystem-2.rpm" >&2
    exit 2
fi

rpm_v1=$(realpath "$1")
rpm_v2=$(realpath "$2")
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
root="$work/target"
mkdir -p "$root"

fail() { echo "FAIL: $*" >&2; exit 1; }
pass() { echo "PASS: $*"; }

arch=$(rpm --eval '%{_arch}')
lib=$(rpm --eval '%{_lib}')
libdir=$(rpm --eval '%{_libdir}')
datadir=$(rpm --eval '%{_datadir}')
bindir=$(rpm --eval '%{_bindir}')
sbindir=$(rpm --eval '%{_sbindir}')
includedir=$(rpm --eval '%{_includedir}')
libexecdir=$(rpm --eval '%{_libexecdir}')
usrsrc=$(rpm --eval '%{_usrsrc}')

[[ "$arch" == x86_64 ]] || fail "CI expects x86_64, got $arch"
[[ "$lib" == lib64 && "$libdir" == /usr/lib64 ]] ||
    fail "RPM platform library macros unexpected: _lib=$lib _libdir=$libdir"
[[ -d "$(dirname "$rpm_v1")" ]] || fail "RPM path is invalid"
pass "RPM platform selects /usr/lib64 for x86_64"

rpm -qp "$rpm_v1" >/dev/null || fail "RPM cannot be queried"
runtime_requires=$(rpm -qp --requires "$rpm_v1" | grep -v '^rpmlib(' || true)
[[ -z "$runtime_requires" ]] || fail "Unexpected runtime dependencies: $runtime_requires"
pass "No external runtime dependencies"

# The package manifest must contain only directories and the intended links.
manifest="$work/manifest"
rpm -qpl "$rpm_v1" | sort > "$manifest"
while IFS= read -r path; do
    [[ "$path" == /* ]] || fail "Non-absolute manifest path: $path"
    case "$path" in
        /bin|/sbin|/lib|/lib64|/var/run|/var/lock) ;;
        *)
            [[ "$path" != *passwd* && "$path" != *group* ]] ||
                fail "Account database unexpectedly packaged: $path"
            ;;
    esac
done < "$manifest"
if rpm -qpl "$rpm_v1" | grep -E '^/(etc/(profile|inputrc|hosts|fstab|mtab|sysconfig|modprobe\.d)|mnt/(cdrom|hgfs)|run/media|var/log/(btmp|lastlog|wtmp))(/|$)' >/dev/null; then
    fail "Legacy configuration or hardware-specific path in manifest"
fi
pass "Manifest excludes account databases and legacy configuration"

rpm --root "$root" --dbpath /var/lib/rpm --initdb
rpm --root "$root" --nodeps --noscripts --notriggers -i "$rpm_v1"
pass "Clean-root installation"

check_dir() {
    local path=$1 mode=$2
    [[ -d "$root$path" && ! -L "$root$path" ]] || fail "Expected directory: $path"
    local actual
    actual=$(stat -c '%a' "$root$path")
    [[ "$actual" == "$mode" ]] || fail "$path mode $actual, expected $mode"
    [[ $(stat -c '%u:%g' "$root$path") == 0:0 ]] || fail "$path is not root:root"
}
check_link() {
    local path=$1 target=$2
    [[ -L "$root$path" ]] || fail "Expected symlink: $path"
    [[ $(readlink "$root$path") == "$target" ]] ||
        fail "$path target $(readlink "$root$path"), expected $target"
    [[ -e "$root$path" ]] || fail "Broken symlink: $path"
    [[ $(stat -c '%u:%g' "$root$path") == 0:0 ]] || fail "$path target is not root:root"
}

for path in /boot /dev /etc /etc/opt /home /media /mnt /opt /proc /run \
            /run/lock /srv /sys /usr /usr/bin /usr/include /usr/lib \
            "$libexecdir" "$sbindir" "$datadir" "$usrsrc" \
            /usr/local /usr/local/bin /usr/local/etc /usr/local/games \
            /usr/local/include /usr/local/lib /usr/local/man /usr/local/sbin \
            /usr/local/share /usr/local/src \
            "$datadir/doc" "$datadir/info" "$datadir/locale" "$datadir/man" \
            "$datadir/misc" "$datadir/terminfo" "$datadir/zoneinfo" \
            /var /var/cache /var/lib /var/local /var/log /var/opt /var/spool; do
    check_dir "$path" 755
done
for section in 1 2 3 4 5 6 7 8; do
    check_dir "$datadir/man/man$section" 755
done
check_dir /root 750
check_dir /tmp 1777
check_dir /var/tmp 1777

if [[ "$lib" == lib64 ]]; then
    check_dir /usr/lib64 755
    check_link /lib64 usr/lib64
fi
check_link /bin usr/bin
check_link /sbin usr/sbin
check_link /lib usr/lib
check_link /var/run ../run
check_link /var/lock ../run/lock
pass "Directory presence, ownership, modes and symlink targets"

# The runtime mount points must be empty except for the static /run/lock.
for path in /dev /proc /sys; do
    [[ -z "$(find "$root$path" -mindepth 1 -print -quit)" ]] ||
        fail "Runtime mount point is populated: $path"
done
run_entries=$(find "$root/run" -mindepth 1 -maxdepth 1 -printf '%f\n' | sort)
[[ "$run_entries" == lock ]] || fail "/run contains unexpected entries: $run_entries"
pass "Runtime mount points are empty"

# Resolve every packaged symlink and reject loops or dangling targets.
while IFS= read -r path; do
    [[ -L "$root$path" ]] || continue
    resolved=$(readlink -e "$root$path") || fail "Unresolvable symlink: $path"
    [[ -n "$resolved" ]] || fail "Empty symlink resolution: $path"
done < "$manifest"
if find -L "$root" -type l -print -quit 2>/dev/null | grep -q .; then
    fail "Circular or dangling symlink detected"
fi
pass "No circular or dangling symlinks"

# Check the RPM database owns every packaged path and that no unexpected
# regular files were installed by this directory-only package.
while IFS= read -r path; do
    rpm --root "$root" -qf "$path" >/dev/null 2>&1 ||
        fail "RPM database does not own $path"
    [[ -d "$root$path" || -L "$root$path" ]] ||
        fail "Unexpected non-directory payload: $path"
done < "$manifest"
pass "RPM ownership matches the installed manifest"

# Reinstall and then upgrade to a separately built higher package version.
rpm --root "$root" --nodeps --noscripts --notriggers -i --replacepkgs "$rpm_v1"
pass "Reinstallation"

rpm --root "$root" --nodeps --noscripts --notriggers -U "$rpm_v2"
installed=$(rpm --root "$root" -q --qf '%{VERSION}' filesystem)
[[ "$installed" == 1.1 ]] || fail "Upgrade resulted in version $installed"
for path in /bin /sbin /lib /var/run /var/lock; do
    [[ -L "$root$path" ]] || fail "Upgrade damaged symlink $path"
done
pass "Upgrade preserves hierarchy and symlinks"

echo "All filesystem RPM tests passed."
