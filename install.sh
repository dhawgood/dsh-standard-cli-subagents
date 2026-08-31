#!/usr/bin/env bash
# install.sh — install the "Standard + CLI subagents" preset and its provider bundles.
#
# What this script does:
#   1) Runs the official `dsh plugin` installer for the two first-party provider
#      bundles. `dsh plugin add` updates the selected DSH profile's dependency
#      manifest (profiles/<profile>/package.json) and its ordered bundle list
#      (dsh.profile.bundles), then materialises the packages.
#   2) Only after BOTH bundles install successfully, copies the preset folder
#      into the DSH user preset root.
#
# What this script never does:
#   - It does not alter authentication, global DSH settings, sessions, or any
#     preset other than the one it copies.
#   - It never removes a provider bundle — including one that already existed
#     before this installer ran (installing over an existing bundle is a pnpm
#     keep/no-op, never a removal).
#   - It never overwrites an existing preset; if the preset folder already
#     exists, installation fails before anything is written.
#
# Rollback safety: before installing anything, this script reads the selected
# profile manifest (read-only) and records which of the two bundles already
# exist there (PRE). Each successful install of a bundle that was NOT already
# present is recorded as ADDED by this invocation. If any install command
# fails, the script stops without copying the preset and prints rollback
# guidance that:
#   - gives a removal command ONLY for bundles it definitely added (ADDED);
#   - never advises removing a bundle that existed before (PRE, preserved);
#   - for the bundle whose command failed (which may itself have partially
#     altered the profile), says its presence must be inspected in the
#     manifest rather than giving an unconditional removal command;
#   - when the FAILED bundle already existed before the run, states that it is
#     pre-existing and must not be removed, and prints no removal command and
#     no manifest-inspection instruction for it.
#
# Provider installation through the DSH CLI is not fully transactional across
# the two bundles; this three-way tracking is the safe way to roll it back.
#
# Usage:
#   ./install.sh [profile]          # profile defaults to "web"
#   DSH_HOME=/path ./install.sh     # install into a non-default DSH home
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PRESET_ID="standard-cli-subagents"
BUNDLE_VERSION="0.1.1-rc.2"
BUNDLES=(
  "@deepseek-ai/dsh-subagent-codex@$BUNDLE_VERSION"
  "@deepseek-ai/dsh-subagent-claude-code@$BUNDLE_VERSION"
)
BUNDLE_NAMES=("${BUNDLES[@]%@*}")

# Same default DSH home the harness uses.
DSH_HOME="${DSH_HOME:-$HOME/.dsh}"
# The profile that receives the two provider bundles.
PROFILE="${1:-web}"
PROFILE_DIR="$DSH_HOME/profiles/$PROFILE"
MANIFEST="$PROFILE_DIR/package.json"
PRESET_ROOT="$DSH_HOME/.agent-presets"
PRESET_DIR="$PRESET_ROOT/$PRESET_ID"

echo "==> DSH home : $DSH_HOME"
echo "==> Profile  : $PROFILE"
echo "==> Will write: profile manifest + bundle list at $MANIFEST"
echo "==> Will write: preset folder $PRESET_DIR"

# --- Phase 1: read-only prerequisite and collision checks (nothing written) ---
if ! command -v dsh >/dev/null 2>&1; then
  echo "!! 'dsh' not found on PATH — install DeepSeek Harness first." >&2
  exit 1
fi
if ! command -v pnpm >/dev/null 2>&1; then
  echo "!! 'pnpm' not found on PATH — 'dsh plugin' needs pnpm to install bundles." >&2
  exit 1
fi
if [ ! -d "$REPO_DIR/$PRESET_ID" ]; then
  echo "!! Preset folder missing next to this script: $REPO_DIR/$PRESET_ID" >&2
  exit 1
fi
if [ -e "$PRESET_DIR" ]; then
  echo "!! Refusing to overwrite: a preset already exists at $PRESET_DIR." >&2
  echo "   Remove it first (see uninstall.sh) or install manually." >&2
  exit 1
fi

# Record the initial provider state from the profile manifest (read-only).
PRE=()
if [ -f "$MANIFEST" ]; then
  for name in "${BUNDLE_NAMES[@]}"; do
    if grep -q "\"$name\"" "$MANIFEST"; then
      PRE+=("$name")
    fi
  done
fi
echo "==> Checks passed (nothing written yet)."
if [ "${#PRE[@]}" -gt 0 ]; then
  echo "==> Already present in profile '$PROFILE' (will be preserved): ${PRE[*]}"
fi

contains() { local needle="$1"; shift; for item in "$@"; do [ "$item" = "$needle" ] && return 0; done; return 1; }

# --- Phase 2: install both provider bundles ----------------------------------
ADDED=()
FAILED=""
for bundle in "${BUNDLES[@]}"; do
  name="${bundle%@*}"
  echo "==> Installing $bundle into profile '$PROFILE' ..."
  if dsh plugin --profile "$PROFILE" add "$bundle"; then
    if ! contains "$name" ${PRE[@]+"${PRE[@]}"}; then
      ADDED+=("$name")
    fi
  else
    FAILED="$name"
    break
  fi
done

if [ -n "$FAILED" ]; then
  echo
  echo "!! Provider installation FAILED for $FAILED." >&2
  echo "   The preset was NOT copied, so it is not visible." >&2
  echo
  echo "   Rollback guidance (do not remove a pre-existing provider)" >&2
  echo "   --------------------------------------------------------" >&2
  if [ "${#ADDED[@]}" -gt 0 ]; then
    echo "   Definitely added by THIS run — remove with:" >&2
    for name in ${ADDED[@]+"${ADDED[@]}"}; do
      echo "     dsh plugin --profile $PROFILE remove $name" >&2
    done
  else
    echo "   No bundle was definitely added by this run." >&2
  fi
  if [ "${#PRE[@]}" -gt 0 ]; then
    echo "   Already present before this run — preserved, do NOT remove: ${PRE[*]}" >&2
  fi
  if contains "$FAILED" ${PRE[@]+"${PRE[@]}"}; then
    echo "   The failed provider ($FAILED) already existed before this run — it is" >&2
    echo "   preserved and must NOT be removed." >&2
  else
    cat <<EOF >&2

   The failed command for "$FAILED" may itself have partially altered the
   profile. Inspect $MANIFEST: if "$FAILED" appears in "dependencies" or
   "dsh.profile.bundles", remove it with:

     dsh plugin --profile $PROFILE remove $FAILED

   If it does not appear there, nothing needs to be removed for it. Then
   restart DSH. Removing a bundle withdraws only that provider on the next
   start.
EOF
  fi
  exit 1
fi

# --- Phase 3: both bundles installed — now copy the preset -------------------
if [ -e "$PRESET_DIR" ]; then
  echo "!! A preset appeared at $PRESET_DIR during installation; refusing to overwrite." >&2
  exit 1
fi
mkdir -p "$PRESET_ROOT"
cp -R "$REPO_DIR/$PRESET_ID" "$PRESET_DIR"
echo "==> Copied preset  -> $PRESET_DIR"

echo
echo "Done. Next steps (see README sections 8-9):"
echo "  1. Restart DSH: stop the running profile, then start it again (e.g. 'dsh web')."
echo "  2. Open a new session and select the preset \"Standard + CLI subagents\"."
echo "  3. Sign in to Codex and Claude Code using their own CLIs if you have not already."
echo "  4. Verify with the read-only prompts 'Reply with exactly: CODEX OK' and"
echo "     'Reply with exactly: CLAUDE OK'."
