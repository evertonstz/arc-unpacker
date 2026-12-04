#!/usr/bin/env bash
# Builds the Windows release binaries on Linux (or macOS) into ./dist (or the folder given as $1),
# like build.ps1 does on Windows: arc-unpack.exe and arc-unpack-gui.exe with the helpers embedded,
# plus the helpers on their own. Run them with Wine (docs/LINUX.md).
#
# Needs: rustup with the x86_64-pc-windows-msvc and i686-pc-windows-msvc targets, cargo-xwin
# (cargo install --locked cargo-xwin; it downloads the MSVC CRT and Windows SDK on first use, under
# Microsoft's licence), clang, lld and llvm (clang-cl, lld-link, llvm-lib, llvm-rc).
# The x64 LZMA decoder takes the SDK's C loop here, not its MASM loop (build.rs).
set -euo pipefail
cd "$(dirname "$0")"
out=${1:-dist}
td=${CARGO_TARGET_DIR:-target}
x64=x86_64-pc-windows-msvc
x86=i686-pc-windows-msvc
# .cargo/config.toml links the C runtime statically; RUSTFLAGS would replace it.
unset RUSTFLAGS
rustup target add "$x64" "$x86" >/dev/null

# cargo-xwin fetches only the 64-bit SDK libraries unless told otherwise; the hosts are also 32-bit.
export XWIN_ARCH=${XWIN_ARCH:-x86,x86_64}
xbuild() { cargo xwin build --release "$@"; }

# 1. Helpers (32-bit hosts for 32-bit codec DLLs, 64-bit host for 64-bit ones).
xbuild --target "$x64" --bin cls-host
xbuild --target "$x86" --bin cls-host --bin unarc-host
embed=$PWD/$td/embed
mkdir -p "$embed"
cp "$td/$x64/release/cls-host.exe" "$embed/cls-host-x64.exe"
cp "$td/$x86/release/cls-host.exe" "$embed/cls-host-x86.exe"
cp "$td/$x86/release/unarc-host.exe" "$embed/unarc-host-x86.exe"

# The uninstaller and the stand-in for repack tools arc-unpack knows exactly (src/tools.rs).
xbuild --target "$x64" --bin arc-unpack-uninstall --bin arc-unpack-tool
cp "$td/$x64/release/arc-unpack-uninstall.exe" "$td/$x64/release/arc-unpack-tool.exe" "$embed/"

# The xtool timer plugin (its own crate, 64-bit).
(cd xtool-timer && cargo xwin build --release --target "$x64" --target-dir "../$td/xtool-timer")
cp "$td/xtool-timer/$x64/release/xtool_timer.dll" "$embed/zz-arc-unpack-timer.dll"

# 2. Main programs with the helpers embedded.
ARC_UNPACK_EMBED_DIR=$embed xbuild --target "$x64" --features embed-helpers --bin arc-unpack --bin arc-unpack-gui

mkdir -p "$out"
cp "$td/$x64/release/arc-unpack.exe" "$td/$x64/release/arc-unpack-gui.exe" "$embed"/*.exe "$embed"/*.dll "$out/"

# Nothing shipped may need the Visual C++ runtime (as build.ps1 checks).
for f in "$out"/*.exe "$out"/*.dll; do
    if grep -qai vcruntime140 "$f"; then echo "$f needs vcruntime140.dll (built without the static C runtime)" >&2; exit 1; fi
done
echo "Built into $out"
