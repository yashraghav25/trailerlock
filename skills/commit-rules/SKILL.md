---
name: commit-rules
description: "Rules for committing in a git repository that uses trailerlock, which you can tell by a .trailer-guard file at the repository root or a git commit that failed with 'trailer-guard: commit rejected'. Use before writing a commit message in such a repository, and whenever trailer-guard rejects or aborts a commit."
user-invocable: false
---

# Committing under trailerlock

The repository forbids some trailer lines (`Name: value` lines such as `Co-Authored-By: ...`) in commit messages. A commit-msg hook rejects them on this machine, and CI rejects them on pull requests, so a commit that skips the hook still fails later.

The guard is `${CLAUDE_PLUGIN_ROOT}/hooks/trailer-guard.sh`. If that path doesn't exist, use `.git/hooks/trailer-guard.sh` instead.

## Before committing

1. Read the policy: `sh "${CLAUDE_PLUGIN_ROOT}/hooks/trailer-guard.sh" --validate`. `blocked` lists the forbidden trailer names (`*` is a wildcard), and `allowed` lists exceptions.
2. Write the message without any blocked trailer. That includes attribution trailers you would otherwise add, such as `Co-Authored-By`: the repository's policy decides which trailers its commits may carry.
3. To check a draft before committing, pipe it in:

   ```sh
   printf '%s\n' "$MESSAGE" | sh "${CLAUDE_PLUGIN_ROOT}/hooks/trailer-guard.sh" -
   ```

   Exit 0 means it passes. Exit 1 lists the offending lines.

## When a commit is rejected

Only the commit was refused. The staged changes are still staged. Fix the message and commit again, either way:

- Run the same `git commit` command again without the listed lines.
- Or clean the saved message and commit it, adding back any flags the first attempt used (`-a`, `--amend`, `--allow-empty`):

  ```sh
  sh "${CLAUDE_PLUGIN_ROOT}/hooks/trailer-guard.sh" --fix "$(git rev-parse --git-dir)/COMMIT_EDITMSG" && git commit -F "$(git rev-parse --git-dir)/COMMIT_EDITMSG"
  ```

## Never, without the user's explicit OK

- Skip the hook: `git commit --no-verify`, `git commit -n`, or `git -c core.hooksPath=...`.
- Edit `.trailer-guard`, the installed hook or the CI workflow to let a commit through.
- Add a trailer listed under `ignore` to exempt a commit. Those markers belong to specific bots.

Ask the user instead.

## Other outcomes

- Exit 2, or a message about the policy file: the policy is broken. Show the user the message. Don't work around it.
- A numbered menu (`[1] Remove blocked trailers`, `[2] Edit`, `[3] Abort`): the hook thinks a person is at the terminal. Run the commit again with `TRAILER_GUARD_INTERACTIVE=false` in the environment.
- `mode = strip`: the hook removes blocked lines itself and the commit succeeds. Check `git log -1` if the exact message matters.
