#!/bin/zsh
# Runs the Swift Testing suite. With Command Line Tools only (no Xcode),
# SwiftPM neither finds Testing.framework nor launches its runner unless the
# framework and runtime paths are passed on the command line, so add them.
# Extra arguments pass through, e.g.: Scripts/test.sh --filter sharedVector
set -euo pipefail
cd "$(dirname "$0")/.."

clt=/Library/Developer/CommandLineTools/Library/Developer
if [[ -d "$clt/Frameworks/Testing.framework" && "$(xcode-select -p)" == /Library/Developer/CommandLineTools* ]]; then
  exec swift test \
    -Xswiftc -F -Xswiftc "$clt/Frameworks" \
    -Xlinker -F -Xlinker "$clt/Frameworks" \
    -Xlinker -rpath -Xlinker "$clt/Frameworks" \
    -Xlinker -rpath -Xlinker "$clt/usr/lib" \
    "$@"
fi
exec swift test "$@"
