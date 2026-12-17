#!/usr/bin/env bash
# Sends a commit's app code, iOS files and workflow to the public build repo, as a commit without this repo's history.
# Only these paths leave this machine: app/ (without app/local and the lab's own workflows), ios/*.sh, .github/workflows/ios.yml.
#   bash ios/publish.sh [commit] [branch]
set -euo pipefail
commit=$(git rev-parse "${1:-HEAD}"); branch=${2:-main}
url=https://github.com/kalharbi11/wirescape-ios.git
who='200653389+kalharbi11@users.noreply.github.com'
export GIT_INDEX_FILE; GIT_INDEX_FILE=$(git rev-parse --absolute-git-dir)/publish-index
trap 'rm -f "$GIT_INDEX_FILE"' EXIT
git read-tree "$commit"
git ls-files | grep -vE '^(app/|ios/[^/]+\.sh$|\.github/workflows/ios\.yml$)|^$' | git update-index --force-remove --stdin
git rm -r -q --cached --ignore-unmatch app/local app/.github app/.claude
tree=$(git write-tree)
git ls-files | cut -d/ -f1 | sort | uniq -c
parent=$(git ls-remote "$url" "refs/heads/$branch" | cut -f1)
if [ -n "$parent" ]; then git fetch -q "$url" "$branch"; fi
new=$(GIT_AUTHOR_NAME='Khalid Alharbi' GIT_AUTHOR_EMAIL=$who GIT_COMMITTER_NAME='Khalid Alharbi' GIT_COMMITTER_EMAIL=$who \
  git commit-tree "$tree" ${parent:+-p "$parent"} -m "$(git log -1 --format=%s "$commit") (workshop $(git rev-parse --short "$commit"))")
if [ "${DRY_RUN:-}" ]; then echo "would push $new"; exit 0; fi
git push -q "$url" "$new:refs/heads/$branch"
echo "pushed $new to $branch"
