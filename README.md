<div align="center">

![trailerlock logo: a padlock whose keyhole is a git commit](plugin/logo.svg)

</div>

<h1 align="center">trailerlock</h1>

<p align="center">
  <strong><code>CLAUDE.md</code> asks Claude nicely. trailerlock enforces it, for everyone and every tool.</strong>
</p>

Policy-as-code for commit-message trailers. A repository declares which
trailer lines (`Co-Authored-By:`, `Claude-Session:`, `Generated-By:`, ...) it
does not accept, in a `.trailer-guard` file. That one policy is enforced by:

- a `commit-msg` hook on developer machines, so the commit is never created,
- a GitHub Action (or any CI) on the server, where the check can't be skipped.

```text
$ git commit -m "Fix parser" -m "Co-Authored-By: Bot <bot@example.com>"
trailer-guard: commit rejected, the message contains blocked trailer line(s):

    line 3: Co-Authored-By: Bot <bot@example.com>   [blocked: *-By]

Policy: .trailer-guard (repository)
Remove those lines and commit again. To reuse your message:
    git commit -e -F "$(git rev-parse --git-dir)/COMMIT_EDITMSG"
Without an editor (scripts, AI agents):
    sh ".git/hooks/trailer-guard.sh" --fix "$(git rev-parse --git-dir)/COMMIT_EDITMSG" && git commit -F "$(git rev-parse --git-dir)/COMMIT_EDITMSG"
```

- At a terminal, it offers to **fix the message for you** instead of only
  rejecting it (see [Interactive repair](#interactive-repair)).
- **Built for AI coding agents:** a Claude Code plugin sets it up for you and
  teaches Claude to commit within the policy, and other agents get a
  paste-in `AGENTS.md` section (see [Use with AI coding agents](#use-with-ai-coding-agents)).
- Plain POSIX `sh` + `awk` + `git`: runs on Linux, macOS and Windows (Git for
  Windows ships `sh`). No runtime to install.
- Without a policy file it blocks `Co-Authored-By` and `Claude-Session`, as in 1.0.

## Why not just a line in CLAUDE.md?

If you work alone, only use Claude Code, and just want it to stop, you may
not need trailerlock. Set this in `~/.claude/settings.json` and you're done:

```json
{ "attribution": { "commit": "", "sessionUrl": false } }
```

trailerlock is for when "most of the time" isn't good enough.

**A `CLAUDE.md` line is a request, not a rule.**

- Claude Code's own instructions tell Claude to add the trailer. Your line
  competes with them, and Claude usually, but not always, follows yours.
- It does slip through. [anthropics/claude-code#45137](https://github.com/anthropics/claude-code/issues/45137)
  reports the trailer appearing with attribution turned off. In
  [feffef/terrarium#1652](https://github.com/feffef/terrarium/issues/1652),
  agents kept writing it across dozens of sessions.
- It misses `Claude-Session`. That trailer has its own setting, and people
  who turned off `Co-Authored-By` later found hundreds of `Claude-Session`
  lines in their history ([anthropics/claude-code#77830](https://github.com/anthropics/claude-code/issues/77830)).
- You find out too late: after the commit exists, often after it's pushed,
  when the only fix is rewriting history.

**What trailerlock adds:**

1. **Enforcement.** The commit is refused before it exists, whatever the
   model decided to write.
2. **Every source, not just Claude.** Copilot, Cursor, Codex, commit templates
   and copy-pasted text are caught too. A `CLAUDE.md` only speaks to Claude.
3. **Teams.** Your `CLAUDE.md` is yours. A committed `.trailer-guard` plus a
   required CI check apply to every contributor, including people who never
   installed anything.
4. **No bypass.** CI catches `--no-verify`, commits made in the GitHub web
   editor, and rebased commits. It checks them against a policy that a pull
   request can't loosen.
5. **Precision.** "Block AI co-authors, keep human ones" is exact in a
   policy file. A model can't apply that reliably from a sentence.

The [Claude Code plugin](#claude-code-plugin) sets all of this up in one step,
including the right `attribution` settings, so Claude and the hook don't work
against each other.

## The policy file

Put `.trailer-guard` at the top of your repository and commit it:

```ini
# .trailer-guard
[policy]
	version = 1
	mode = reject              # or: strip (remove the lines instead of failing)
	caseSensitive = false      # trailer names compare case-insensitively by default

	blocked = *-By             # '*' matches any run of letters, digits and '-'
	blocked = Claude-Session
	allowed = Signed-off-by    # exceptions: allowed wins over blocked
	allowed = Reviewed-by
	ignore = Merge-Generated-By   # a commit carrying this trailer is exempt
```

### Block only AI co-authors

GitHub also uses `Co-authored-by:` for people who pair on a commit. To keep
those and block only AI attribution, add a value to the pattern:

```ini
[policy]
	version = 1
	blocked = Co-Authored-By:*@anthropic.com*   # Claude Code's co-author line
	blocked = Co-Authored-By:*Claude*
	blocked = Claude-Session
```

`Co-authored-by: Jane Dev <jane@example.org>` passes, and
`Co-Authored-By: Claude <noreply@anthropic.com>` is rejected. Add a pattern
for each other tool you want to block. You can also turn it around: block every
co-author and allow your own domain with
`allowed = Co-Authored-By:*@example.org*`.

### Format

The format is git config syntax: `#` comments, one `key = value` per line, and
repeat a key to add list items. It is read by **git itself**, with
`git config --file` locally and `git config --blob` in CI. trailer-guard has no
parser of its own, so there is nothing that could read the file differently in
two places.

| Key | Required | Meaning |
|---|---|---|
| `version` | yes | Policy format version. Must be `1`. A future trailer-guard that changes the meaning will bump it, and an older guard refuses a newer policy instead of guessing. |
| `mode` | no | `reject` (default) fails the commit. `strip` removes the offending lines and lets the commit through. CI always rejects. |
| `caseSensitive` | no | `false` (default) or `true`. Git treats trailer names case-insensitively. |
| `blocked` | yes, 1+ | Patterns for trailers that are not allowed: a name, or `name:value` to match only some values. |
| `allowed` | no | Patterns that are always fine, even if a `blocked` pattern matches. Combined with `blocked = *` this gives an allowlist. |
| `ignore` | no | If a commit contains a trailer matching one of these, the whole commit is exempt. Meant for markers that bots add. Anyone can write such a trailer, so treat it as a deliberate escape hatch. |

### Exact semantics

The same rules apply in every consumer, because they all run the same script:

1. A **trailer line** starts in column 1 with a name (a letter or digit, then
   letters, digits or `-`), optional spaces, then `:`. This is git's own
   trailer shape. Indented lines are continuations, not trailers, and lines
   inside sentences never match.
2. A **name pattern** is letters, digits, `-` and `*`. It must match the whole
   name: `*-By` matches `Tested-By` but not `By-Line`.
3. A **value pattern** comes after a `:`, as in `Co-Authored-By:*@anthropic.com*`.
   It must match the whole value: the text after the trailer's `:`, with
   surrounding blanks trimmed. In a value pattern, `*` matches anything,
   spaces included. It may use letters, digits, `*` and `. @ _ + < > : / = -`.
   Write `*` where the value has a space. A pattern with no value part
   matches any value. Values follow `caseSensitive` like names do.
4. For each trailer line: `ignore` match → the commit is exempt; else `allowed`
   match → fine; else `blocked` match → violation.
5. Invalid policy (unknown key, bad pattern, missing version, a key set twice,
   syntax error) → **error, exit 2**. The commit is blocked and CI fails. A
   broken policy never silently passes.

### Where the policy comes from

First match wins:

| Source | Used by |
|---|---|
| `--policy FILE` | anyone, explicitly |
| `--policy-rev REV`: `.trailer-guard` as committed in `REV` | CI (`check-range.sh` and the Action) |
| `.trailer-guard` at the top of the working tree | local hooks |
| `git config trailerguard.policy PATH`: a personal policy file | developer machines, for repositories without a policy |
| legacy: `--block` / `--strip` / `--reject`, `git config trailerguard.block` / `trailerguard.mode` | 1.0 setups |
| built-in defaults: block `Co-Authored-By`, `Claude-Session`; reject | everything else |

When a policy file applies, the legacy `git config` keys are ignored. Passing
`--block`, `--strip` or `--reject` alongside a policy file is an error, so a
repository can't end up with two policies at once.

### Inspect and validate

```sh
sh hooks/trailer-guard.sh --validate              # the policy this repo resolves to
sh hooks/trailer-guard.sh --validate --policy-rev origin/main
```

`--validate` checks the policy and prints the effective result in
`.trailer-guard` syntax, with a `# source:` line. The output is itself a valid
policy file, so `--validate > .trailer-guard` starts a policy from your
current settings.

### How local and CI stay in agreement

- **One interpreter.** The hook, pre-commit, the Action and `check-range.sh`
  all call `hooks/trailer-guard.sh`. There is no second implementation.
- **One parser.** git reads the policy file in every case.
- **Versioned format.** An installed hook older than the policy refuses it
  (exit 2) instead of interpreting it differently.
- **Trusted policy in CI.** CI reads `.trailer-guard` from the **base** commit
  (`--policy-rev`), not from the pull request. A PR that loosens the policy
  is still checked against the old one. The new policy applies once it is
  merged. To opt in earlier, set `policy-ref`.
- **Tested.** `tests/run.sh` commits a corpus of messages through the real hook
  and through CI, and asserts that both reach the same verdict.

The one place they can differ is in the safe direction. The hook sees the
message before git removes comments and the text below the `git commit -v`
scissors line, so it can be stricter than CI, never looser. With `mode = strip`,
CI also accepts what the hook committed (tested).

## Interactive repair

When you commit from a terminal and the policy's mode is `reject`, the hook
doesn't just fail. It offers to fix the message:

```text
$ git commit -m "Fix parser" -m "Co-Authored-By: Bot <b@b>" -m "Claude-Session: abc"

trailer-guard: found 2 blocked trailer(s):

    line 3: Co-Authored-By: Bot <b@b>   [blocked: Co-Authored-By]
    line 5: Claude-Session: abc   [blocked: Claude-Session]

Policy: built-in defaults

  [1] Remove blocked trailers and commit
  [2] Edit commit message
  [3] Abort

Choose 1, 2 or 3:
```

- **1** removes exactly the blocked lines and the commit goes ahead.
- **2** opens your git editor (`core.editor`, `VISUAL`, `EDITOR`), even after
  `git commit -m`. If the message still breaks the policy after you save, the
  menu comes back.
- **3** (or no answer) aborts. Your message is kept, and the hook prints how to reuse it.

The repaired message is checked again by the same rules before the commit
goes ahead, so whatever the menu lets through, CI accepts too (tested).

When the menu appears:

| Setting (`TRAILER_GUARD_INTERACTIVE` env var, or `git config trailerguard.interactive`) | Behaviour |
|---|---|
| `auto` (default) | Only when git's stderr is a terminal and `/dev/tty` can be opened. GUI clients, IDEs, scripts and the pre-commit framework (which captures output) get the plain rejection. |
| `true` | Whenever `/dev/tty` can be opened. |
| `false` | Never. Plain rejection, as in 1.1. |

The environment variable wins over git config. CI (`--ci`, `check-range.sh`,
the Action) never prompts, and `mode = strip` never needs to. This is a
personal preference, not policy, so it isn't a `.trailer-guard` key: it
doesn't change what is allowed, only how you're told.

## Use with AI coding agents

AI coding tools are the most common source of `Co-Authored-By` and session
trailers, and they're also the ones making the commits. trailerlock
gives them what they need to keep to the policy without a person stepping in.

### Claude Code plugin

This repository is a Claude Code plugin marketplace. Install it in a Claude Code session:

```text
/plugin marketplace add yashraghav25/trailerlock
/plugin install trailerlock@trailerlock
```

Or from a shell:

```sh
claude plugin marketplace add yashraghav25/trailerlock
claude plugin install trailerlock@trailerlock
```

Then ask Claude to "set up trailerlock in this repo", or run
`/trailerlock:setup`. The plugin provides:

| Part | What it does |
|---|---|
| `setup` skill | Agrees a policy with you, writes `.trailer-guard`, installs the hook (pre-commit, or this repository's installer at a release tag), adds the GitHub Actions check, adds a short section to the repository's `AGENTS.md` or `CLAUDE.md` so every AI tool knows the policy, and offers to turn off Claude Code's own trailers (`"attribution": {"commit": "", "sessionUrl": false}`). |
| `commit-rules` skill | Loaded by Claude when it commits in a guarded repository: read the policy, pre-check the draft, fix rejections, and never bypass with `--no-verify` or by editing the policy. |

The plugin is skills only: two Markdown files, a manifest and the logo, in
[`plugin/`](plugin/). It has no hooks and ships no scripts, so the Claude
plugin directory can list it. The git hook comes from this repository: the
setup skill installs it through pre-commit, or downloads the release tag and
runs `install.sh`, after you agree. The installed hook is a copy and keeps
working without the plugin.

Other agents that read the Agent Skills format can use the same
[`plugin/skills/`](plugin/skills/) folder.

### What the plugin runs, reads and writes

The plugin collects no data and sends nothing anywhere. It runs nothing on
its own: the skills only guide Claude, and Claude shows you each command that
installs something before it runs it.

| When | What runs | What it reads | What it writes |
|---|---|---|---|
| You ask Claude to set up trailerlock, or run `/trailerlock:setup` | The steps in [`plugin/skills/setup/SKILL.md`](plugin/skills/setup/SKILL.md). Network: either pre-commit fetches this repository at the pinned tag, or `git clone` downloads the release tag into a temporary folder, which is deleted after `install.sh` runs. | The repository's existing hooks, policy, instruction files and git config | `.trailer-guard`, the hook in `.git/hooks/` (an existing `commit-msg` hook is kept as `commit-msg.local`), and optionally `.pre-commit-config.yaml`, `.github/workflows/trailerlock.yml` and a section in `AGENTS.md` or `CLAUDE.md`. Only if you choose: `~/.config/commit-trailer-guard/hooks` plus a global `core.hooksPath`, and the `attribution` keys in `.claude/settings.json` or `~/.claude/settings.json` |
| Claude commits in a guarded repository | `git config --file .trailer-guard --list`, and the installed hook's draft check or `--fix` | The policy and the commit message | Only `--fix`, which removes blocked lines from the saved message (`.git/COMMIT_EDITMSG`) |
| Every `git commit`, once the hook is installed | `hooks/trailer-guard.sh`, as installed | The commit message file, `.trailer-guard`, git config; `/dev/tty` only for the repair menu | The commit message, only in `strip` mode or when you pick a repair option |

### Any other agent

Paste [`examples/AGENTS-snippet.md`](examples/AGENTS-snippet.md) into the file
your agent reads (`AGENTS.md`, `CLAUDE.md`, `.github/copilot-instructions.md`,
a Cursor rule). It covers the same rules as the `commit-rules` skill.

### Built for non-interactive use

| Need | How |
|---|---|
| Check a draft before committing | `printf '%s\n' "$MSG" \| sh trailer-guard.sh -` (exit 0 passes, 1 lists offending lines) |
| Fix a rejected commit without an editor | `sh trailer-guard.sh --fix "$(git rev-parse --git-dir)/COMMIT_EDITMSG" && git commit -F "$(git rev-parse --git-dir)/COMMIT_EDITMSG"`. The rejection message prints this command with the right path. |
| Clean a message in a pipeline | `... \| sh trailer-guard.sh --fix -` prints the cleaned message |
| Never hang on a prompt | The repair menu stays off when stderr isn't a terminal, when `CI` is set, and under Claude Code (`CLAUDECODE`). For other agents that run git in a pseudo-terminal, set `TRAILER_GUARD_INTERACTIVE=false`. |
| Machine-checkable outcome | Exit codes: 0 allowed, 1 blocked, 2 policy or usage error |

## Install

Pick the option that fits. They can be combined, and all of them read the
same `.trailer-guard`.

### 1. pre-commit framework (recommended for teams)

Add to `.pre-commit-config.yaml` in your repository:

```yaml
repos:
  - repo: https://github.com/yashraghav25/trailerlock
    rev: v1.4.0
    hooks:
      - id: trailer-guard
```

Then each person runs this once:

```sh
pre-commit install --hook-type commit-msg
```

Configure it with `.trailer-guard`, not `args:`, so the hook and CI read the same policy.

### 2. Installer script (no extra tools)

```sh
git clone https://github.com/yashraghav25/trailerlock
sh trailerlock/install.sh --repo path/to/your/repo   # one repository
sh trailerlock/install.sh --global                   # every repository on this machine
```

On Windows you can use PowerShell instead. The wrapper finds Git's `sh` for you:

```powershell
.\trailerlock\install.ps1 --global
```

What the installer does:

- **Repo mode** copies the guard into `.git/hooks/`. If you already have a
  `commit-msg` hook, it is renamed to `commit-msg.local` and still runs after the guard.
- **Global mode** sets `git config --global core.hooksPath ~/.config/commit-trailer-guard/hooks`.
  Normally a global `core.hooksPath` switches off every repository's own
  `.git/hooks`. The installed dispatchers avoid that by forwarding to each
  repository's own hooks (`pre-commit`, `pre-push`, and the others).
  Repositories that set their own `core.hooksPath` (husky, lefthook) override
  the global one; use option 1 or repo mode there. The installer refuses to
  replace a global `core.hooksPath` you already have unless you pass `--force`.
- Remove it with the same command plus `--uninstall`. Your original hooks are restored.
- Each repository's `.trailer-guard` applies automatically. For repositories
  without one, you can set a personal policy:
  `git config --global trailerguard.policy ~/.config/trailer-guard-policy`.
- The installed hook is a copy. Re-run the installer to upgrade it. If a
  repository's policy needs a newer version, the hook tells you so.

### 3. CI enforcement (GitHub Actions)

Local hooks can be skipped (`git commit --no-verify`), deleted, or never
installed. To actually block such commits from reaching your main branch, add
`.github/workflows/trailerlock.yml`:

```yaml
name: trailerlock
on:
  pull_request:
  push:
    branches: [main]
jobs:
  check:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with:
          fetch-depth: 0
      - uses: yashraghav25/trailerlock@v1
        # with:
        #   policy-ref: ${{ github.sha }}   # use the PR's own policy (not recommended)
```

Then mark the check as **required** in your branch protection settings.
Other CI systems can call the script directly. It reads the policy from
`BASE` the same way:

```sh
sh hooks/check-range.sh "$BASE_SHA" "$HEAD_SHA"
```

## What this can and cannot stop

| Situation | Local hook | CI check |
|---|---|---|
| A tool or person adds a trailer during `git commit` | blocked | blocked |
| `git commit --no-verify` | **not blocked** | blocked |
| Commits made in the GitHub web editor | not run | blocked |
| A PR that edits `.trailer-guard` to allow its own trailers | the edited policy applies locally | blocked: CI uses the base commit's policy |
| `Co-authored-by` lines GitHub adds when it squash-merges | not run | **not blocked**: they are added at merge time, after CI has run |
| `git commit --amend` that keeps an existing trailer | blocked | blocked |
| Cherry-pick or rebase of commits that already have the trailer | **not run** (git skips `commit-msg` there) | blocked |

If the lines come from an AI coding tool, also turn the attribution off at the
source. Otherwise the tool keeps writing trailers that the hook keeps
rejecting. In Claude Code, two separate settings control its two trailers:

```json
{ "attribution": { "commit": "", "sessionUrl": false } }
```

`"commit": ""` removes `Co-Authored-By`. `"sessionUrl": false` removes the
`Claude-Session` trailer that cloud and Remote Control sessions add, which
`"commit": ""` alone doesn't. See
[`attribution` in the Claude Code settings reference](https://code.claude.com/docs/en/settings-reference#attribution).
The hook then catches anything that still gets through.

## Changes in 1.4

- **Changed:** the Claude Code plugin is now skills only and lives in
  `plugin/`, so the Claude plugin directory can list it. The session-start
  hook is gone. Instead, the setup skill adds a short section to the
  repository's `AGENTS.md` or `CLAUDE.md`, which every AI tool reads. The
  setup skill now installs the git hook through pre-commit, or from this
  repository's release tag, instead of from scripts bundled in the plugin.
- The git hook, installer, Action and policy format are unchanged.

## Changes in 1.3

- **Renamed** from commit-trailer-guard to trailerlock. The file and setting
  names stay the same (`.trailer-guard`, `trailerguard.*`, `TRAILER_GUARD_*`,
  the `trailer-guard` pre-commit hook id and `hooks/trailer-guard.sh`), so
  existing setups keep working. Global installs keep their folder,
  `~/.config/commit-trailer-guard/hooks`.
- **New:** Claude Code plugin and marketplace (`setup` and `commit-rules`
  skills, plus a session-start note about the repository's policy).
- **New:** `--fix` removes blocked lines without prompting, and `-` reads the
  message from stdin. The rejection message now includes the no-editor fix command.
- **New:** value patterns (`Co-Authored-By:*@anthropic.com*`), so a policy
  can block AI co-authors and keep human ones.
- **New:** `AGENTS.md` snippet for other AI coding tools.
- **Changed:** in `auto` mode, the repair menu also stays off when `CI` or
  `CLAUDECODE` is set.

## Changes in 1.2

- **New:** interactive repair menu (remove / edit / abort) for rejected commits
  made at a terminal. Controlled by `TRAILER_GUARD_INTERACTIVE` or
  `git config trailerguard.interactive`. Default `auto`, which stays off for
  GUIs, scripts and CI.

## Changes in 1.1

- **New:** the `.trailer-guard` policy file, with `allowed`, `ignore`,
  `caseSensitive` and `*` patterns; `--validate`; `--policy` and `--policy-rev`;
  the personal policy (`trailerguard.policy`); and the Action's `policy-ref` input.
- **New:** CI reads the policy from the base commit.
- **Changed:** trailers must start in column 1, as in git. 1.0 also matched
  indented lines. Comment and scissors handling is gone because it is no
  longer needed: such lines can't match. `--verbatim` is still accepted but
  does nothing.
- **Unchanged:** without a policy file, behaviour and options are the same as 1.0.

## Development

```sh
sh tests/run.sh
```

The tests use a temporary `HOME`, so they never change your real git config.
CI runs them on Linux, macOS and Windows.

## Releasing

1. Scripts must be committed as executable (required by pre-commit's
   `language: script`). On Windows, git doesn't record this on its own:

   ```sh
   git add --chmod=+x hooks/trailer-guard.sh hooks/check-range.sh install.sh tests/run.sh
   ```

2. Bump `version` in `plugin/.claude-plugin/plugin.json`. Plugin users stay on
   the version it names until it changes. Update the release tag the setup
   skill and examples pin (`v1.4.0` in `plugin/skills/setup/SKILL.md`,
   `examples/pre-commit-config.yaml` and this README) to the new one. Check
   with `claude plugin validate .` and `claude plugin validate plugin`.

3. Keep `plugin/` to Markdown, JSON and images. The Claude plugin directory
   refuses scripts and hooks from organizations that aren't Verified.

4. Tag the release and move the major tag used by `uses: ...@v1`:

   ```sh
   git tag v1.4.0 && git tag -f v1 && git push origin v1.4.0 && git push -f origin v1
   ```

## License

MIT
