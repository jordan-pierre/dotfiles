#!/usr/bin/env bash
# Checks whether the current branch matches its remote before a commit or push.
#
# Usage: check-remote-state.sh [repo-dir]
#
# Exit codes:
#   0  up to date, detached HEAD, no remote, not a git repo (nothing to check),
#      or no upstream and the remote has no branch of this name (first push creates it)
#   1  remote branch is ahead of local (behind > 0, ahead = 0)
#   2  diverged (behind > 0 and ahead > 0)
#   3  remote branch was deleted (upstream is set, branch is gone on remote)
#   4  no upstream set, and the remote already has a branch with this name
#   5  offline or fetch failed
#
# Fetches only the one branch. Never changes the working tree, branches, or remote.

set -u

dir="${1:-$PWD}"
cd "$dir" 2>/dev/null || {
	echo "check-remote-state: cannot open $dir"
	exit 5
}

git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0

branch=$(git symbolic-ref --quiet --short HEAD) || exit 0
remote=$(git config --get "branch.$branch.remote" || true)
remote=${remote:-origin}
git remote get-url "$remote" >/dev/null 2>&1 || exit 0

export GIT_TERMINAL_PROMPT=0

merge=$(git config --get "branch.$branch.merge" || true)

remote_line=$(git ls-remote --heads "$remote" "refs/heads/$branch" 2>/dev/null)
if [ $? -ne 0 ]; then
	echo "Cannot reach $remote to check $branch. Offline or auth failed."
	exit 5
fi

if [ -z "$remote_line" ]; then
	if [ -n "$merge" ]; then
		echo "Remote branch $remote/$branch was deleted. Local branch $branch still tracks it."
		exit 3
	fi
	exit 0
fi

if [ -z "$merge" ]; then
	echo "Branch $branch has no upstream, but $remote/$branch exists. Set the upstream first."
	exit 4
fi

if ! git fetch --quiet --no-tags "$remote" "refs/heads/$branch" 2>/dev/null; then
	echo "Fetch of $remote/$branch failed. Offline or auth failed."
	exit 5
fi

remote_sha=$(git rev-parse FETCH_HEAD)
behind=$(git rev-list --count "HEAD..$remote_sha")
ahead=$(git rev-list --count "$remote_sha..HEAD")

if [ "$behind" -gt 0 ] && [ "$ahead" -gt 0 ]; then
	echo "Branch $branch has diverged from $remote/$branch: $behind commit(s) on the remote, $ahead local commit(s) not on the remote."
	exit 2
fi

if [ "$behind" -gt 0 ]; then
	echo "Remote $remote/$branch is ahead by $behind commit(s). Pull or review them first."
	exit 1
fi

exit 0
