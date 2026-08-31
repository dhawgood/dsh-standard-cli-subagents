#!/usr/bin/env bash
# uninstall.sh — remove ONLY the shared "Standard + CLI subagents" preset.
#
# This script deletes exactly one directory:
#   $DSH_HOME/.agent-presets/standard-cli-subagents
# It does NOT remove provider bundles, pnpm, or any other preset, and it does
# not alter authentication, global DSH settings, or sessions. Optional bundle
# removal commands (the rollback for install.sh's provider step) are printed,
# not executed.
#
# Usage:
#   ./uninstall.sh
#   DSH_HOME=/path ./uninstall.sh
set -euo pipefail

DSH_HOME="${DSH_HOME:-$HOME/.dsh}"
PRESET_ID="standard-cli-subagents"
PRESET_DIR="$DSH_HOME/.agent-presets/$PRESET_ID"

if [ -d "$PRESET_DIR" ]; then
  rm -rf -- "$PRESET_DIR"
  echo "==> Removed preset: $PRESET_DIR"
else
  echo "!! No preset found at $PRESET_DIR — nothing to remove." >&2
fi

cat <<'EOF'

Optional — remove the provider bundles from a profile (only if you no longer
want the Codex/Claude Code providers at all; this also withdraws the tools,
and is the rollback for the installer's provider step). Not executed by this
script:

  dsh plugin --profile web remove @deepseek-ai/dsh-subagent-codex
  dsh plugin --profile web remove @deepseek-ai/dsh-subagent-claude-code

Then restart DSH. pnpm, if installed only for this purpose, can be removed
separately. Authentication, global DSH settings, sessions, and unrelated
presets are never touched.
EOF
