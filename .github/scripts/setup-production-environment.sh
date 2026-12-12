#!/usr/bin/env bash
#
# Create the "production" GitHub Environment used by the CD workflow:
#   - only protected branches may deploy to it
#   - optional required reviewer(s) must approve each deploy
#   - stores the Render deploy hook as an environment secret
#
# Usage:
#   RENDER_DEPLOY_HOOK_URL='https://api.render.com/deploy/srv-...' \
#   REVIEWER_LOGIN='your-github-login' \
#   ./.github/scripts/setup-production-environment.sh
#
set -euo pipefail

REPO="${REPO:-med-ayoub-abidi/mobile-Lab}"
ENVIRONMENT="${ENVIRONMENT:-production}"
REVIEWER_LOGIN="${REVIEWER_LOGIN:-}"

if ! command -v gh >/dev/null 2>&1; then
    echo "error: gh (GitHub CLI) is required: https://cli.github.com/" >&2
    exit 1
fi

gh auth status >/dev/null 2>&1 || {
    echo "error: run 'gh auth login' with admin rights on ${REPO} first." >&2
    exit 1
}

reviewers_json="[]"
if [ -n "${REVIEWER_LOGIN}" ]; then
    reviewer_id="$(gh api "users/${REVIEWER_LOGIN}" --jq '.id')"
    reviewers_json="[{\"type\": \"User\", \"id\": ${reviewer_id}}]"
fi

echo "Configuring environment '${ENVIRONMENT}' on ${REPO}..."
gh api \
    --method PUT \
    --header "Accept: application/vnd.github+json" \
    "repos/${REPO}/environments/${ENVIRONMENT}" \
    --input - <<JSON
{
    "reviewers": ${reviewers_json},
    "deployment_branch_policy": {
        "protected_branches": true,
        "custom_branch_policies": false
    }
}
JSON

if [ -n "${RENDER_DEPLOY_HOOK_URL:-}" ]; then
    echo "Storing RENDER_DEPLOY_HOOK_URL as an environment secret..."
    gh secret set RENDER_DEPLOY_HOOK_URL \
        --env "${ENVIRONMENT}" \
        --body "${RENDER_DEPLOY_HOOK_URL}"
else
    echo "warning: RENDER_DEPLOY_HOOK_URL is not set; add it manually with:"
    echo "  gh secret set RENDER_DEPLOY_HOOK_URL --env ${ENVIRONMENT}"
fi

echo "Done. Get the deploy hook in Render: Service > Settings > Deploy Hook."
