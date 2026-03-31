---
name: github
description: >
  Fetches GitHub PR context — status, review decisions, inline review comments, and CI checks.
  Can also request reviewers and enable auto-merge. Use to get a structured picture of a PR
  before addressing review feedback or checking merge readiness. Accepts a PR number or branch
  name; defaults to the current branch.
user-invocable: true
argument-hint: '[PR number or branch name]'
---

# GitHub PR Context

Fetch full PR context for: **$ARGUMENTS**

## Resolve PR Number

If `$ARGUMENTS` is a number, use it as the PR number directly. Otherwise treat it as a
branch name. If `$ARGUMENTS` is empty, run this to get the current branch:

```bash
git branch --show-current
```

Resolve owner and repo from the git remote:

```bash
REPO=$(git remote get-url origin | sed 's/.*github.com[:/]\(.*\)\.git/\1/')
OWNER=$(echo $REPO | cut -d'/' -f1)
REPO_NAME=$(echo $REPO | cut -d'/' -f2)
```

Look up the PR number by branch name:

```bash
gql -e github -v owner=$OWNER -v name=$REPO_NAME -v branch="<branch>" \
  scripts/gql/queries/github/get-pr-by-branch.graphql
```

Extract the PR number from the result, then fetch full detail:

```bash
gql -e github -v owner=$OWNER -v name=$REPO_NAME -v number=<PR_NUMBER> \
  scripts/gql/queries/github/get-pr.graphql
```

## Parse and Present

Extract and display:

1. **Title & Status** — PR number, title, state (OPEN/MERGED/CLOSED), draft flag
2. **Review Decision** — overall decision (APPROVED / CHANGES_REQUESTED / REVIEW_REQUIRED)
3. **Pending Reviewers** — who has been requested but not yet reviewed
4. **Reviews** — each reviewer's verdict and any top-level review comment
5. **Inline Comments** — unresolved inline review comments grouped by file path
6. **General Comments** — conversation comments on the PR thread
7. **CI Status** — pass/fail/pending from the latest commit's status check rollup

## Output Format

```markdown
## PR #[number]: [Title]

**Status**: [state] | **Draft**: [yes/no] | **CI**: [PASS/FAIL/PENDING]
**Review Decision**: [APPROVED / CHANGES_REQUESTED / REVIEW_REQUIRED]
**Pending Review From**: [reviewer logins, or "none"]

### Reviews

- **[login]** — [APPROVED / CHANGES_REQUESTED / COMMENTED] ([date])
  [top-level review body if any]

### Inline Comments (Unresolved)

**[file path]** (line [N])

> [comment body]
> — [login]

### General Discussion

- **[login]** ([date]): [comment summary]
```

## Request Reviewers

To add reviewers to the PR, look up each user's node ID then call the mutation:

```bash
# Look up node ID for each reviewer login
USER_ID=$(gql -e github -v login=<login> \
  scripts/gql/queries/github/get-user-id.graphql | jq -r '.user.id')

# Request review (repeat -v userId for multiple reviewers)
gql -e github -v pullRequestId=<PR_NODE_ID> -v userIds=$USER_ID \
  scripts/gql/queries/github/request-reviewers.graphql
```

The PR node ID comes from the `id` field returned by `get-pr.graphql`.
For multiple reviewers, repeat `-v userIds=` for each one:

```bash
USER_ID_1=$(gql -e github -v login=<login1> \
  scripts/gql/queries/github/get-user-id.graphql | jq -r '.user.id')
USER_ID_2=$(gql -e github -v login=<login2> \
  scripts/gql/queries/github/get-user-id.graphql | jq -r '.user.id')

gql -e github -v pullRequestId=<PR_NODE_ID> \
  -v userIds=$USER_ID_1 -v userIds=$USER_ID_2 \
  scripts/gql/queries/github/request-reviewers.graphql
```

## Enable Auto-Merge

```bash
# SQUASH is the default merge method — use MERGE or REBASE if needed
gql -e github -v pullRequestId=<PR_NODE_ID> -v mergeMethod=SQUASH \
  scripts/gql/queries/github/enable-auto-merge.graphql
```

Auto-merge requires branch protection rules with required status checks enabled on the repo.
The `autoMergeRequest` field in `get-pr.graphql` shows whether it's already enabled.

## Ad-hoc Queries

If none of the existing query files cover what you need, write a query inline:

```bash
gql -e github "query { viewer { login } }"
```

Or write to a temp file for more complex queries:

```bash
cat > /tmp/github-query.graphql << 'GQL'
query GetPRChecks($owner: String!, $name: String!, $number: Int!) {
  repository(owner: $owner, name: $name) {
    pullRequest(number: $number) {
      commits(last: 1) {
        nodes {
          commit {
            checkSuites(first: 10) {
              nodes { conclusion status }
            }
          }
        }
      }
    }
  }
}
GQL

gql -e github -v owner=$OWNER -v name=$REPO_NAME -v number=<PR_NUMBER> /tmp/github-query.graphql
```

If a new query is broadly useful, add it permanently to `scripts/gql/queries/github/`.

## If PR Not Found

- Verify `$GITHUB_TOKEN` is set: `echo $GITHUB_TOKEN | head -c 5`
- Check the branch has been pushed: `git log origin/$(git branch --show-current) 2>&1`
- Confirm the repo remote points to GitHub: `git remote get-url origin`
