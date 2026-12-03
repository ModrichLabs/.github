# ModrichLabs `.github`

Shared standards and default community files for ModrichLabs public
repositories.

- [`STANDARD.md`](STANDARD.md): how every public repo protects its default
  branch, and why.
- [`rulesets/default-branch.json`](rulesets/default-branch.json): the ruleset,
  in the form GitHub's REST API accepts.
- [`scripts/apply`](scripts/apply): applies the ruleset and the matching repo
  and Actions settings to one repo.
- [`CONTRIBUTING.md`](CONTRIBUTING.md): the contributing guide GitHub shows for
  any ModrichLabs repo without its own.

## Applying the standard

Read [Bringing a repo under the standard](STANDARD.md#bringing-a-repo-under-the-standard)
first: the repo needs a `ci` workflow before the rules go on.

```sh
scripts/apply ModrichLabs/REPO
```

The script needs `gh`, signed in with a token that can administer the repo, and
`jq`. It refuses private repos and forks, and running it again brings a repo
back to the standard.

## Developing

Tool versions live in [`mise.toml`](mise.toml).

```sh
mise install
mise exec -- bats test/
mise exec -- shellcheck scripts/apply test/bin/gh test/apply.bats
mise exec -- actionlint
```

The tests run `scripts/apply` against a fake `gh` (`test/bin/gh`) and never
touch GitHub.
