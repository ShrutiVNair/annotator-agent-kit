#!/usr/bin/env bash
# Report whether a Claude Code subscription token is available, without ever printing it.
#
# Looks in the environment first, then in an env file (ENV_FILE, default ./.env).
# Prints only the variable NAME and where it was found, plus warnings for common mistakes.
# Exit code: 0 = token found, 1 = not found.
set -uo pipefail

TOKEN_VAR="${TOKEN_VAR:-CLAUDE_CODE_OAUTH_TOKEN}"
ENV_FILE="${ENV_FILE:-.env}"
status=1

if [ -n "${!TOKEN_VAR:-}" ]; then
  echo "token: $TOKEN_VAR is set in the environment"
  status=0
elif [ -f "$ENV_FILE" ] && grep -Eq "^[[:space:]]*(export[[:space:]]+)?$TOKEN_VAR=.+" "$ENV_FILE"; then
  echo "token: $TOKEN_VAR found in $ENV_FILE"
  status=0
else
  echo "token: $TOKEN_VAR not found. Create one with 'claude setup-token' and put it in your shell profile or $ENV_FILE."
fi

# An API key bills per token and bypasses the subscription; the pipeline should never use one.
if [ -n "${ANTHROPIC_API_KEY:-}" ]; then
  echo "WARNING: ANTHROPIC_API_KEY is set. Unset it; the skills are meant to run on the subscription token only."
fi

# The env file must not be tracked by git.
if [ -f "$ENV_FILE" ] && git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  if git ls-files --error-unmatch "$ENV_FILE" >/dev/null 2>&1; then
    echo "WARNING: $ENV_FILE is tracked by git. Remove it from the index and rotate the token."
  fi
fi

exit "$status"
