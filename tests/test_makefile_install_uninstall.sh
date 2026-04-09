#!/usr/bin/env bash
#
# Regression test for the carwhisperer Makefile install/uninstall bug.
#
# Bug (fixed in e491cb0): The install target copied cw_pin.pl to /usr/bin/,
# but the uninstall target tried to remove cw_pin.sh instead of cw_pin.pl.
# This meant uninstall would attempt to delete a non-existent file and leave
# the actually installed cw_pin.pl behind.
#
# This test parses the Makefile and verifies that every file the install
# target copies into /usr/bin/ is the same file the uninstall target removes
# from /usr/bin/, and vice versa.

set -euo pipefail

MAKEFILE="$(dirname "$0")/../tools/carwhisperer-0.2/Makefile"

if [ ! -f "$MAKEFILE" ]; then
    echo "FAIL: Makefile not found at $MAKEFILE"
    exit 1
fi

errors=0

# ---------------------------------------------------------------------------
# Test 1: Every file installed to /usr/bin/ must also be uninstalled
# ---------------------------------------------------------------------------
echo "Test 1: Files copied to /usr/bin/ in install are removed in uninstall"

# Extract basenames installed via "cp <something> /usr/bin/" in the install target
install_files=$(
    sed -n '/^install:/,/^[a-z]/{/^install:/d;/^[a-z]/d;p}' "$MAKEFILE" \
    | grep -oP 'cp\s+\K\S+(?=\s+/usr/bin/)' \
    | sort
)

# Extract basenames removed via "rm /usr/bin/<something>" in the uninstall target
uninstall_files=$(
    sed -n '/^uninstall:/,/^[a-z]/{/^uninstall:/d;/^[a-z]/d;p}' "$MAKEFILE" \
    | grep -oP 'rm\s+/usr/bin/\K\S+' \
    | sort
)

for f in $install_files; do
    if ! echo "$uninstall_files" | grep -qxF "$f"; then
        echo "  FAIL: '$f' is installed to /usr/bin/ but not removed in uninstall"
        errors=$((errors + 1))
    fi
done

# ---------------------------------------------------------------------------
# Test 2: Every file removed in uninstall must also be installed
# ---------------------------------------------------------------------------
echo "Test 2: Files removed from /usr/bin/ in uninstall are installed in install"

for f in $uninstall_files; do
    if ! echo "$install_files" | grep -qxF "$f"; then
        echo "  FAIL: '$f' is removed in uninstall but never installed"
        errors=$((errors + 1))
    fi
done

# ---------------------------------------------------------------------------
# Test 3: Explicit check — cw_pin.pl must appear in both targets,
#          and cw_pin.sh must NOT appear in either target.
#          This directly guards against the original bug.
# ---------------------------------------------------------------------------
echo "Test 3: cw_pin.pl (not cw_pin.sh) is used consistently"

if ! grep -q 'cw_pin\.pl' "$MAKEFILE"; then
    echo "  FAIL: cw_pin.pl not found anywhere in Makefile"
    errors=$((errors + 1))
fi

if grep -q 'cw_pin\.sh' "$MAKEFILE"; then
    echo "  FAIL: cw_pin.sh still referenced in Makefile (the old bug)"
    errors=$((errors + 1))
fi

# ---------------------------------------------------------------------------
# Summary
# ---------------------------------------------------------------------------
echo ""
if [ "$errors" -eq 0 ]; then
    echo "ALL TESTS PASSED"
    exit 0
else
    echo "FAILED: $errors error(s) found"
    exit 1
fi
