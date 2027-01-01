#!/bin/bash
# Run only the command-line test. Pass a local audio file to transcribe it offline.
set -euo pipefail
if [[ $# -gt 0 && "$1" != /* ]]; then
    set -- "$PWD/$1" "${@:2}"
fi
cd "$(dirname "$0")/.."
build="$PWD/swift/.build/tinyasr"
bash scripts/prepare-tinyasr.sh
swift build --package-path swift -Xswiftc -I -Xswiftc "$build/include" -Xlinker "$build/libtinyasr.a"
if [[ $# -gt 0 ]]; then
    swift/.build/debug/Parakey --self-test tinyasr-file "$@"
else
    say -v Samantha -o "$build/test.aiff" \
        'The quick brown fox jumps over the lazy dog. Please set a reminder for tomorrow morning.'
    afconvert -f WAVE -d LEI16@16000 -c 1 "$build/test.aiff" "$build/test.wav"
    swift/.build/debug/Parakey --self-test tinyasr
fi
