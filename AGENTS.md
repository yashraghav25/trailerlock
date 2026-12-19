# AGENTS.md

Instructions for AI coding agents working on this repository.

## What this is

trailerlock enforces a `.trailer-guard` policy on commit-message trailers, through a `commit-msg` hook and a CI check. The repository root is also a Claude Code marketplace (`.claude-plugin/marketplace.json`) for the skills-only plugin in `plugin/`.

## Constraints

- Shell scripts use POSIX `sh`, `awk` and `git` only, with no bashisms and no new runtime dependencies. They must run under dash (Ubuntu's `/bin/sh`), bash, macOS `sh` and Git for Windows.
- In a POSIX shell, a failed redirection on a special built-in (`:`, `exec`) exits the whole script. Probe in a subshell: `( : < "$file" )`.
- `hooks/trailer-guard.sh` is the only code that interprets a policy. The CI scripts, the installer and the plugin call it. Don't reimplement policy logic anywhere else.
- git parses the policy file (`git config --file` / `--blob`). Don't add a parser.
- `plugin/` holds only Markdown, JSON and images: no scripts, no hooks, no `AGENTS.md`. The Claude plugin directory refuses anything else from organizations that aren't Verified.

## Test

```sh
sh tests/run.sh
claude plugin validate .
claude plugin validate --strict plugin
```

The tests use a temporary `HOME` and never touch your git config. CI runs them on Linux (dash), macOS and Windows. `claude plugin validate` needs Claude Code installed.

## Commits

This repository's own `.trailer-guard` blocks `Co-Authored-By`, `Claude-Session` and `Generated-By`. Leave them out of commit messages, including attribution trailers your tool adds by default.

## Comments

Add a comment only to explain why: a non-obvious cause, a constraint or a trap. Don't restate what the code says.
