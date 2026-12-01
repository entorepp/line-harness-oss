#!/bin/zsh
set -euo pipefail

SCRIPT_PATH="${(%):-%N}"
SCRIPT_DIR="${SCRIPT_PATH:A:h}"
ROOT_DIR="${SCRIPT_DIR:h}"
source "$ROOT_DIR/scripts/cloudflare-env.sh"

PRODUCTION_BRANCH="production/liffform-studio"
PAGES_BRANCH="main"
PRODUCTION_PROJECT="liffform-studio"
PRODUCTION_URL="https://liffform-studio.pages.dev"
CURRENT_BRANCH="${GITHUB_REF_NAME:-}"

if [[ -z "$CURRENT_BRANCH" ]]; then
  CURRENT_BRANCH="$(git -C "$ROOT_DIR" symbolic-ref --quiet --short HEAD 2>/dev/null || true)"
fi

if [[ "$CURRENT_BRANCH" != "$PRODUCTION_BRANCH" ]]; then
  echo "Refusing to deploy forms-studio from branch '$CURRENT_BRANCH'."
  echo "Use the registered '$PRODUCTION_BRANCH' source branch."
  exit 1
fi

cloudflare_require_token

cd "$ROOT_DIR"
node scripts/verify-forms-studio-release.mjs
node scripts/verify-form-traffic.mjs
node scripts/verify-form-server-traffic.mjs
node scripts/test-acquisition-funnel.mjs
node scripts/test-acquisition-form-fields.mjs
node scripts/verify-post-order-survey.mjs
node scripts/test-post-order-survey-names.mjs
node scripts/test-post-order-survey-inputs.mjs
node scripts/test-post-order-survey-equipment.mjs
node scripts/test-post-order-survey-shower.mjs
node scripts/test-post-order-survey-upload.mjs
node scripts/test-post-order-survey-phone-countries.mjs
node scripts/test-issued-survey-route.mjs
node scripts/test-server-draft.mjs
node scripts/test-forms-studio-login.mjs
node scripts/test-post-trip-feedback.mjs
node scripts/test-post-trip-media-client.mjs

echo "=== Building shared package ==="
cd "$ROOT_DIR"
pnpm --filter @line-crm/shared build

echo "=== Building forms-studio app ==="
NEXT_PUBLIC_API_URL="" pnpm --filter forms-studio build

if [[ ! -d "$ROOT_DIR/apps/forms-studio/out" ]]; then
  echo "Build output not found: $ROOT_DIR/apps/forms-studio/out"
  exit 1
fi

node scripts/verify-forms-studio-release.mjs --built

echo "=== Deploying forms-studio to ${PRODUCTION_URL} ==="
cd "$ROOT_DIR"
cloudflare_wrangler pages deploy apps/forms-studio/out \
  --project-name="${PRODUCTION_PROJECT}" \
  --branch="${PAGES_BRANCH}"
