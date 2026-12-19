#!/usr/bin/env bash
# Commit CI report files back to the current non-main branch.
#
# Used by .github/workflows/design-check.yml. Logs and artifacts are not always
# readable outside GitHub, so the branch carries the textual reports. The commit
# message contains [skip ci], so this push never starts another workflow run.
# If the push fails, the git error is posted as a commit comment (needs GH_TOKEN).
set -uo pipefail
branch="${GITHUB_REF_NAME:?GITHUB_REF_NAME is required}"
if [[ "$branch" == "main" ]]; then
  echo "Refusing to write CI reports to main." >&2
  exit 1
fi
if [[ "$#" -eq 0 ]]; then
  echo "usage: ci-report-push.sh <path>..." >&2
  exit 2
fi
log="${RUNNER_TEMP:-/tmp}/ci-report-push.log"
: > "$log"
fail() {
  echo "$1" >&2
  if [[ -n "${GH_TOKEN:-}" && -n "${GITHUB_SHA:-}" ]]; then
    {
      echo "CI report publish failed for run ${GITHUB_RUN_ID:-manual} ($GITHUB_SHA):"
      echo '```'
      tail -c 3000 "$log"
      echo '```'
    } > "$log.comment"
    gh api --method POST "repos/${GITHUB_REPOSITORY}/commits/${GITHUB_SHA}/comments" \
      -f body="$(cat "$log.comment")" >/dev/null 2>&1 || true
  fi
  exit 1
}
git config user.name 'github-actions[bot]'
git config user.email 'github-actions[bot]@users.noreply.github.com'
# Skip paths that were not produced (e.g. captures when rendering failed).
paths=()
for p in "$@"; do
  if [[ -e "$p" ]]; then paths+=("$p"); else echo "skip missing $p" >>"$log"; fi
done
if [[ "${#paths[@]}" -eq 0 ]]; then
  echo "No report paths exist; nothing to publish."
  exit 0
fi
git add -A -- "${paths[@]}" >>"$log" 2>&1 || fail "git add failed"
if git diff --cached --quiet; then
  echo "No report changes to publish."
  exit 0
fi
git commit -q -m "ci: report run ${GITHUB_RUN_ID:-manual} [skip ci]" >>"$log" 2>&1 || fail "git commit failed"
for attempt in 1 2 3 4 5; do
  # --autostash: `flutter pub get` may leave tracked lock files modified.
  if git pull --rebase --autostash -q origin "$branch" >>"$log" 2>&1 \
     && git push -q origin "HEAD:$branch" >>"$log" 2>&1; then
    echo "Published CI report to $branch."
    exit 0
  fi
  echo "Push attempt $attempt failed; retrying." >>"$log"
  sleep $((attempt * 3))
done
fail "git push to $branch failed after retries"
