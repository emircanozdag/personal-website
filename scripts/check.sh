#!/bin/bash
# Everything that has to pass before a PR. Runs locally, in Claude cloud
# sessions (via the Stop hook) and in CI, from a fresh clone.
cd "$(dirname "$0")/.." || exit 1

# CI=1 makes Playwright build and serve this code itself, instead of testing
# whatever happens to be running on port 4173.
export CI=1

# Install only when the lockfile changed since the last install
if [ ! -f node_modules/.package-lock.json ] || [ package-lock.json -nt node_modules/.package-lock.json ]; then
  npm ci --no-fund --no-audit || { echo "FAILED: npm ci"; exit 1; }
fi

browser=$(node -e 'console.log(require("@playwright/test").chromium.executablePath())')
if [ ! -x "$browser" ]; then
  deps=""
  [ "$(uname)" = "Linux" ] && deps="--with-deps"
  npx playwright install $deps chromium || { echo "FAILED: playwright install"; exit 1; }
fi

logs=$(mktemp -d)
trap 'rm -rf "$logs"' EXIT

check_lint() { npx eslint . --pass-on-unpruned-suppressions; }

# api/ is plain JS that neither tsc nor ESLint covers
check_api_syntax() {
  local bad=0 f
  while IFS= read -r f; do node --check "$f" || bad=1; done < <(find api -name '*.js')
  return $bad
}

# Playwright's webServer runs `npm run build`, so this covers tsc and the build
check_build_and_e2e() { npx playwright test --reporter=list; }

names=(lint api_syntax build_and_e2e)
pids=()
for name in "${names[@]}"; do
  "check_$name" >"$logs/$name" 2>&1 </dev/null &
  pids+=($!)
done

failed=()
for i in "${!names[@]}"; do
  wait "${pids[$i]}" || failed+=("${names[$i]}")
done

if [ ${#failed[@]} -eq 0 ]; then
  echo "All checks passed: ${names[*]}"
  exit 0
fi

for name in "${failed[@]}"; do
  echo "=== $name ==="
  cat "$logs/$name"
done
echo "FAILED: ${failed[*]}"
exit 1
