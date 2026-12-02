#!/bin/bash
# FERPECT: checks the application bundle of a build for an old macOS version.
# Based on the script of FX (author of BlueMSXFX) for his High Sierra builds.
# Usage: comprobar_minimo.sh <build folder> <macOS version>
# Fails when a Mach-O file in the bundle needs a newer system than the given
# version, links a library that is not part of the system, or still uses the
# libc++ of the system (it must be linked in).
set -u
DIR="$1"
WANT="$2"
APP=`find "$DIR" -type d -name 'openMSX.app' | head -1`
if [ -z "$APP" ]; then echo "no openMSX.app in $DIR"; exit 1; fi
echo "== $APP"
BAD=0
PLIST=`plutil -extract LSMinimumSystemVersion raw "$APP/Contents/Info.plist"`
echo "LSMinimumSystemVersion $PLIST"
plutil -extract CFBundleIdentifier raw "$APP/Contents/Info.plist"
[ "$PLIST" = "$WANT" ] || { echo "   WRONG: expected $WANT"; BAD=1; }
while read -r f; do
	file -b "$f" </dev/null | grep -q "Mach-O" || continue
	min=`otool -l "$f" </dev/null | awk '/LC_VERSION_MIN_MACOSX/{m=1} /LC_BUILD_VERSION/{b=1}
		m&&$1=="version"{print $2; exit} b&&$1=="minos"{print $2; exit}'`
	arch=`lipo -archs "$f" </dev/null`
	echo "minimum $min  [$arch]  ${f#$APP/}"
	[ "$min" = "$WANT" ] || { echo "   WRONG: expected $WANT"; BAD=1; }
	otool -L "$f" </dev/null | tail -n +2 > /tmp/libs_full.txt
	awk '{print $1}' /tmp/libs_full.txt > /tmp/libs.txt
	sed 's/^[[:space:]]*/     /' /tmp/libs_full.txt
	# frameworks that macOS 10.13 does not have: only allowed as weak
	if grep -E 'CoreHaptics|UniformTypeIdentifiers' /tmp/libs_full.txt | grep -v 'weak'; then
		echo "   WRONG: framework that an old system does not have, and not weak"; BAD=1
	fi
	if grep -v -E '^(/System/Library/|/usr/lib/|@rpath/|@executable_path/|@loader_path/)' /tmp/libs.txt; then
		echo "   WRONG: library outside the system"; BAD=1
	fi
	if grep -q 'libc++' /tmp/libs.txt; then
		echo "   WRONG: uses the libc++ of the system"; BAD=1
	fi
	echo "   symbols taken from the system: `nm -u "$f" </dev/null | wc -l`"
	nm -u "$f" </dev/null | sort > "$DIR/undefined.txt"
done < <(find "$APP" -type f)
cat "$DIR/undefined.txt"
exit $BAD
