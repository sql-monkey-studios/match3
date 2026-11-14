#!/bin/bash
# Usage: pf-ship.sh <issue> "<title>" "<summary body>" [--refs]
#   --refs (last argument): the PR only partly fixes the ticket. The body says "Refs #N." instead of "Closes #N.", so the ticket stays open after merge.
#     On a re-run that cannot refresh an old "Closes" body, it aborts and turns the PR into a draft so nothing merges it.
# Merges main into the issue's worktree branch, opens the PR (or reuses the branch's open one on a re-run) with a Resource Usage section, waits for CI, merges, installs.
# Opens but does not merge a conflict-risk PR unless this account is the current triagemaster.
. "$(dirname "$0")/pf-env.sh" || exit 1
i=$1; t=$2; b=$3; R=$ROOT; W=$R/.claude/worktrees/$i/match3
kw=Closes; case ${4:-} in '') ;; --refs) kw=Refs;; *) echo "ABORT $i: unknown option '$4' (usage: pf-ship.sh <issue> \"<title>\" \"<summary body>\" [--refs])"; exit 1;; esac
# Agent worktrees (.claude/worktrees/agent-*) work too: fall back to the current checkout when its branch names the issue.
[ -d "$W" ] || { c=$(git rev-parse --show-toplevel 2>/dev/null) && git -C "$c" branch --show-current | grep -q "issue-$i-" && W=$c; }
cd "$W" || exit 1
git fetch -q
if ! git merge -q origin/main >/dev/null 2>&1; then
  u=$(git diff --name-only --diff-filter=U)
  # append-only docs: keep both sides. Anything else (scripts, scenes) needs a human merge.
  for cf in $u; do case $cf in CHANGELOG.md|FUTURE_IDEAS.md) sed -i.bak -e '/^<<<<<<< /d' -e '/^=======$/d' -e '/^>>>>>>> /d' "$cf"; rm -f "$cf.bak";; *) echo "CONFLICT $i: $cf needs a human merge"; exit 2;; esac; done
  GODOT=${GODOT_BIN:-godot}
  if "$GODOT" --headless --path . --quit 2>&1 | grep -qE "SCRIPT ERROR|Failed to load script"; then echo "CONFLICT $i: boot check failed after auto-resolve"; exit 2; fi
  git add -A && git commit -qm "merge: main into #$i" || exit 2
fi
bash "$PF_DIR/pf-msg-leakcheck.sh" "$W" || { echo "ABORT $i: channel topic would be pushed"; exit 1; }
git push -qu origin HEAD 2>&1 | grep -v remote; [ "${PIPESTATUS[0]}" -eq 0 ] || { echo "ABORT $i: git push failed"; exit 1; }
S=$(jq -r '.rate_limits' "$PF_STATE/usage-snapshot.json")
p5=$(echo "$S" | jq -r .five_hour.used_percentage); p7=$(echo "$S" | jq -r .seven_day.used_percentage)
r5=$(pf_epoch_fmt "$(echo "$S" | jq -r .five_hour.resets_at)" "+%a %b %-d, %-I:%M %p $TZ_LABEL")
r7=$(pf_epoch_fmt "$(echo "$S" | jq -r .seven_day.resets_at)" "+%a %b %-d, %-I:%M %p $TZ_LABEL")
rate=${PF_RATE:-unknown}; week=${PF_WEEK:-unknown}
body="$kw #$i.

$b

## Resource Usage
- *5-hour rate:* $rate
- *Weekly projection:* $week
- *5-hour window resets:* $r5 (${p5}% used)
- *Weekly window resets:* $r7 (${p7}% used)

🤖 Generated with [Claude Code](https://claude.com/claude-code)"
# Re-run after a CI fix: reuse the branch's open PR (refreshing its body) instead of failing on create (#1148). A closed PR does not count.
n=$(gh pr list --head "$(git branch --show-current)" --state open --json number -q '.[0].number' 2>/dev/null); case $n in ''|*[!0-9]*) n=;; esac
if [ -n "$n" ]; then echo "reusing PR $n"
# --refs must never merge a stale body: a PR first opened without --refs still says "Closes #N." (#1149)
if ! e=$(gh pr edit $n --body "$body" 2>&1); then
  if [ "$kw" = Refs ] && [ "$(gh pr view $n --json body -q .body 2>/dev/null | head -1)" != "Refs #$i." ]; then
    # stopping here is not enough: the pushed PR stays open, so make it a draft, which no merger (pf-automerge.sh, a peer's) can merge
    gh pr ready $n --undo >/dev/null 2>&1 && d="marked it draft; re-run with --refs to refresh it and mark it ready" || d="could NOT mark it draft: fix its body by hand or close it"
    echo "ABORT $i: could not refresh PR $n body to 'Refs #$i' (${e##*$'\n'}); its old body would close the ticket, so $d."; exit 1
  fi
  echo "WARN $i: could not refresh PR $n body (${e##*$'\n'})"
elif [ "$(gh pr view $n --json isDraft -q .isDraft 2>/dev/null)" = true ]; then
  gh pr ready $n >/dev/null 2>&1 && echo "PR $n was a draft (as an earlier --refs abort leaves it); body refreshed, marked ready"
fi
pr=$(gh pr view $n --json url -q .url 2>/dev/null); pr=${pr:-$n}
else pr=$(set -o pipefail; gh pr create --title "$t" --body "$body" | tail -1) || { echo "ABORT $i: gh pr create failed: $pr"; exit 1; }
n=${pr##*/}; case $n in ''|*[!0-9]*) echo "ABORT $i: no PR number in '$pr'"; exit 1;; esac; fi; echo "PR $pr"
# Version stamps the PR number at ship time (not at PR creation), so open PRs never conflict on this line.
if bash "$PF_DIR/pf-bump-version.sh" "$n" | grep -q -- '->'; then git add scripts/RunData.gd && git commit -qm "chore: version 0.$n" && { git push -q origin HEAD 2>&1 | grep -v remote; [ "${PIPESTATUS[0]}" -eq 0 ] || { echo "ABORT $i: version push failed"; exit 1; }; }; fi
[ "$kw" = Refs ] && echo "REFS: PR $n says 'Refs #$i'; ticket #$i stays open after merge (no close or transition step runs)."
if gh pr view $n --json labels -q '.labels[].name' | grep -qx conflict-risk && ! pf_is_triagemaster; then echo "CONFLICT-RISK PR $n opened; only the triagemaster ($(pf_triagemaster)) merges it. Not merging."; exit 0; fi
sleep 20; i=0; until s=$(gh pr checks $n 2>&1); ! echo "$s" | grep -qE "pending|no checks"; do i=$((i+1)); [ $i -gt 60 ] && { echo "CI TIMEOUT $n (conflict?)"; exit 1; }; sleep 30; done
if gh pr checks $n 2>&1 | grep -qE "[[:space:]]fail[[:space:]]"; then echo "CI FAILED $n"; gh pr checks $n | grep -E "[[:space:]]fail[[:space:]]"; exit 1; fi
echo "$s" | grep -v pass
if gh pr view $n --json labels -q '.labels[].name' | grep -qx review-blocked; then echo "REVIEW-BLOCKED $n: a confirmed reviewer finding must be fixed first. Not merging."; exit 1; fi
if ! gh pr view $n --json labels -q '.labels[].name' | grep -qx review-passed; then echo "AWAITING REVIEW $n: CI green; pf-automerge.sh merges it once the reviewer labels it review-passed."; exit 0; fi
gh pr merge $n --merge --delete-branch 2>&1 | tail -1; st=$(gh pr view $n --json state -q .state); echo "$n $st"; [ "$st" = MERGED ] || { echo "MERGE FAILED $n"; exit 1; }
cd $R && { git fetch -q origin && git merge -q --ff-only origin/main || echo "WARN: main checkout not fast-forwarded"; }; [ -n "${INSTALL_SCRIPT:-}" ] && [ -f "$INSTALL_SCRIPT" ] && bash "$INSTALL_SCRIPT" 2>&1 | tail -1; exit 0
