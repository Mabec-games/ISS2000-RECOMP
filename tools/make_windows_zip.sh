#!/bin/sh
# Package the Windows cross-build (build-win, ext/xwin toolchain) as a standalone zip: the exe plus every DLL it
# needs next to it, so it runs on a clean Windows 10/11 without installing anything. Linux counterpart of
# tools/make_windows_zip.ps1.
#   tools/make_windows_zip.sh [build dir, default build-win]
# Output: dist/Mabecs_ISS2000_Widescreen-Windows-x64.zip (folder Mabecs_ISS2000_Widescreen/ inside). At runtime
# the game keeps its data (stored ROM, Controller Pak, settings, log.txt) in Mabecs_ISS2000_Widescreen/data/.
set -eu
ROOT=$(cd "$(dirname "$0")/.." && pwd)
BUILD="$ROOT/${1:-build-win}"
NAME=Mabecs_ISS2000_Widescreen
STAGE="$ROOT/dist/$NAME"
OUT="$ROOT/dist/$NAME-Windows-x64.zip"
DLLS="SDL2.dll dxcompiler.dll dxil.dll msvcp140.dll msvcp140_atomic_wait.dll vcruntime140.dll vcruntime140_1.dll"

rm -rf "$STAGE"
mkdir -p "$STAGE/licenses"
cp "$BUILD/ISS2000Recompiled.exe" "$STAGE/"
for dll in $DLLS; do
    cp "$BUILD/$dll" "$STAGE/"
done
cp "$ROOT/LICENSE" "$STAGE/licenses/LICENSE.txt"
cp "$ROOT/assets/DejaVu-LICENSE.txt" "$STAGE/licenses/"
cp "$ROOT/ext/rt64/src/contrib/mupen64plus-win32-deps/SDL2-2.26.3/COPYING.txt" "$STAGE/licenses/SDL2-COPYING.txt"

# Every DLL imported by the exe or a shipped DLL must be shipped too, or be part of Windows itself.
SYSTEM='^(api-ms-win-.*|ext-ms-win-.*|kernel32|user32|gdi32|advapi32|shell32|ole32|oleaut32|imm32|setupapi|version|winmm|ws2_32|dxgi|d3d12|d3dcompiler_47|msvcrt|ucrtbase|ntdll|shcore|comctl32|dwmapi|uxtheme|hid|cfgmgr32)\.dll$'
missing=0
for f in "$STAGE"/*.exe "$STAGE"/*.dll; do
    for dep in $(llvm-readobj --coff-imports "$f" | awk '/^ *Name: .*\.dll$/{print tolower($2)}' | sort -u); do
        if echo "$dep" | grep -q -E "$SYSTEM"; then continue; fi
        if ! ls "$STAGE" | tr 'A-Z' 'a-z' | grep -q -x -F "$dep"; then
            echo "MISSING: $(basename "$f") needs $dep" >&2
            missing=1
        fi
    done
done
[ "$missing" = 0 ] || { echo "Not packaging: add the missing DLLs." >&2; exit 1; }

# The D3D12 shaders embedded in the exe must come from the same DXC as the shipped dxcompiler.dll (1.7.0.4147):
# RT64 links its shader libraries with shaders compiled at runtime, and a library stamped with another compiler
# version (a VERS part, written by DXC 1.8+ such as dxc-linux) makes that link fail -> abort right after Play
# on every D3D12 PC (v1.4-v1.6). ext/rt64's CMakeLists runs dxc.exe under Wine for this (patches/RT64-windows-cross-build.patch).
python3 -I - "$STAGE/ISS2000Recompiled.exe" <<'EOF' || { echo "Not packaging: DXIL shaders from the wrong DXC (see above)." >&2; exit 1; }
import struct, sys
data = open(sys.argv[1], "rb").read()
i = count = bad = 0
while (i := data.find(b"DXBC", i)) >= 0:
    major, minor, size, parts = struct.unpack_from("<HHII", data, i + 20)
    if (major, minor) != (1, 0) or not 32 < size < 20_000_000 or parts >= 64:
        i += 4
        continue
    offsets = struct.unpack_from("<%dI" % parts, data, i + 32)
    fourccs = [data[i + o:i + o + 4] for o in offsets]
    count += 1
    if b"VERS" in fourccs:
        bad += 1
    i += size
print(f"DXIL shaders in exe: {count}, stamped with another compiler version: {bad}")
sys.exit(1 if bad or count == 0 else 0)
EOF

# Build to a temporary name and rename over the old file, so a failed run keeps the previous zip.
rm -f "$OUT.new"
(cd "$ROOT/dist" && python3 -I -m zipfile -c "$OUT.new" "$NAME")
mv "$OUT.new" "$OUT"
ls -l "$OUT"
