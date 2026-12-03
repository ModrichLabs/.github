# Contributing to ModrichLabs projects

Thanks for helping. GitHub shows this guide for any ModrichLabs repository
without its own `CONTRIBUTING.md`; where a repo has one, follow that instead.

## Before you start

For anything beyond a small fix, open an issue first so we can agree the
approach before you write code.

## Pull requests

- Every change reaches the default branch through a pull request; nobody pushes
  to it directly, maintainers included.
- The `ci` check must pass, and review conversations need resolving, before a
  PR merges.
- Write commit messages as [Conventional Commits](https://www.conventionalcommits.org/)
  (`feat:`, `fix:`, `docs:` and so on).

## Signed commits

The default branch accepts only signed commits, and PRs merge with a merge
commit, so every commit in your PR needs a verified signature. GitHub explains
how to sign with SSH, GPG or S/MIME in
[About commit signature verification](https://docs.github.com/en/authentication/managing-commit-signature-verification/about-commit-signature-verification).

To sign commits you have already made on your branch:

```sh
git rebase --exec 'git commit --amend --no-edit -S' origin/main
git push --force-with-lease
```

If you can't sign, say so in the PR. A maintainer can carry your change over in
a signed commit that credits you with a `Co-authored-by:` line.

## Security issues

Report vulnerabilities privately through the repository's **Security** tab
("Report a vulnerability"), not in a public issue.
