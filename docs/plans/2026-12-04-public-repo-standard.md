# Plan: public repository standard

Spec: [docs/specs/2026-12-04-public-repo-standard.md](../specs/2026-12-04-public-repo-standard.md)

## Goal

Every public ModrichLabs repo carries the `default-branch` ruleset and the repo
and Actions settings from the spec, applied by `scripts/apply` from this repo.

## Architecture

- `rulesets/default-branch.json`: the ruleset body the REST API accepts, with
  the `code_scanning` rule included. The script removes that rule when CodeQL
  default setup reports no languages.
- `scripts/apply OWNER/REPO`: Bash, `set -euo pipefail`, uses `gh api` and `jq`.
  Steps: refuse unless `visibility == "public"` and not a fork; PATCH merge
  settings; PUT workflow token permissions; read the Actions policy and send it
  back with `sha_pinning_required: true` (skipped when Actions stay off); keep
  `code_scanning` only when default setup shows `configured` with languages;
  find the ruleset (`--paginate`, name `default-branch`,
  `source_type == "Repository"`); PUT or POST. Settings go before the ruleset so
  a partial run never leaves no working merge method.
- `test/apply.bats`: bats tests with a fake `gh` (`test/bin/gh`) on `PATH` that
  logs each call; each test writes its canned JSON into `$BATS_TEST_TMPDIR`.
- Every repo, this one included, gets `.github/workflows/ci.yml` ending in a
  `ci` job (`if: always()`, fails unless every `needs.*.result` equals
  `success`), actions pinned by full SHA, `permissions: contents: read`, no
  `paths` or `branches` filters on `pull_request`.

Work happens in worktrees under each repo's `.claude/worktrees/` (excluded
through `.git/info/exclude`). The owner merges every PR.

## Progress (resume here)

2026-12-04: PR #1 merged (stage 1 done). Pilot on `ModrichLabs/.github`:
task 2.1 done. Next: task 2.2, run `scripts/apply ModrichLabs/.github`, which
waits on the owner's go-ahead.

Pilot findings so far:
- Workflow files alone did NOT make CodeQL default setup scan `actions`: it
  stayed `configured` with `languages: []`. Fixed with
  `gh api -X PATCH repos/OWNER/REPO/code-scanning/default-setup -f state=configured -f 'languages[]=actions'`;
  first analysis succeeded with 0 alerts. `STANDARD.md` step 2 needs this
  correction (task 2.4); the other two repos need the same step.
- Still unverified: that `PUT actions/permissions` accepts
  `sha_pinning_required` (task 2.2 tests it).

## Tasks

### 1. Standard repo contents (branch `docs/spec-public-repo-standard`, continue on it)

- [x] 1.1 Add `rulesets/default-branch.json` matching the spec table exactly.
      Check: `jq -e '.rules | length == 6' rulesets/default-branch.json`.
- [x] 1.2 Write `test/apply.bats` first, covering: private repo refused (no
      write calls made); no CodeQL languages drops `code_scanning` and warns;
      CodeQL languages keep it; no existing ruleset POSTs; existing ruleset
      (on page 2 of results) PUTs to its id; a same-named ruleset with
      `source_type` "Organization" gets ignored; merge, Actions and SHA-pinning
      settings sent with the spec's values. Run
      `mise exec -- bats test/` (versions pinned in `mise.toml`) and watch each fail.
- [x] 1.3 Write `scripts/apply` until the tests pass; then
      `mise exec shellcheck@0.11.0 -- shellcheck scripts/apply`.
- [x] 1.4 Write `STANDARD.md`: each rule and its reason, the `ci` job pattern
      (with a copyable skeleton), rollout order, break-glass steps, the token
      decision stated plainly, the bot-commit rule.
- [x] 1.5 Write `README.md` (what the repo holds, how to run `scripts/apply`)
      and `CONTRIBUTING.md` (default guide: PRs only, signed commits with a
      link to GitHub's signing docs, the cherry-pick route for unsigned work).
- [x] 1.6 Add `.github/workflows/ci.yml` here: jobs `lint` (actionlint,
      shellcheck), `test` (bats), `validate` (`jq` on the ruleset), then `ci`.
- [x] 1.7 Run the full checks locally, `/code-review medium`, fix findings, open
      the PR. Owner merges.

### 2. Apply to `ModrichLabs/.github` (pilot)

- [x] 2.1 Confirm `ci` reported on the merged PR; check
      `gh api repos/ModrichLabs/.github/code-scanning/default-setup` (expect
      `actions`, or enable default setup first:
      `gh api -X PATCH .../code-scanning/default-setup -f state=configured`).
- [ ] 2.2 Owner runs `scripts/apply ModrichLabs/.github`.
- [ ] 2.3 Verify without pushing to `main`:
      `gh api repos/ModrichLabs/.github/rules/branches/main` lists all six
      rules; open a docs-only test PR, confirm `ci` and CodeQL show as required
      and only "Create a merge commit" appears; merge it.
- [ ] 2.4 Note results here; adjust the spec or script through a PR if anything
      surprised us.

### 3. Roll out to `codecheck-sandbox`

- [ ] 3.1 Worktree + branch `ci/add-ci-workflow`. Add `.github/workflows/ci.yml`:
      `test` (setup-go with `go-version-file: go.mod`; install ShellCheck
      0.11.0 so the shellcheck test runs instead of skipping;
      `go test ./...`), `vet` (`go vet ./...`), `fmt` (`test -z "$(gofmt -l .)"`),
      then `ci`. Confirm tests needing `/dev/kvm` skip cleanly on the runner.
- [ ] 3.2 Add the signing note to `CONTRIBUTING.md` under "Commits, versions
      and the changelog".
- [ ] 3.3 Review, PR, owner merges; then tasks 2.1 to 2.3 against this repo,
      plus: the next Dependabot PR reaches a mergeable state.

### 4. Roll out to `obsidian-timekeep-dataview-report`

- [ ] 4.1 Worktree + branch `ci/add-ci-workflow`. `ci.yml` with `lint`
      (actionlint), then `ci`. CodeQL needs the workflow file to find the
      `actions` language.
- [ ] 4.2 Add the signing note to `CONTRIBUTING.md`.
- [ ] 4.3 Review, PR, owner merges; then tasks 2.1 to 2.3 against this repo.

### 5. `CodeCheck` (a fork of `Commonwealth-Bank-of-Australia/CodeCheck`)

- [x] 5.1 Decided 2026-12-04: forks stay out of the standard. `STANDARD.md`
      (task 1.4) lists forks as exempt and gives the reason; `scripts/apply`
      refuses a repo whose `fork` equals `true` (add a test in task 1.2).

### 6. Finish

- [ ] 6.1 Update this plan's "Progress" section and tick boxes; record any rule the
      rollout changed in the spec through a PR.
