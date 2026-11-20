#!/bin/bash
# Fold changelog.d/*.md fragments (not README.md) into CHANGELOG.md, newest first, then delete them.
# Run from a clean branch in its own small PR. Inserts after the first "---" line below the header.
# Fragments are deleted only after the insert succeeded. Trailing blank lines and trailing "---" lines in a
# fragment are dropped and exactly one separator is added after each, so authors may include or omit the "---".
cd "$(git rev-parse --show-toplevel)" || exit 1
frags=$(ls changelog.d/*.md 2>/dev/null | grep -v '/README.md$' | sort -r)
[ -n "$frags" ] || { echo "no fragments to fold"; exit 0; }
grep -q '^---[[:space:]]*$' CHANGELOG.md || { echo "CHANGELOG.md has no '---' line to insert after; nothing changed" >&2; exit 1; }
tmp=$(mktemp); : > "$tmp"
while IFS= read -r f; do
  awk '{ l[NR] = $0 }
       END { n = NR
             while (n > 0 && (l[n] ~ /^[[:space:]]*$/ || l[n] ~ /^---[[:space:]]*$/)) n--
             for (i = 1; i <= n; i++) print l[i] }' "$f" >> "$tmp"
  printf '\n---\n\n' >> "$tmp"
done <<EOT
$frags
EOT
awk -v ins="$tmp" 'BEGIN { done = 0 }
                   { print }
                   !done && /^---[[:space:]]*$/ { print ""; while ((getline l < ins) > 0) print l; done = 1 }
                   END { exit !done }' CHANGELOG.md > CHANGELOG.md.new \
  && mv CHANGELOG.md.new CHANGELOG.md \
  || { rm -f CHANGELOG.md.new "$tmp"; echo "fold failed; fragments kept" >&2; exit 1; }
rm -f "$tmp"
echo "$frags" | while IFS= read -r f; do git rm -q "$f" 2>/dev/null || rm -f "$f"; done
echo "folded: $(echo "$frags" | wc -l | tr -d ' ') fragment(s)"
