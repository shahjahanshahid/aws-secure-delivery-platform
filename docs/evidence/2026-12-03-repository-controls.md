# Evidence: Protected main branch and required docs check

- **Milestone / issue:** M0 / [#11](https://github.com/shahjahanshahid/aws-secure-delivery-platform/issues/11) (AC-07, AC-08)
- **Date (UTC):** 2026-12-03 (configuration and negative tests), 2026-12-12 (positive test)
- **Environment:** GitHub
- **Commits:** `f716560` (deliberate error), `3ea4f65` (fix)
- **PR or CI run:** [#32](https://github.com/shahjahanshahid/aws-secure-delivery-platform/pull/32)
- **Result:** pass

## What is being proven

A change reaches `main` only through a pull request whose required `markdownlint` check passes, and the repository owner cannot bypass that.

## Configuration in force

```text
$ gh api repos/shahjahanshahid/aws-secure-delivery-platform/rules/branches/main --jq ".[].type"
deletion
non_fast_forward
pull_request
required_status_checks
$ gh api repos/shahjahanshahid/aws-secure-delivery-platform/rulesets/25840191 --jq "{name, enforcement, bypass_actors, current_user_can_bypass}"
{"bypass_actors":[],"current_user_can_bypass":"never","enforcement":"active","name":"protect-main"}
$ gh api repos/shahjahanshahid/aws-secure-delivery-platform/actions/permissions/workflow
{"default_workflow_permissions":"read","can_approve_pull_request_reviews":false}
$ grep -n "uses:" .github/workflows/*.yml
17:      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
20:      - uses: DavidAnson/markdownlint-cli2-action@21c1be1b93ad9ed58fa840aacc3f279cde2a72ff # v24.2.0
```

The live ruleset matches [`protect-main.json`](../../.github/rulesets/protect-main.json). It has no bypass actors, so the rules apply to the owner too. The default workflow token is read-only, and both actions are pinned to full commit SHAs.

## Negative test: an invalid docs change cannot be merged

The first commit skipped a heading level on purpose. Expected: the check fails and names the file, line and rule, and every way of landing the change is refused, including with admin rights.

Actual (trimmed):

```text
$ gh pr checks
markdownlint    fail    9s
exit=1
$ gh run view <failed-run-id> --log-failed | grep MD001
##[error]README.md:24 MD001/heading-increment Heading levels should only increment by one level at a time [Expected: h3; Actual: h4]
$ gh pr view --json mergeStateStatus,mergeable --jq .
{"mergeStateStatus":"BLOCKED","mergeable":"MERGEABLE"}
$ gh pr merge --squash
X Pull request shahjahanshahid/aws-secure-delivery-platform#32 is not mergeable: the base branch policy prohibits the merge.
exit=1
$ gh pr merge --squash --admin
GraphQL: Repository rule violations found
Required status check "markdownlint" is failing.
exit=1
$ git push origin HEAD:main
remote: error: GH013: Repository rule violations found for refs/heads/main.
remote: - Required status check "markdownlint" is failing.
 ! [remote rejected] HEAD -> main (push declined due to repository rule violations)
exit=1
```

![Pull request merge box: the required markdownlint check failed and Squash and merge is disabled](img/2026-12-03-merge-blocked.png)

## Positive test: the fixed change passes

After the heading was fixed in `3ea4f65`:

```text
$ gh pr checks
markdownlint    pass    8s
exit=0
$ gh pr view --json mergeStateStatus,mergeable --jq .
{"mergeStateStatus":"CLEAN","mergeable":"MERGEABLE"}
```

This file reached `main` through that pull request's squash merge.

## Negative test: a passing commit still cannot be pushed directly

With the check passing, the same commit was pushed straight to `main`:

```text
$ git push origin HEAD:main
remote: error: GH013: Repository rule violations found for refs/heads/main.
remote: - When rebase merges are not allowed, merges must occur on the web.
 ! [remote rejected] HEAD -> main (push declined due to repository rule violations)
exit=1
```

The check rule no longer applied, so the pull request rule refused the push. GitHub matched the commit to the open pull request and treated the push as a command-line merge, while the ruleset allows only squash merges made on GitHub.

## Limitations

- Force push and branch deletion were not attempted, because a test that succeeded would damage `main`. They are covered by the active `non_fast_forward` and `deletion` rules above.
- No approvals are required. This is a single-maintainer repository; the ruleset requires a pull request and a passing check, not an independent review.
- Workflow logs and check history expire after 90 days on public repositories, so the output is copied here rather than linked.
