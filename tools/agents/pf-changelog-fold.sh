#!/bin/bash
# Fold changelog.d/*.md fragments (not README.md) into CHANGELOG.md, newest first, then delete them.
# Run from a clean branch in its own small PR. Inserts after the first "---" line below the header.
cd "$(git rev-parse --show-toplevel)" || exit 1
frags=$(ls changelog.d/*.md 2>/dev/null | grep -v '/README.md$' | sort -r)
[ -n "$frags" ] || { echo "no fragments to fold"; exit 0; }
tmp=$(mktemp); : > "$tmp"
for f in $frags; do cat "$f" >> "$tmp"; printf '\n---\n\n' >> "$tmp"; done
awk -v ins="$tmp" 'BEGIN{done=0} {print} !done && /^---[[:space:]]*$/ {print ""; while ((getline l < ins) > 0) print l; done=1}' CHANGELOG.md > CHANGELOG.md.new && mv CHANGELOG.md.new CHANGELOG.md
rm -f "$tmp"; git rm -q $frags 2>/dev/null || rm -f $frags
echo "folded: $(echo "$frags" | wc -l | tr -d ' ') fragment(s)"
