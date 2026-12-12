#!/usr/bin/env bash
#
# Protect release branches so code can only reach them through a reviewed PR
# that passed CI. Requires the GitHub CLI authenticated as a repository admin.
#
# Usage:
#   ./.github/scripts/branch-protection.sh
#   REPO=owner/repo BRANCHES="main production" ./.github/scripts/branch-protection.sh
#
set -euo pipefail

REPO="${REPO:-med-ayoub-abidi/mobile-Lab}"
BRANCHES="${BRANCHES:-production}"
REQUIRED_CHECKS_JSON='["Backend CI", "Mobile CI", "Firmware CI"]'

if ! command -v gh >/dev/null 2>&1; then
    echo "error: gh (GitHub CLI) is required: https://cli.github.com/" >&2
    exit 1
fi

gh auth status >/dev/null 2>&1 || {
    echo "error: run 'gh auth login' with admin rights on ${REPO} first." >&2
    exit 1
}

for branch in ${BRANCHES}; do
    echo "Protecting ${REPO}@${branch}..."

    gh api \
        --method PUT \
        --header "Accept: application/vnd.github+json" \
        "repos/${REPO}/branches/${branch}/protection" \
        --input - <<JSON
{
    "required_status_checks": {
        "strict": true,
        "contexts": ${REQUIRED_CHECKS_JSON}
    },
    "enforce_admins": true,
    "required_pull_request_reviews": {
        "dismiss_stale_reviews": true,
        "require_code_owner_reviews": false,
        "required_approving_review_count": 1
    },
    "restrictions": null,
    "required_linear_history": false,
    "allow_force_pushes": false,
    "allow_deletions": false,
    "required_conversation_resolution": true
}
JSON

    echo "  done: PR required, CI checks required, force-push/deletion blocked."
done
