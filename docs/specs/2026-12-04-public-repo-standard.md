# Public repository standard: protecting the default branch

Date: 2026-12-04
Status: approved 2026-12-04

## Goal

Give every public ModrichLabs repository the same protection for its default
branch, defined once, kept under version control, and applied by a script.
The rules guard against mistakes: a stray direct push, a force push, an
over-eager agent, an untested or unsigned change. They do not stop someone who
deliberately uses an admin-capable token (see Risks). Outside contributors
already lack write access.

## Scope

In: public repos ModrichLabs owns outright (`.github`, `codecheck-sandbox`,
`obsidian-timekeep-dataview-report`) and any created later.
Out: private repos; forks such as `CodeCheck` (a fork of
`Commonwealth-Bank-of-Australia/CodeCheck`), because the rules would turn every
upstream sync into a PR and block unsigned upstream commits (decided
2026-12-04); organisation-level rulesets (they need a paid plan); drift
reporting; auto-merge.

## Decisions

1. **Pull requests, no approvals, no bypass.** A solo maintainer cannot approve
   their own PR, so a required approval would only add a bypass click. Raise the
   count to 1 when a second maintainer joins.
2. **Merge commits only.** Keeps each Conventional Commit from the branch and
   works with signed commits. GitHub signs the merge commits it creates (web UI
   and `gh pr merge --merge`).
3. **One required check named `ci`.** Each repo's workflow ends in a job called
   `ci` that passes only when every other job passes. The ruleset stays the same
   everywhere; each repo decides what "passing" means. Branches need not stay up
   to date with `main` before merging. The `ci` job runs with `if: always()` and
   fails unless every entry in `needs.*.result` equals `success`: a job skipped
   because a dependency failed would otherwise report success. The workflow's
   `pull_request` trigger carries no `paths` or `branches` filters, or `ci`
   would never report and would block the PR.
4. **Signed commits required.** Outside contributors must sign. To keep an
   unsigned contribution, cherry-pick it onto a signed branch and credit the
   author with `Co-authored-by:`.
5. **A public `ModrichLabs/.github` repo holds the standard.** GitHub also serves
   its community files as defaults to repos that lack their own.

## The ruleset

One repository ruleset named `default-branch`, targeting `~DEFAULT_BRANCH`,
enforcement `active`, empty bypass list.

| Rule | Setting |
|---|---|
| `deletion` | on |
| `non_fast_forward` | on |
| `required_signatures` | on |
| `pull_request` | `required_approving_review_count` 0; `required_review_thread_resolution` true; `dismiss_stale_reviews_on_push`, `require_code_owner_review`, `require_last_push_approval` false; `allowed_merge_methods` `["merge"]` |
| `required_status_checks` | context `ci` with `integration_id` 15368 (GitHub Actions), so no other app can satisfy it; `strict_required_status_checks_policy` false |
| `code_scanning` | CodeQL; `security_alerts_threshold` `high_or_higher`, `alerts_threshold` `errors`. Added only when CodeQL default setup reports a non-empty `languages` list; otherwise the script warns and leaves it out |

Repo settings applied alongside: merge commits on, squash off, rebase off,
delete head branches after merge. Actions settings: default `GITHUB_TOKEN`
permissions `read`, workflows may not approve PRs (both already set on all
three repos; the script keeps new repos in line), and workflows must pin actions by
full commit SHA (`sha_pinning_required`), which enforces rollout step 1.

## The `.github` repo

```
README.md                    what the standard covers and how to apply it
STANDARD.md                  each rule and the reason for it
rulesets/default-branch.json the ruleset, as the REST API accepts it
scripts/apply                applies the ruleset and repo settings to one repo
CONTRIBUTING.md              default contributing guide, incl. commit signing
```

`scripts/apply OWNER/REPO` uses `gh api`. It creates the ruleset when none
named `default-branch` exists and updates it otherwise, so re-running it brings
a repo back to the standard. It finds the ruleset with `--paginate`, matching both the name and
`source_type == "Repository"`; the update uses PUT, which replaces the whole
rule list. It refuses to run unless the repo's `visibility` equals `public`.
It needs a classic token with `repo` scope, or a fine-grained token with
Administration: write and Metadata: read.

## Rolling out to a repo

A required `ci` check that never reports blocks every PR, so each repo follows
this order:

1. Add a CI workflow ending in a `ci` job, through a PR. Pin actions by commit
   SHA and grant `contents: read` only.
2. Confirm CodeQL default setup now analyses the repo (the workflow files give
   it the `actions` language at least). The `code_scanning` rule blocks merging
   when the required tool lacks a configuration.
3. Run `scripts/apply`.
4. Verify: a direct push to `main` gets rejected; a test PR shows `ci` and
   CodeQL as required and merges only by merge commit; a docs-only PR and a
   Dependabot PR both reach a mergeable state; the dynamic Dependabot and CodeQL
   workflows still run with SHA pinning enforced.
5. Where a repo has its own `CONTRIBUTING.md`, add the signing note to it
   (a repo's own file overrides the default).

## Break glass

With no bypass, a broken CodeQL run or a missing `ci` blocks every merge. The
owner recovers as admin: set the ruleset's `enforcement` to `disabled`
(`gh api -X PUT repos/OWNER/REPO/rulesets/ID -f enforcement=disabled`), fix the
cause, then re-run `scripts/apply`. Renaming the default branch also needs the
ruleset disabled first, because `non_fast_forward` blocks it even for admins.
STANDARD.md documents both.

## Risks

- If the 1Password SSH agent stays locked, no signed commit can land; this
  matches current practice.
- A classic token with `repo` scope can disable or delete the ruleset, and the
  everyday `gh` login holds exactly that (`gist, read:org, repo`), as does any
  agent on the machine that uses `gh`. Decided 2026-12-04: keep the classic
  token. The rules prevent accidents, not deliberate misuse of that token, which
  already controls every repo; STANDARD.md says so plainly. Moving everyday and
  agent tokens to fine-grained tokens without Administration would close this
  later without changing the ruleset.
- Commits a workflow pushes to a PR branch with `git push` carry no signature
  and block the merge. Bots that commit must use the API (GitHub signs those) or
  stay off PR branches. Dependabot's commits carry signatures.
- CodeQL default setup has never run on `CodeCheck` or
  `obsidian-timekeep-dataview-report`. Whether workflow files make it pick up
  the `actions` language, and whether it scans docs-only and Dependabot PRs,
  remains unverified; rollout steps 2 and 4 settle it per repo.

## Later

Immutable releases for `obsidian-timekeep-dataview-report`, the only public repo
with releases (v0.1.0 to v0.3.0). A general tag ruleset waits until more repos
publish releases.
