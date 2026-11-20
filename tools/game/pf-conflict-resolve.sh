#!/bin/bash
# Match3's merge-conflict fixer, run by the hive's hive-ship.sh (hive.conf CONFLICT_RESOLVER_CMD) inside the ticket
# worktree when merging main in conflicts. CHANGELOG.md and FUTURE_IDEAS.md are append-only: keep both sides and stage
# them. Anything else stays unmerged and hive-ship.sh stops for a human or agent merge. Carried over from the old pf-ship.sh.
for f in $(git diff --name-only --diff-filter=U); do
  case $f in
    CHANGELOG.md|FUTURE_IDEAS.md)
      sed -i.bak -e '/^<<<<<<< /d' -e '/^=======$/d' -e '/^>>>>>>> /d' "$f" && rm -f "$f.bak" && git add -- "$f";;
  esac
done
exit 0
