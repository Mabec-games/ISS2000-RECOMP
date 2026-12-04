#!/bin/sh
# Download the x64 Visual C++ runtime DLLs that the Windows zip ships next to the exe (app-local deployment),
# from Microsoft's Visual Studio package "Microsoft.VC.14.44.17.14.CRT.Redist.X64.base" (same 14.44 toolset as
# ext/xwin, so the runtime is never older than the headers the exe was built with). Output: ext/vcredist/x64/.
#   tools/fetch_vcredist.sh
# The URL and SHA-256 come from the VS 17 package manifest (ext/xwin/cache/dl/*.vsman). For a newer toolset,
# take the matching "Microsoft.VC.<ver>.CRT.Redist.X64.base" entry from that manifest.
set -eu
ROOT=$(cd "$(dirname "$0")/.." && pwd)
OUT="$ROOT/ext/vcredist"
URL="https://download.visualstudio.microsoft.com/download/pr/45d3b8dd-bced-4b37-9974-142f748d710c/4aaf54db0bfc9435f7c3660e1a00237a4b556042bfeea64bde44c2e0194e6ee5/Microsoft.VC.14.44.17.14.CRT.Redist.X64.base.vsix"
SHA256="4aaf54db0bfc9435f7c3660e1a00237a4b556042bfeea64bde44c2e0194e6ee5"
CRT_DIR="Contents/VC/Redist/MSVC/14.44.35112/x64/Microsoft.VC143.CRT"
DLLS="msvcp140.dll msvcp140_atomic_wait.dll vcruntime140.dll vcruntime140_1.dll"

mkdir -p "$OUT/dl" "$OUT/x64"
VSIX="$OUT/dl/crt_redist_x64.vsix"
if [ ! -f "$VSIX" ] || ! echo "$SHA256  $VSIX" | sha256sum -c --status; then
    curl -sSfL -o "$VSIX.part" "$URL"
    mv "$VSIX.part" "$VSIX"
fi
echo "$SHA256  $VSIX" | sha256sum -c
for dll in $DLLS; do
    unzip -o -j -q "$VSIX" "$CRT_DIR/$dll" -d "$OUT/x64"
done
ls -l "$OUT/x64"
