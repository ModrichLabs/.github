#!/usr/bin/env bats

bats_require_minimum_version 1.5.0

R=ModrichLabs/example

setup() {
  ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
  export PATH="$ROOT/test/bin:$PATH"
  export FIXTURES="$BATS_TEST_TMPDIR/fixtures" GH_LOG="$BATS_TEST_TMPDIR/gh.log"
  mkdir -p "$FIXTURES"
  : >"$GH_LOG"
  repo public false
  languages '["actions"]'
  fixture repos/$R/rulesets '[]'
  fixture repos/$R/actions/permissions '{"enabled":true,"allowed_actions":"all","sha_pinning_required":false}'
}

fixture() { printf '%s\n' "$2" >"$FIXTURES/GET_${1//\//_}.json"; }
repo() { fixture repos/$R "{\"full_name\":\"$R\",\"visibility\":\"$1\",\"fork\":$2}"; }
languages() { fixture repos/$R/code-scanning/default-setup "{\"state\":\"${2:-configured}\",\"languages\":$1}"; }
writes() { grep -v '^GET ' "$GH_LOG" || true; }
body_of() { grep "^$1 $2 " "$GH_LOG" | head -1 | cut -d' ' -f3-; }

apply() { run --separate-stderr "$ROOT/scripts/apply" "$@"; }

@test "needs exactly one OWNER/REPO argument" {
  apply
  [ "$status" -eq 2 ]
  apply not-a-repo
  [ "$status" -eq 2 ]
  [ -z "$(writes)" ]
}

@test "refuses a private repo without writing anything" {
  repo private false
  apply $R
  [ "$status" -eq 1 ]
  [[ "$stderr" == *"public repos only"* ]]
  [ -z "$(writes)" ]
}

@test "refuses a fork without writing anything" {
  repo public true
  apply $R
  [ "$status" -eq 1 ]
  [[ "$stderr" == *"fork"* ]]
  [ -z "$(writes)" ]
}

@test "creates the ruleset when none exists" {
  apply $R
  [ "$status" -eq 0 ]
  body="$(body_of POST repos/$R/rulesets)"
  [ -n "$body" ]
  [ "$(jq -r .name <<<"$body")" = default-branch ]
  [ "$(jq '.rules | length' <<<"$body")" -eq 6 ]
}

@test "sends the ruleset file unchanged when CodeQL has languages" {
  apply $R
  body="$(body_of POST repos/$R/rulesets)"
  diff <(jq -S . <<<"$body") <(jq -S . "$ROOT/rulesets/default-branch.json")
}

@test "drops the code scanning rule and warns when CodeQL has no languages" {
  languages '[]'
  apply $R
  [ "$status" -eq 0 ]
  [[ "$stderr" == *"code_scanning"* ]]
  body="$(body_of POST repos/$R/rulesets)"
  [ "$(jq '[.rules[].type] | index("code_scanning")' <<<"$body")" = null ]
  [ "$(jq '.rules | length' <<<"$body")" -eq 5 ]
}

@test "updates the existing repository ruleset, found across pages" {
  fixture repos/$R/rulesets '[{"id":7,"name":"other","source_type":"Repository"}]
[{"id":42,"name":"default-branch","source_type":"Repository"}]'
  apply $R
  [ "$status" -eq 0 ]
  grep -q "^GET repos/$R/rulesets (paginate)" "$GH_LOG"
  [ -n "$(body_of PUT repos/$R/rulesets/42)" ]
  run ! grep -q "^POST repos/$R/rulesets" "$GH_LOG"
}

@test "ignores a same-named organisation ruleset" {
  fixture repos/$R/rulesets '[{"id":9,"name":"default-branch","source_type":"Organization"}]'
  apply $R
  [ -n "$(body_of POST repos/$R/rulesets)" ]
  run ! grep -q "^PUT repos/$R/rulesets/9" "$GH_LOG"
}

@test "sets merge commits only and deletes merged branches" {
  apply $R
  body="$(body_of PATCH repos/$R)"
  [ "$(jq -c -S . <<<"$body")" = '{"allow_merge_commit":true,"allow_rebase_merge":false,"allow_squash_merge":false,"delete_branch_on_merge":true}' ]
}

@test "sets read-only workflow tokens that cannot approve PRs" {
  apply $R
  body="$(body_of PUT repos/$R/actions/permissions/workflow)"
  [ "$(jq -c -S . <<<"$body")" = '{"can_approve_pull_request_reviews":false,"default_workflow_permissions":"read"}' ]
}

@test "requires actions pinned by full commit SHA" {
  apply $R
  body="$(body_of PUT repos/$R/actions/permissions)"
  [ "$(jq -c -S . <<<"$body")" = '{"allowed_actions":"all","enabled":true,"sha_pinning_required":true}' ]
}

@test "keeps the repo's own Actions policy when requiring SHA pinning" {
  fixture repos/$R/actions/permissions '{"enabled":true,"allowed_actions":"selected","selected_actions_url":"x","sha_pinning_required":false}'
  apply $R
  body="$(body_of PUT repos/$R/actions/permissions)"
  [ "$(jq -c -S . <<<"$body")" = '{"allowed_actions":"selected","enabled":true,"sha_pinning_required":true}' ]
}

@test "leaves Actions switched off when the repo turned them off" {
  fixture repos/$R/actions/permissions '{"enabled":false}'
  apply $R
  [ "$status" -eq 0 ]
  run ! grep -q "^PUT repos/$R/actions/permissions " "$GH_LOG"
}

@test "drops the code scanning rule when CodeQL default setup is not configured" {
  languages '["actions"]' not-configured
  apply $R
  [ "$status" -eq 0 ]
  [[ "$stderr" == *"code_scanning"* ]]
  body="$(body_of POST repos/$R/rulesets)"
  [ "$(jq '[.rules[].type] | index("code_scanning")' <<<"$body")" = null ]
}

@test "applies the merge settings before the ruleset" {
  apply $R
  patch="$(grep -n "^PATCH repos/$R " "$GH_LOG" | cut -d: -f1)"
  post="$(grep -n "^POST repos/$R/rulesets " "$GH_LOG" | cut -d: -f1)"
  [ -n "$patch" ] && [ -n "$post" ]
  [ "$patch" -lt "$post" ]
}
