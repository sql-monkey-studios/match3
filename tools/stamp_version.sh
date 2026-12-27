#!/usr/bin/env bash
# Writes the build number into RunData.VERSION_BUILD just before an export
# (.github/workflows/deploy-web.yml). Never commit the result (#435).
#   bash tools/stamp_version.sh <build number> [file, default scripts/RunData.gd]
set -euo pipefail

n=${1:-}
f=${2:-scripts/RunData.gd}
case $n in ''|*[!0-9]*) echo "usage: stamp_version.sh <build number> [file] (got '$n')" >&2; exit 2;; esac
line='^const VERSION_BUILD: String = "[^"]*"'
grep -q "$line" "$f" || { echo "no VERSION_BUILD line in $f" >&2; exit 1; }
sed -i.bak "s/$line/const VERSION_BUILD: String = \"$n\"/" "$f"   # -i.bak: GNU and BSD sed
rm -f "$f.bak"
grep -q "^const VERSION_BUILD: String = \"$n\"" "$f"
echo "VERSION_BUILD = $n"
