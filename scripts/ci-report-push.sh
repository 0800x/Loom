#!/usr/bin/env bash
# Commit CI report files back to the current non-main branch.
#
# Used by .github/workflows/design-check.yml. Logs and artifacts are not always
# readable outside GitHub, so the branch carries the textual reports. The commit
# message contains [skip ci], so this push never starts another workflow run.
set -euo pipefail
branch="${GITHUB_REF_NAME:?GITHUB_REF_NAME is required}"
if [[ "$branch" == "main" ]]; then
  echo "Refusing to write CI reports to main." >&2
  exit 1
fi
if [[ "$#" -eq 0 ]]; then
  echo "usage: ci-report-push.sh <path>..." >&2
  exit 2
fi
git config user.name 'github-actions[bot]'
git config user.email 'github-actions[bot]@users.noreply.github.com'
git status --short | head -40 >&2 || true
git add -A -- "$@"
if git diff --cached --quiet; then
  echo "No report changes to publish."
  exit 0
fi
git commit -q -m "ci: report run ${GITHUB_RUN_ID:-manual} [skip ci]"
for attempt in 1 2 3 4 5; do
  # --autostash: `flutter pub get` may leave tracked lock files modified.
  if git pull --rebase --autostash -q origin "$branch" && git push -q origin "HEAD:$branch"; then
    echo "Published CI report to $branch."
    exit 0
  fi
  echo "Push attempt $attempt failed; retrying." >&2
  sleep $((attempt * 3))
done
exit 1
