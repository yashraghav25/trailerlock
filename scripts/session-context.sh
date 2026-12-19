#!/bin/sh
# Claude Code SessionStart hook: tells Claude the repository's trailer policy,
# so it leaves blocked trailers out of commits instead of learning by rejection.

set -f

[ -n "${CLAUDE_PLUGIN_ROOT-}" ] || exit 0
guard="${CLAUDE_PLUGIN_ROOT}/hooks/trailer-guard.sh"
cd "${CLAUDE_PROJECT_DIR:-.}" 2>/dev/null || exit 0
top=$(git rev-parse --show-toplevel 2>/dev/null) || exit 0
[ -f "$top/.trailer-guard" ] || exit 0

# The policy file comes from whatever repository was cloned, so never echo the
# guard's error text (it can quote the file) or a pattern's value part into
# Claude's context. Names are safe: the guard restricts them to [A-Za-z0-9*-].
if ! policy=$(sh "$guard" --policy "$top/.trailer-guard" --validate 2>/dev/null); then
    printf 'This repository has a .trailer-guard commit-trailer policy, but the file is invalid.\n'
    printf 'Tell the user, and suggest: sh "%s" --validate\n' "$guard"
    exit 0
fi

values() {
    printf '%s\n' "$policy" | awk -v key="$1" '
        $1 == key {
            t = $3
            c = index(t, ":")
            if (c) t = substr(t, 1, c - 1) " (some values only)"
            v = v (v == "" ? "" : ", ") t
        }
        END { print v }'
}
blocked=$(values blocked)
allowed=$(values allowed)
case $(values caseSensitive) in
    true) casing="case-sensitive" ;;
    *) casing="case-insensitive" ;;
esac

printf 'This repository enforces a commit-trailer policy (.trailer-guard), checked by a commit-msg hook and in CI.\n'
printf 'Commit messages must not contain trailer lines named: %s (%s; * is a wildcard).\n' "$blocked" "$casing"
[ -z "$allowed" ] || printf 'Always allowed: %s.\n' "$allowed"
case "$blocked $allowed" in
    *"some values only"*) printf 'To see which values, run: sh "%s" --validate\n' "$guard" ;;
esac
printf 'Leave blocked trailers out of every commit message, including attribution trailers you would otherwise add. Never bypass the check with --no-verify or by editing .trailer-guard.\n'
printf 'Check a draft: printf %s "$MESSAGE" | sh "%s" -\n' "'%s\\n'" "$guard"
printf 'If a commit is rejected: sh "%s" --fix "$(git rev-parse --git-dir)/COMMIT_EDITMSG" && git commit -F "$(git rev-parse --git-dir)/COMMIT_EDITMSG"\n' "$guard"
