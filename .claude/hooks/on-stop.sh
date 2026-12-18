#!/bin/bash
# Runs the checks when Claude wants to stop. Exit 2 sends Claude back to fix them.

# Cloud sessions only: hooks run outside the sandbox on your own machine
[ "$CLAUDE_CODE_REMOTE" = "true" ] || exit 0
cd "$CLAUDE_PROJECT_DIR" || exit 2

log=/tmp/check.log
tries=/tmp/check.tries

if bash scripts/check.sh >"$log" 2>&1 </dev/null; then
  rm -f "$tries"
  exit 0
fi

# Let Claude stop after three failed tries, so a broken check can't loop forever
echo try >>"$tries"
if [ "$(wc -l <"$tries")" -gt 3 ]; then
  rm -f "$tries"
  echo '{"systemMessage": "scripts/check.sh is still failing after three tries"}'
  exit 0
fi

{
  echo "scripts/check.sh failed:"
  tail -n 80 "$log" | tail -c 8000
  echo "If a check is wrong or you can't reach something, don't work around it. Say what's blocking you."
} >&2
# Keep this line: with an empty stdout, Claude Code can mistake the failure for a missing script
echo "Checks failed"
exit 2
