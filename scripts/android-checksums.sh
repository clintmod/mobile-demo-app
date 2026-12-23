#!/usr/bin/env bash
# Records the checksum of every Android library and build plugin. Gradle then refuses any
# file that doesn't match. Run it after changing a Gradle, Kotlin or Android version, and
# check the diff: only what you updated should change.
set -euo pipefail
cd "$(dirname "$0")/.."

file=android/gradle/verification-metadata.xml
rm -f "$file"

# Gradle skips files it already has cached details for, so start with an empty cache.
# That means downloading everything again, about 2 GB.
GRADLE_USER_HOME=$(mktemp -d)
export GRADLE_USER_HOME
trap 'rm -rf "${GRADLE_USER_HOME:?}"' EXIT

flutter build apk --config-only
(cd android && ./gradlew --no-daemon --write-verification-metadata sha256 :app:assembleDebug :app:bundleRelease)

# aapt2 is a different file on each OS, and Gradle only saw this one's. Add the others,
# so the same list works on a Mac and in CI.
version=$(sed -nE 's/.*name="aapt2" version="([^"]+)".*/\1/p' "$file")
[ -n "$version" ] || { echo "No aapt2 in $file" >&2; exit 1; }
for os in linux osx; do
  jar="aapt2-$version-$os.jar"
  grep -q "\"$jar\"" "$file" && continue
  sum=$(curl -fsSL "https://dl.google.com/dl/android/maven2/com/android/tools/build/aapt2/$version/$jar" | shasum -a 256 | cut -d' ' -f1)
  JAR=$jar SUM=$sum perl -0pi -e \
    's|(<component group="com.android.tools.build" name="aapt2"[^>]*>\n)|$1         <artifact name="$ENV{JAR}">\n            <sha256 value="$ENV{SUM}" origin="Downloaded from Google by scripts/android-checksums.sh"/>\n         </artifact>\n|' "$file"
done
echo "Recorded $(grep -c '<artifact ' "$file") files in $file"
