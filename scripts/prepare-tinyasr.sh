#!/bin/bash
# Optional local build. Fetch only the runtime sources and one language pack.
set -euo pipefail
revision=c2e03f26442ab2e4b9e14c3919a85eede2f86d84
root="$(cd "$(dirname "$0")/.." && pwd)"
build="$root/swift/.build/tinyasr"
source_dir="$build/$revision"
assets="$build/TinyASR"
mkdir -p "$source_dir" "$assets" "$build/include"
if [[ ! -f "$source_dir/.prepared" ]]; then
    git init -q "$source_dir"
    git -C "$source_dir" config remote.origin.url https://github.com/dkaraush/tinyasr.git
    git -C "$source_dir" config remote.origin.promisor true
    git -C "$source_dir" config remote.origin.partialclonefilter blob:none
    git -C "$source_dir" fetch --depth=1 --filter=blob:none origin "$revision"
    git -C "$source_dir" restore --source="$revision" --worktree -- \
        Cargo.toml LICENSE include src models/en-ru-uk.tzf.gz models/silero_vad.onnx.gz
    touch "$source_dir/.prepared"
fi
cd "$source_dir"
shasum -a 256 -c <<'SUMS'
5215d4e6c90b9c119f1267862d83833ba5b6ea9c28c5df4ebefe4265e26f2f53  models/en-ru-uk.tzf.gz
4f4fd094f7d05a852d037c5c190c91fd2c0b87047f4f788da63ad7322e7fbc13  models/silero_vad.onnx.gz
SUMS
export MACOSX_DEPLOYMENT_TARGET=14.0
cargo build --release --offline --features c-api
cp target/release/libtinyasr.a "$build/"
cp include/tinyasr.h "$build/include/"
echo 'module CTinyASR { header "tinyasr.h" export * }' > "$build/include/module.modulemap"
cp LICENSE "$assets/LICENSE-tinyasr"
if [[ ! -f "$assets/LICENSE-silero" ]]; then
    curl -fsSL --retry 2 https://raw.githubusercontent.com/snakers4/silero-vad/446da2ad95fc90d67a3b12e12ea3f5410b9b3ec4/LICENSE -o "$assets/LICENSE-silero.tmp"
    mv "$assets/LICENSE-silero.tmp" "$assets/LICENSE-silero"
fi
for name in en-ru-uk.tzf silero_vad.onnx; do
    gzip -dc "models/$name.gz" > "$assets/$name.tmp"
    mv "$assets/$name.tmp" "$assets/$name"
done
