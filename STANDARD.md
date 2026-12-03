# Public repository standard

Every public repository ModrichLabs owns outright protects its default branch
the same way. [`rulesets/default-branch.json`](rulesets/default-branch.json)
defines the rules and [`scripts/apply`](scripts/apply) applies them. The design
and its reasoning live in
[the spec](docs/specs/2026-12-04-public-repo-standard.md).

## What the standard protects against

Mistakes: a stray push straight to `main`, a force push that rewrites history,
an over-eager agent, a change that breaks the tests or arrives unsigned.

It does not stop someone who deliberately uses a token with admin rights over
the repo. A classic token with `repo` scope, such as the everyday `gh` login,
can switch the ruleset off. That token already controls every repo, so a thief
gains little by disabling the rules as well. Moving everyday and agent tokens to
fine-grained tokens without the Administration permission would close this gap
without changing the ruleset.

## The rules

The ruleset `default-branch` targets each repo's default branch, whatever its
name, and lets nobody bypass it, admins included.

| Rule | Why |
|---|---|
| Restrict deletions | Nobody deletes the default branch. |
| Block force pushes | History on the default branch never gets rewritten. |
| Require signed commits | Every commit proves who made it. |
| Require a pull request | Every change lands through a PR, with its checks. |
| Resolve conversations | Review comments get answered before merging. |
| Merge commits only | Keeps each commit from the branch, and GitHub signs the merge commit. Squash and rebase stay off. |
| Require the `ci` check | The repo's own checks pass before merging. Only GitHub Actions can report `ci`. |
| CodeQL results | New high or critical security alerts, or new code errors, block the merge. Left out until CodeQL analyses the repo. |

PRs need no approving review: GitHub never lets authors approve their own PRs,
so with one maintainer a required approval would only add a bypass click. Raise
`required_approving_review_count` to 1 when a second maintainer joins.

Branches need not stay up to date with `main` before merging; that would force a
rebase of every Dependabot PR whenever `main` moves.

### Settings applied alongside

- Merge commits on, squash and rebase off; head branches deleted after merge.
- Workflows get a read-only `GITHUB_TOKEN` by default and cannot approve PRs.
- Workflows must pin every action to a full commit SHA.

## Scope

Covered: public repos ModrichLabs owns outright, including this one.

Exempt:

- **Private repos.** `scripts/apply` refuses them.
- **Forks**, such as `CodeCheck`. The rules would turn every upstream sync into
  a PR and block any unsigned upstream commit. `scripts/apply` refuses them.

## The `ci` check

The ruleset requires one check called `ci`, so it stays the same in every repo
while each repo decides what passing means. Every covered repo carries
`.github/workflows/ci.yml` whose last job, `ci`, needs all the others:

```yaml
name: CI

on:
  pull_request:          # no paths or branches filters, or ci never reports
  push:
    branches: [main]

permissions:
  contents: read

jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
        with:
          persist-credentials: false
      - run: echo "the repo's own checks go here"

  ci:
    if: always()
    needs: [test]          # list every other job
    runs-on: ubuntu-latest
    steps:
      - env:
          RESULTS: ${{ join(needs.*.result, ' ') }}
        run: |
          for result in $RESULTS; do
            [ "$result" = success ] || { echo "A required job finished with: $result"; exit 1; }
          done
```

`if: always()` matters: when a job fails, GitHub skips the jobs that need it,
and a skipped job counts as passing.

Workflows must not push commits to PR branches with `git push`: those commits
carry no signature and block the merge. A bot that commits uses the API, which
GitHub signs. Dependabot's commits carry signatures already.

## Bringing a repo under the standard

A required check that never reports blocks every PR, so follow this order:

1. Add `.github/workflows/ci.yml` through a PR and merge it.
2. Check CodeQL analyses the repo:
   `gh api repos/OWNER/REPO/code-scanning/default-setup` should list at least
   one language. Workflow files give it `actions`. If default setup shows
   `not-configured`, turn it on in the repo's code security settings.
3. Run `scripts/apply OWNER/REPO`.
4. Check the result without pushing to `main`:
   `gh api repos/OWNER/REPO/rules/branches/main` lists the rules. Then open a
   small PR: `ci` and CodeQL should show as required, and the merge button
   should offer only "Create a merge commit".
5. If the repo has its own `CONTRIBUTING.md`, add the commit-signing note to it;
   a repo's own file replaces [the default](CONTRIBUTING.md).

Run `scripts/apply` again whenever the standard changes, to put back a setting
someone changed by hand, or after a run that stopped partway. It applies the
merge and Actions settings before the ruleset, so a partial run never leaves a
repo where no merge method works.

## Break glass

With no bypass, a broken CodeQL run or a missing `ci` check blocks every merge.
To recover, as an admin:

```sh
gh api --paginate repos/OWNER/REPO/rulesets \
  --jq '.[] | select(.name == "default-branch" and .source_type == "Repository") | .id'
gh api -X PUT repos/OWNER/REPO/rulesets/ID -f enforcement=disabled
# fix the cause, then:
scripts/apply OWNER/REPO
```

Renaming the default branch also needs the ruleset disabled first: the
force-push rule blocks a rename even for admins.
