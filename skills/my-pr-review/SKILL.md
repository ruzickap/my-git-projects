---
name: my-pr-review
description: >-
  Review a GitHub pull request with the ponytail-review skill and post the
  result to the PR as one GitHub review: a summary body plus an inline
  comment on the exact file:line of each finding. Supports dry-run. Use
  whenever the user says "pr review URL", "review PR #12", "review this
  pull request", "do a code review of this PR link and comment on it" - any
  request to review someone's (or their own) PR. Not for addressing review
  comments that are already on a PR (that is my-pr-review-comments).
license: Apache-2.0
---

# PR Review

Review a pull request with **ponytail-review** and publish its findings on
the PR, so the author sees them where they work: next to the code.

## Dry-run mode

If the user says "dry run", "preview", "don't post", "just show me" or
similar, do everything (including the checks lookup in step 5) except the
`APPROVE` question and the `gh api` POST, and print the review that would
have been posted. Otherwise post a `COMMENT` review without asking - the user
asked for a review on the PR, and a comment never blocks or allows a merge.
An `APPROVE` can count toward required approvals, so ask first (step 5).

## Workflow

### 1. Preflight

- `gh auth status --active --hostname github.com` - if not logged in, stop
  and ask the user to run `gh auth login`.

- Resolve the PR from the URL / number the user gave (or
  `gh pr view --json number,url` for the current branch):

  ```bash
  gh pr view "${PR}" --json number,url,title,body,author,headRefOid,baseRefName
  ```

  Set `${PR}` to the returned `url` and use it for every later `gh pr`
  command - a bare number resolves against the current directory's repo,
  which in a fork clone can be a different PR. Take `OWNER/REPO` from `url`
  (`https://github.com/OWNER/REPO/pull/N`) -
  that is the target repo, also for PRs from forks. Keep `headRefOid`
  (`${HEAD_REF_OID}` below) - the review must be pinned to that commit so
  inline comments land on the lines you actually reviewed.

### 2. Get the code

ponytail-review reads callers, tests and config around the diff, not only
the diff, so it needs the PR head on disk. Don't disturb the user's working
copy:

- If the current directory is a clone of the PR's repo (or a fork of it),
  create a throwaway worktree. Fetch from the target repo, not `origin`
  (that may be your fork, which has no `pull/*` refs). Use gh's login, so a
  private repo does not hang on an HTTPS password prompt:
  `git -c credential.helper= -c 'credential.helper=!gh auth git-credential'
  fetch "https://github.com/${OWNER}/${REPO}.git" "pull/${NUMBER}/head"`
  then `git worktree add --detach "${TMP}/pr-${NUMBER}" "${HEAD_REF_OID}"`.
- Otherwise `gh repo clone "${OWNER}/${REPO}" "${TMP}/pr-${NUMBER}"`, then
  inside it run the same `git -c credential.helper=... fetch` as above (the
  clone does not keep gh's login) and
  `git checkout --detach "${HEAD_REF_OID}"`.
- If `${HEAD_REF_OID}` is missing after the fetch, the author pushed in the
  meantime: re-run step 1 and start again.
- Get the diff with `gh pr diff "${PR}"` and check that `gh pr view "${PR}"
  --json headRefOid` still matches, so the diff and the checkout are the
  same commit. If not, start again from step 1.

Use the session temp directory for `${TMP}` and remove the worktree / clone
when done (`git worktree remove --force ...`).

### 3. Run ponytail-review

Load the `ponytail-review` skill and follow it on the diff from
`gh pr diff` (step 2) - not a local `base...head`, whose base may be stale
and pull in other people's commits. Read the surrounding code inside the
checkout from step 2. If the skill is not available, stop and tell the
user - this skill's value is that exact review standard, so don't
improvise a different one.

Keep from its report: the numbered findings in
**Must fix / Should fix / Nice to have**, each with What this is / Problem /
Fix / If we skip it, and the `Verdict:` / `Lean:` / `Not checked:` lines.

### 4. Map findings to the diff

GitHub accepts inline comments only on lines that are part of the PR diff
(added or context lines on the new side). For each finding:

- Its `path` and line range (`L40-52`) are inside a diff hunk -> inline
  comment. Use `line` = last line, plus `start_line` when it spans several
  lines, both with `side: "RIGHT"`.
- Otherwise (the problem is in an untouched caller, or the whole change)
  -> it stays in the review body only.

Prefix the group name in inline headings with its emoji: 📕 Must fix,
📒 Should fix, 📗 Nice to have. The body table uses plain group names, no
emojis.

Inline comment body: the finding number, group and title as a heading, then
its four parts unchanged, each label prefixed with its emoji (💡 What this
is, 🤔 Problem, 💊 Fix, 😱 If we skip it), e.g.

```markdown
**2. 📒 Should fix - Orders land on the wrong day**

- 💡 **What this is:** ...
- 🤔 **Problem:** ...
- 💊 **Fix:** ...
- 😱 **If we skip it:** ...
```

Use a GitHub `suggestion` block only when the fix is a small replacement of
exactly the commented lines - it lets the author apply it in one click.

Review body:

```markdown
## Review

| # | Group      | Finding                    | Where                |
|---|------------|----------------------------|----------------------|
| 1 | Must fix   | Null user crashes checkout | inline `src/a.ts:12` |
| 3 | Should fix | Helper already exists      | see below            |

<full text of every finding that could not go inline>

📕 Verdict: ...
Lean: ...
Not checked: ...
```

Start the verdict line with an emoji for the most serious finding:
📕 any Must fix, 📒 Should fix (no Must fix), 📗 only Nice to have.

Leave out ponytail-review's `What this change does:` summary and its line
on what was checked - the author knows their change, and the review should
hold only findings and the verdict. No findings: the body is just
`## Review` and `✅ Looks good. Ship.`, with no inline comments.

### 5. Post one review

Build the payload with `jq` (it escapes Markdown safely) and post it in one
call - one review notifies the author once instead of once per comment:

```bash
gh api --method POST "repos/${OWNER}/${REPO}/pulls/${NUMBER}/reviews" \
  --input "${TMP}/review.json"
```

```json
{
  "commit_id": "<headRefOid>",
  "event": "COMMENT",
  "body": "<review body>",
  "comments": [
    {"path": "src/a.ts", "start_line": 10, "line": 12, "side": "RIGHT",
     "start_side": "RIGHT", "body": "..."}
  ]
}
```

Use `event: "COMMENT"` when there are findings: it never blocks the PR, and
the verdict line in the body tells the author what matters.

Approve only when everything is green: no findings **and** all PR checks
passed. Check right before posting:

```bash
gh pr checks "${PR}" --json name,bucket
```

Green means the list is non-empty and every `bucket` is `pass` or
`skipping` (the exit code is not enough: `cancel` still exits `0`). Green
and no findings -> ask the user once with the `question` tool before
posting `event: "APPROVE"` (an approval can satisfy branch protection and
let the PR merge); if they decline, post `COMMENT`. Not green with no
findings -> `COMMENT`, and add a line under `✅ Looks good.` naming the
checks that are not passing (or saying the PR has no checks). On your own
PR (`author.login` equals `gh api user --jq .login`) GitHub rejects
`APPROVE`: post `COMMENT` without asking. Never use `REQUEST_CHANGES`.

Right before the POST (after the checks and any confirmation), re-read
`gh pr view "${PR}" --json headRefOid`. If it is no longer
`${HEAD_REF_OID}`, the author pushed: start again from step 1 instead of
posting a review of old code.

If GitHub answers `422` (usually "line could not be resolved"), move the
comment(s) it names into the body and post again. If it does not say which
comment failed, move all inline comments into the body and post once more -
never lose a finding.

### 6. Report

Print the PR URL, the review URL (`html_url` from the response), the
verdict, and how many findings went inline vs. into the body. In dry-run,
print the full body and each inline comment with its `path:line` instead.
