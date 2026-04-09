#!/usr/bin/env bash
#
# Regression test for the carwhisperer uninstall target.
#
# Background (commit e491cb0):
#   The uninstall section of tools/carwhisperer-0.2/Makefile previously
#   attempted to remove "cw_pin.sh", but the file installed by the install
#   target is "cw_pin.pl".  The typo was fixed so that uninstall now
#   correctly removes "cw_pin.pl".
#
# This test ensures the bug does not resurface by:
#   1. Verifying the uninstall target references cw_pin.pl (not cw_pin.sh).
#   2. Running `make uninstall` in a temporary prefix and confirming
#      cw_pin.pl is actually deleted.

set -euo pipefail

MAKEFILE="$(cd "$(dirname "$0")/../tools/carwhisperer-0.2" && pwd)/Makefile"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); echo "PASS: $1"; }
fail() { FAIL=$((FAIL + 1)); echo "FAIL: $1"; }

# ---------- Static analysis of the Makefile ----------

echo "=== Static checks ==="

# 1. The uninstall target must reference cw_pin.pl
if sed -n '/^uninstall:/,/^[^ \t]/p' "$MAKEFILE" | grep -q 'cw_pin\.pl'; then
    pass "uninstall target references cw_pin.pl"
else
    fail "uninstall target does NOT reference cw_pin.pl"
fi

# 2. The uninstall target must NOT reference the old typo cw_pin.sh
if sed -n '/^uninstall:/,/^[^ \t]/p' "$MAKEFILE" | grep -q 'cw_pin\.sh'; then
    fail "uninstall target still references the old typo cw_pin.sh"
else
    pass "uninstall target does not reference the old typo cw_pin.sh"
fi

# 3. The install and uninstall targets should agree on the filename
INSTALL_FILE=$(sed -n '/^install:/,/^[^ \t]/p' "$MAKEFILE" | grep -o 'cw_pin\.[a-z]*' | head -1)
UNINSTALL_FILE=$(sed -n '/^uninstall:/,/^[^ \t]/p' "$MAKEFILE" | grep -o 'cw_pin\.[a-z]*' | head -1)

if [ "$INSTALL_FILE" = "$UNINSTALL_FILE" ]; then
    pass "install ($INSTALL_FILE) and uninstall ($UNINSTALL_FILE) reference the same file"
else
    fail "install ($INSTALL_FILE) and uninstall ($UNINSTALL_FILE) reference DIFFERENT files"
fi

# ---------- Functional test using a temp prefix ----------

echo ""
echo "=== Functional uninstall test ==="

TMPDIR=$(mktemp -d)
trap 'rm -rf "$TMPDIR"' EXIT

# Set up a fake /usr/bin inside our temp directory
FAKE_BIN="$TMPDIR/usr/bin"
mkdir -p "$FAKE_BIN"

# Simulate the installed state: place cw_pin.pl (and other expected files)
touch "$FAKE_BIN/carwhisperer"
touch "$FAKE_BIN/cw_pin.pl"
touch "$FAKE_BIN/cw_scanner"

# Also set up the hcid.conf swap that uninstall expects
FAKE_ETC="$TMPDIR/etc/bluetooth"
mkdir -p "$FAKE_ETC"
touch "$FAKE_ETC/hcid.conf.old"
touch "$FAKE_ETC/hcid.conf"

# Rewrite the Makefile paths to use our temp prefix and run uninstall
sed \
    -e "s|/usr/bin|$FAKE_BIN|g" \
    -e "s|/etc/bluetooth|$FAKE_ETC|g" \
    "$MAKEFILE" > "$TMPDIR/Makefile"

make -f "$TMPDIR/Makefile" uninstall

# 4. cw_pin.pl must have been removed
if [ ! -f "$FAKE_BIN/cw_pin.pl" ]; then
    pass "cw_pin.pl was removed by make uninstall"
else
    fail "cw_pin.pl was NOT removed by make uninstall"
fi

# 5. Ensure no stale cw_pin.sh was left behind (it should never exist)
if [ ! -f "$FAKE_BIN/cw_pin.sh" ]; then
    pass "no stale cw_pin.sh present after uninstall"
else
    fail "stale cw_pin.sh found after uninstall"
fi

# ---------- Summary ----------

echo ""
echo "=== Results: $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ] || exit 1
