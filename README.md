# Standard + CLI subagents

A user-owned **agent preset** for the [DeepSeek Harness](https://github.com/deepseek-ai/deepseek-harness): the full **Standard** coding agent, plus the two official **Codex** and **Claude Code** CLI subagent tools.

This is a preset distribution, not a DSH plugin bundle: it contains one preset folder (`standard-cli-subagents/`) with a composition file and display metadata, plus transparent install/uninstall helpers. There is no plugin code, no `dsh.bundle`, and no additional architectural layer.

---

## 1. What the preset does

A preset is what a DeepSeek Harness session is composed from. This preset is a snapshot of the built-in **Standard** preset from DeepSeek Harness **`0.1.1-rc.2`** (the full coding agent: shell, filesystem, web search, skills, plan mode, goals, delegation, workflows) with exactly **two previously disabled rows enabled**:

| Tool | Provider | What it does |
|---|---|---|
| `subagent_codex` | `codex` | Delegates a task to your **Codex** CLI (one-shot foreground run) |
| `subagent_claude_code` | `claude-code` | Delegates a task to your **Claude Code** CLI (one-shot foreground run) |

Everything else in Standard is preserved unchanged. The preset deliberately contains **no** Cordis inspection tools, plugin-development skills, or preset-authoring skills.

## 2. What it adds to Standard mode

Exactly two model-facing tools: `subagent_codex` and `subagent_claude_code`. Both are official first-party `@deepseek-ai/dsh-tool-subagent` rows bound to the two provider bundles listed in section 5 — the same mechanism the built-in presets use.

## 3. Tested compatibility and snapshot status

- DeepSeek Harness **`0.1.1-rc.2`** (verified: preset mounts, both tools register, both live one-shot calls return their expected output).
- The two provider bundles are pinned to the same release train: **`0.1.1-rc.2`**.
- **This is a snapshot, not a fork that tracks upstream.** It is a copy of the DSH Standard composition as it existed in `0.1.1-rc.2`, with exactly the two rows described above enabled. It does **not** automatically inherit future changes to Standard.
- **Later DSH releases require rebasing**: copy the new Standard composition into this preset, re-apply the two row changes, and repeat both provider tests (section 9) on the new version. Other Harness versions are otherwise untested.

## 4. Authentication is owned by the products and your environment

This repository and the preset it contains store **no credentials**. Nothing here can authenticate anyone, and no login or API key is ever written by this preset.

Authentication is owned by each provider product and by your operating environment:

- **Codex** authenticates through the Codex product (its CLI and your Codex/OpenAI account) in your environment.
- **Claude Code** authenticates through the Claude Code product (its CLI and your Anthropic/Claude account) in your environment.

This repository makes no claim about how DeepSeek Harness handles API keys in general; it only states that this preset stores none. Where and how each product keeps its own authentication state is a matter for that product and your machine, not this repository.

## 5. Required first-party provider packages (exact versions)

These are official DeepSeek Harness provider bundles, published on npm under `@deepseek-ai`:

- `@deepseek-ai/dsh-subagent-codex@0.1.1-rc.2`
- `@deepseek-ai/dsh-subagent-claude-code@0.1.1-rc.2`

They register the `codex` and `claude-code` providers in the harness `subagents` registry. A preset cannot provide them — they are host-plane dependencies that each user installs into their own DSH profile (see section 7).

## 6. Manual installation — the preset folder

Place the `standard-cli-subagents/` folder into the user preset root of your DSH home (default `~/.dsh`):

```sh
mkdir -p ~/.dsh/.agent-presets
cp -R standard-cli-subagents ~/.dsh/.agent-presets/
```

That is the whole preset install — two files (`agent.cordis.yml`, `preset.yml`). The preset appears in the session picker as **"Standard + CLI subagents"**. Never overwrite an existing folder of the same name; remove it first if you are replacing an older copy.

## 7. Installation — the provider packages

Install both provider bundles into your chosen DSH profile (default `web`) with the official `dsh plugin` command. `pnpm` must be available on `PATH`:

```sh
dsh plugin --profile web add @deepseek-ai/dsh-subagent-codex@0.1.1-rc.2
dsh plugin --profile web add @deepseek-ai/dsh-subagent-claude-code@0.1.1-rc.2
```

Use an exact version as shown — do not use unversioned names. `dsh plugin add` updates the selected profile's **dependency manifest** (`profiles/<profile>/package.json`) and its **ordered bundle list** (`dsh.profile.bundles`), then installs the packages. It does not alter authentication, global DSH settings, sessions, or unrelated presets.

**Partial provider state and safe rollback:** the DSH CLI installs each bundle as a separate step, so it is not fully transactional. `install.sh` records which provider bundles already existed in the profile's manifest before it ran, and tracks which bundles this invocation definitely added. If a bundle's installation fails, the script stops without copying the preset and prints rollback guidance that:

- gives a removal command **only** for bundles it definitely added in that run;
- **preserves every bundle that already existed** before the run (no removal command is printed for them);
- for the bundle whose command failed — which may itself have partially altered the profile — says to **inspect** `profiles/<profile>/package.json` (`dependencies` and `dsh.profile.bundles`) and remove it only if it appears there, rather than giving an unconditional removal command.

After any removal, restart DSH; removing a bundle withdraws only that provider on the next start.

## 8. Restart and select the preset

1. **Restart DSH** so the new bundles load and their providers register: stop the running profile (Ctrl+C in the `dsh web` terminal) and start it again (`dsh web`).
2. Open a **new session** and select the preset **"Standard + CLI subagents"**.
3. Confirm both tools are present: `subagent_codex` and `subagent_claude_code`.

## 9. Read-only verification prompts

Run each tool once with a side-effect-free prompt. A clean result proves the provider executed end-to-end using the products' own authentication:

- `subagent_codex` → prompt: `Reply with exactly: CODEX OK` (do not read or modify any files)
- `subagent_claude_code` → prompt: `Reply with exactly: CLAUDE OK` (do not read or modify any files)

Expected: the tool returns exactly `CODEX OK` / `CLAUDE OK`. Any stop-reason error (aborted / refusal / auth) means the child did not run cleanly and the error message names the cause.

## 10. Removal and rollback

**Remove the preset** (this repository's `uninstall.sh` does exactly this — nothing else):

```sh
./uninstall.sh
# equivalent manual step:
rm -rf ~/.dsh/.agent-presets/standard-cli-subagents
```

**Remove the provider bundles** (only if you no longer want them; this also withdraws the tools, and is the rollback for section 7's partial state):

```sh
dsh plugin --profile web remove @deepseek-ai/dsh-subagent-codex
dsh plugin --profile web remove @deepseek-ai/dsh-subagent-claude-code
```

Then restart DSH. Rollback is complete: the preset is gone, the bundles are withdrawn on the next start, and no settings, sessions, or authentication state are changed by either script.

## 11. Experimental status

This project is **experimental** because DeepSeek Harness itself is currently a **release candidate** (`0.1.1-rc.2`). Preset and bundle behavior may change between release candidates; pin exact versions (as above) and re-test after Harness upgrades (see section 3 on rebasing).

---

## Security note

This repository stores no credentials and no personal data. The preset folder contains only a composition file and display metadata. **Never** commit or share your DSH settings, credentials, session data, or the Codex/Claude authentication state from your own machine alongside this repository.

## Attribution and license

The preset composition is a snapshot of the **Standard** preset shipped inside [`@deepseek-ai/dsh`](https://github.com/deepseek-ai/deepseek-harness), which is distributed under the MIT License, Copyright (c) 2026 DeepSeek. This repository (the two enabled tool rows, the packaging, and the documentation) is provided under the MIT License, Copyright (c) 2026 Dominic Hawgood — see [`LICENSE`](LICENSE).
