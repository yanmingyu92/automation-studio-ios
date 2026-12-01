#!/bin/bash
# Record one merge-gate result as a commit status on HEAD or the given commit.
# Contexts: local-ci (build checks), review (code reviewer), qa (real-flow QA).
# A status describes one exact commit, so a new push needs new results.
set -euo pipefail

if [[ $# -lt 3 ]]; then
    echo "Usage: Release/set_status.sh <local-ci|review|qa> <success|failure|pending> <description> [commit]" >&2
    exit 64
fi
context=$1
state=$2
description=${3:0:140}

case "$context" in local-ci|review|qa) ;; *) echo "Unknown context: $context" >&2; exit 64 ;; esac
case "$state" in success|failure|pending) ;; *) echo "Unknown state: $state" >&2; exit 64 ;; esac

cd "$(dirname "$0")/.."
sha=$(git rev-parse --verify "${4:-HEAD}^{commit}")
if [[ -z "$(git branch --remotes --contains "$sha")" ]]; then
    echo "Commit $sha is not pushed; push it before recording a status." >&2
    exit 70
fi
repository=$(python3 -c 'import json; print(json.load(open("Release/apps.json"))["repository_url"].split("github.com/")[1])')

gh api --method POST "repos/$repository/statuses/$sha" \
    -f state="$state" -f context="$context" -f description="$description" --silent
echo "$context=$state on ${sha:0:9}"
