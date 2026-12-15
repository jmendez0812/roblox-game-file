#!/usr/bin/env bash
# Commits and pushes whatever is left when Claude Code finishes a response.
# Run by the Stop hook in .claude/settings.json. Turn it off with CLAUDE_AUTO_SYNC=0.
#
# It only adds commits to the current branch. It never force-pushes, merges or switches
# branches, and it never blocks Claude: a problem is shown as a message instead.
set -uo pipefail

export GIT_TERMINAL_PROMPT=0 GCM_INTERACTIVE=never
MAX_BYTES=$((50 * 1024 * 1024))

say() {
  local text=${1//\\/\\\\}
  text=${text//\"/\\\"}
  printf '{"systemMessage": "Auto-sync: %s"}\n' "${text//$'\n'/ }"
  exit 0
}

[ "${CLAUDE_AUTO_SYNC:-1}" = "0" ] && exit 0
# The folder Claude works in, which in a worktree session is the worktree.
root=$(git rev-parse --show-toplevel 2>/dev/null) || exit 0
cd "$root" || exit 0
git remote get-url origin >/dev/null 2>&1 || say "there is no origin remote, so nothing was pushed."

branch=$(git symbolic-ref --quiet --short HEAD) || say "no branch is checked out, so nothing was saved."
git_dir=$(git rev-parse --absolute-git-dir)
for state in MERGE_HEAD CHERRY_PICK_HEAD REVERT_HEAD rebase-merge rebase-apply; do
  [ -e "$git_dir/$state" ] && say "a merge or rebase is unfinished on $branch, so nothing was saved."
done

if [ -n "$(git status --porcelain)" ]; then
  # Everything is checked before anything is staged.
  while IFS= read -r -d '' file; do
    [ -f "$file" ] || continue
    case "${file##*/}" in
      .env|.env.*|*.pem|*.key|id_rsa*|id_ed25519*|credentials.json)
        say "$file may hold a secret, so nothing was committed." ;;
    esac
    [ "$(wc -c <"$file")" -gt "$MAX_BYTES" ] && say "$file is over 50 MB, so nothing was committed."
    if grep -qIE 'gh[pousr]_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{30,}|sk-ant-[A-Za-z0-9-]{20,}|AKIA[0-9A-Z]{16}|_\|WARNING:-DO-NOT-SHARE|-----BEGIN [A-Z ]*PRIVATE KEY' -- "$file"; then
      say "$file looks like it holds a secret, so nothing was committed."
    fi
  done < <(git ls-files -z --modified --others --exclude-standard; git diff --cached --name-only -z)

  git add -A || say "git add failed, so nothing was committed."
  if ! git diff --cached --quiet; then
    count=$(git diff --cached --name-only | wc -l | tr -d ' ')
    files=$(git diff --cached --name-only | head -20)
    git commit --quiet -m "auto-sync: $count file(s) on $(date '+%Y-%m-%d %H:%M')" -m "$files" >/dev/null 2>&1 \
      || say "the commit on $branch failed. Run git status."
  fi
fi

# Also pushes commits made earlier in the response.
if upstream=$(git rev-parse --verify --quiet "refs/remotes/origin/$branch"); then
  [ "$(git rev-list --count "$upstream..HEAD")" = "0" ] && exit 0
fi
if git push --quiet -u origin HEAD >/dev/null 2>&1; then
  say "pushed $branch at $(git rev-parse --short HEAD)."
fi
say "$branch is committed but could not be pushed. It may be behind GitHub: pull, then push again."
