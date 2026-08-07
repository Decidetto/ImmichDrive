# Windows 10 fork maintenance

This fork keeps the upstream project intact and carries a small Windows 10 patch series on
the `win10` branch. The upstream source is `RyanEwen/ImmichDrive` branch `main`.

## Fork-specific changes

- Targets Windows 10 build 19041 while retaining Windows 11 support.
- Avoids assigning the Windows 11-only Mica backdrop on Windows 10.
- Uses an isolated `ImmichDrive.Win10` sideload package identity.
- Removes the inaccessible private promotional submodule and UI page.
- Protects the Immich API key with per-user Windows DPAPI.
- Provides reproducible build and least-privilege development-package installation helpers.

Keep these changes as a short, reviewable commit series. If upstream adopts one of them,
drop that commit during the next rebase instead of retaining a redundant patch.

## Automatic GitHub synchronization

`.github/workflows/sync-upstream.yml` runs every Tuesday at 04:37 UTC and can also be
started manually from the Actions tab.

The workflow:

1. Checks out `win10` with a read-only token.
2. Fetches and rebases onto `upstream/main`.
3. Builds an unsigned x64 MSIX on a GitHub-hosted Windows runner.
4. Passes the validated Git history to a separate write-enabled job.
5. Updates `win10` with `--force-with-lease` only if the branch has not changed meanwhile.

A rebase conflict, build failure, packaging failure, or concurrent branch update fails the
workflow and leaves `win10` untouched. No personal access token or repository secret is used.
Official GitHub actions are pinned to immutable commit SHAs.

Scheduled workflows run only from a repository's default branch. Therefore, after the first
`win10` push, set `win10` as the default branch of `Decidetto/ImmichDrive`. GitHub may disable
scheduled workflows in a public repository after 60 days without repository activity; re-enable
the workflow in the Actions tab if that happens.

GitHub references:

- [Scheduled workflow behavior](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#schedule)
- [Least-privilege `GITHUB_TOKEN` permissions](https://docs.github.com/en/actions/security-for-github-actions/security-guides/automatic-token-authentication#modifying-the-permissions-for-the-github_token)
- [Workflow concurrency](https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#concurrency)

## Local fallback

From a clean `win10` branch:

```powershell
.\scripts\sync-upstream.ps1
```

The script verifies the branch and remotes, updates the bounded recovery branch
`backup/win10-before-last-rebase`, rebases, and validates the unsigned MSIX. It does not push.
To publish the validated result in the same run:

```powershell
.\scripts\sync-upstream.ps1 -Push
```

If the rebase conflicts, either resolve each file and run `git rebase --continue`, or abandon
the attempt with `git rebase --abort`. If validation fails after a successful rebase, inspect
the failure before pushing; the recovery branch still points to the pre-rebase state.

## After an automatic rebase

The remote branch history changes because rebasing rewrites commit IDs. Before reconciling a
local clone, make sure it has no uncommitted work, fetch `origin`, and compare local `win10`
with `origin/win10`. Preserve any local-only work on a separate branch before resetting or
otherwise realigning the local branch. Do not blindly force-push a stale local branch.
