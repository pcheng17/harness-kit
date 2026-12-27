# Review thread mechanics per platform

Fetch resolved and unresolved threads and all replies before classifying them. If the history is incomplete, stop before any writes. Only `code-review` resolves or reopens threads or posts new findings.

## Choose the review surface

Review on the code host that holds the selected PR/MR, with its project and number. For a bare number or a branch lookup, use the code host documented in `docs/agents/issue-tracker.md` or infer it from the Git remote; ask if ambiguous. Stay on that host for the whole run; report unavailable operations rather than switching hosts mid-review.

## GitHub

Resolution state (`isResolved`) is only exposed via GraphQL - the REST API doesn't carry it. Fetching and replying therefore use two different APIs.

**Who am I:**
```
gh api user --jq .login
```

**Fetch threads** (substitute the selected PR's owner, repo, and number):
```
gh api graphql -f query='
  query($owner:String!, $repo:String!, $number:Int!) {
    repository(owner:$owner, name:$repo) {
      pullRequest(number:$number) {
        reviewThreads(first: 100) {
          pageInfo { hasNextPage endCursor }
          nodes {
            id
            isResolved
            isOutdated
            path
            line
            originalLine
            comments(first: 50) {
              pageInfo { hasNextPage endCursor }
              nodes { databaseId author { login } body url createdAt diffHunk }
            }
          }
        }
      }
    }
  }' -f owner=<owner> -f repo=<repo> -F number=<pr-number>
```
Follow `pageInfo` to exhaustion. For more threads, add an `after: $cursor` argument and declare `$cursor: String` in the query. For more replies on a thread, query `node(id: $threadId) { ... on PullRequestReviewThread { comments(first: 50, after: $cursor) { pageInfo { hasNextPage endCursor } nodes { databaseId author { login } body url createdAt diffHunk } } } }` with `$threadId: ID!` and `$cursor: String`.

**Fetch the `review-pr` review bodies.** `review-pr` posts as the user or as a bot, so match the text that starts every review, not the login:
```
gh api --paginate repos/<owner>/<repo>/pulls/<pr-number>/reviews \
  --jq '.[] | select(.body | test("^(Partial a|A)utomated review by Claude and Codex")) | {submitted_at, commit_id, html_url, body}'
```
Reviews come oldest first. Use the last one that starts with `Automated review` and any `Partial automated review` after it, or every partial one if there is no full review. No output means the PR has no body findings.

**Reply to a thread** using the first comment's `databaseId`:
```
gh api repos/<owner>/<repo>/pulls/<pr-number>/comments/<databaseId>/replies -f body="Addressed in <commit-link>."
```

**New inline thread** on a changed line at the reviewed head (use `LEFT` for a removed line and `RIGHT` for an added line):
```
gh api repos/<owner>/<repo>/pulls/<pr-number>/comments \
  -f body='<finding>' -f commit_id='<head-sha>' -f path='<path>' -F line=<line> -f side='<LEFT-or-RIGHT>'
```

**Resolve a thread** using the GraphQL thread `id`, not its first comment's `databaseId`:
```
gh api graphql -f query='mutation($id: ID!) {
  resolveReviewThread(input: {threadId: $id}) { thread { id isResolved } }
}' -f id='<thread-id>'
```
To reopen, declare the same `$id` but use `unresolveReviewThread` and check that `isResolved` is false.

**Commit link format:** `https://github.com/<owner>/<repo>/commit/<sha>`

## GitLab

Unlike GitHub, resolution state and reply-in-place are both available through the plain REST API (via `glab api`) - no GraphQL needed.

**Who am I:**
```
glab api user --jq .username
```

**Fetch discussions** (each discussion is a thread; `resolvable`/`resolved` are per-note but consistent within a discussion):
```
glab api --paginate projects/:id/merge_requests/<mr-iid>/discussions
```
Use the selected MR's project ID. `:id` is shorthand only when the checkout is that project. Filter to discussions where `.notes[0].resolvable == true` (non-resolvable notes are plain comments, not review threads). Keep all notes and read the first note's position, when present, as anchor metadata.

**Reply to a thread:**
```
glab api projects/:id/merge_requests/<mr-iid>/discussions/<discussion-id>/notes -f body="Addressed in <commit-link>."
```

**New inline thread**: POST to `projects/:id/merge_requests/<mr-iid>/discussions` with JSON (`glab api --method POST ... --input -`). Set `body` and `position` with `position_type: "text"`, `base_sha`, `start_sha`, and `head_sha` from the reviewed MR's `diff_refs`, and both `old_path` and `new_path`. Set `new_line` for an added line or `old_line` for a removed line.

**Resolve or reopen a thread** (`resolved=false` to reopen):
```
glab api --method PUT projects/:id/merge_requests/<mr-iid>/discussions/<discussion-id> -F resolved=true
```

**Commit link format:** `https://<host>/<namespace>/<project>/-/commit/<sha>`

## Detecting a fix marker

A fix marker is a standalone `Addressed in <commit link>.` reply from Phase B of [SKILL.md](SKILL.md). Accept platform Markdown formatting of the link, including autolinks and labeled links to a commit. A SHA or commit URL cited in a review comment or longer reply is not a marker. Both agents can share a login, so classify by message content and chronological order.
