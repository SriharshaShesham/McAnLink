#!/bin/zsh
# Builds the direct Android APK and the Mac app and publishes them to the
# McAnLink repo that both in-app updaters check.
#   mac/Scripts/publish.sh nightly              # pre-release "nightly-<build>"
#   mac/Scripts/publish.sh stable notes.md      # release "vX.Y.Z" with these notes
# Commit first: the build number is 1000 + the commit count.
set -euo pipefail
cd "$(dirname "$0")/../.."
channel="${1:?nightly or stable}"
notes_file="${2:-}"
repo="SriharshaShesham/McAnLink"
[[ -z "$(git status --porcelain)" ]] || { echo "Commit your changes first"; exit 1; }

version=$(sed -n 's/^val mcanlinkVersion = "\(.*\)"/\1/p' android/app/build.gradle.kts)
build=$((1000 + $(git rev-list --count HEAD)))
export MCANLINK_CHANNEL="$channel"
(cd android && ./gradlew -q :app:assembleDirectDebug)
(cd mac && Scripts/bundle.sh release >/dev/null)

out=$(mktemp -d)
if [[ "$channel" == nightly ]]; then label="$version-nightly.$build"; else label="$version"; fi
cp android/app/build/outputs/apk/direct/debug/app-direct-debug.apk "$out/McAnLink-$label-android-direct.apk"
ditto -c -k --keepParent mac/McAnLink.app "$out/McAnLink-$label-macOS.zip"
# The zip is what ships; drop the local build so it can't be opened by mistake
# in place of the installed app (they share a bundle id).
pkill -f "$PWD/mac/McAnLink.app/Contents/MacOS/McAnLink" 2>/dev/null || true
rm -rf mac/McAnLink.app
(cd "$out" && shasum -a 256 McAnLink-* > SHA256SUMS.txt)

if [[ "$channel" == nightly ]]; then
  {
    echo "Nightly build of what's on main. Turn on Nightly builds in Settings to get these."
    echo
    git log -5 --format='- %s'
    echo
    echo "Build: $build"
  } > "$out/notes.md"
  gh release create "nightly-$build" --repo "$repo" --prerelease --title "McAnLink $label" \
    --notes-file "$out/notes.md" "$out"/McAnLink-* "$out/SHA256SUMS.txt"
else
  [[ -n "$notes_file" ]] || { echo "Stable releases need a notes file"; exit 1; }
  { cat "$notes_file"; echo; echo "Build: $build"; } > "$out/notes.md"
  gh release create "v$version" --repo "$repo" --title "McAnLink $version" \
    --notes-file "$out/notes.md" "$out"/McAnLink-* "$out/SHA256SUMS.txt"

  # Point the Homebrew cask (SriharshaShesham/tap/mcanlink) at this release.
  sha=$(shasum -a 256 "$out/McAnLink-$label-macOS.zip" | cut -d' ' -f1)
  tap="$out/tap"
  gh repo clone SriharshaShesham/homebrew-tap "$tap" -- -q
  sed -i '' -e "s/^  version \".*\"/  version \"$version\"/" -e "s/^  sha256 \".*\"/  sha256 \"$sha\"/" "$tap/Casks/mcanlink.rb"
  git -C "$tap" commit -q -am "mcanlink $version" && git -C "$tap" push -q
  echo "Updated the Homebrew cask to $version"
fi
echo "Published $label (build $build) to $repo"
