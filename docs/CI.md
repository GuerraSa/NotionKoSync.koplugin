# CI: checks, rules, runners

How a change gets checked and reaches `main` (DECISIONS #1 to #7, and #9).

**Where checks run (DECISIONS #9):** on a runner on your own machine (`RUNNER`), on GitLab, or both; GitHub's machines are the fallback. When no CI can start for a pull request's head commit, run `scripts/checks.sh --install` (and `scripts/slow-checks.sh --install`, if any) in a fresh worktree of that commit (`git worktree add <scratch folder> <commit>`), so no installed dependency or build output carries over; exit 0 counts, and the pull request says which commit and that it ran locally. GitHub not starting a job shows as a failed `checks` job with no steps; its annotation says why (`gh api repos/GuerraSa/NotionKoSync.koplugin/check-runs/<id>/annotations --jq '.[].message'`). The `gh` commands need the GitHub CLI signed in as the repo's owner; in Claude Code, type them with `!` in front.

**This repo is public.** Its checks run on GitHub's machines. Never connect a runner on your own machine to it: anyone's pull request could run code there.

**This repo:** the `checks` workflow runs on GitHub's machines, and `.gitlab-ci.yml` runs the same script on GitLab (`frk4/NotionKoSync-koplugin`). It is public, so it never gets a runner on the owner's PC.

## What runs where

| What | Where | When |
|---|---|---|
| `scripts/checks.sh` (lint, typecheck, tests) | GitHub Actions, `checks.yml`: your own machine with `RUNNER` set, else GitHub's; skipped with `CHECKS_ON=gitlab` | every push, except docs-only ones |
| `scripts/checks.sh` | GitLab, once connected | every push |
| `scripts/slow-checks.sh`, if the project has one | GitHub with the rest; GitLab with `SLOW_ON=gitlab` | pushes that change code |
| GitLab's `ready` job | GitLab, if set up | every push: gives every commit a status a ruleset can require |

Usual times (fill in after the first runs, for `ci-watch` to spot a stuck step): `checks` job: _ min.

## Set up GitHub, once

1. The repo is public: skip the runner section below.
2. `scripts/setup-github.sh`: applies the ruleset in `.github/rulesets/main.json` to `main` (no deletion, no force push, pull requests only, no bypass). Run it again after changing that file: it updates the ruleset in place.
3. Optional, once GitLab is set up (below): add GitLab's status as required in the ruleset (`.github/rulesets/main.json`, the commented part in `scripts/setup-github.sh`). **Never require the `checks` job itself**: docs-only pushes skip it, and their pull requests would wait forever.

## A runner on your own machine

GitHub's machines count against the month's minutes. A **self-hosted runner** runs the same workflow on your PC, free, and GitHub shows the results as before (DECISIONS #6). On Windows it lives in **a WSL distro of its own, `ci-runner`**, so a job can't reach Windows, your other distros, their disks or their Docker:

- `/etc/wsl.conf` (`deploy/ci-runner/wsl.conf`) turns off Windows programs, the Windows drives and **systemd**. A distro running systemd clears, when it stops, the list every distro shares of which programs Linux can run, and with it the Windows one: your main distro then can't run `powershell.exe` or `wsl.exe` until `wsl -d <main distro> -u root -e systemctl restart systemd-binfmt`.
- The user `ci` has no `sudo`, and Docker is **rootless**, so a job can't become root.
- `ci-start.sh` (`deploy/ci-runner/`) starts Docker with `setsid -f` (started in the session that runs the script, containers lose their network when that session ends), then the runner, restarted if it stops, and stops the runner if Docker goes.

**Build it**, as root in `ci-runner` unless it says otherwise:

1. In PowerShell: `wsl --install Ubuntu-24.04 --name ci-runner --no-launch --web-download`. Its first start runs systemd: until step 5, run things with `wsl -d ci-runner …` in PowerShell, not from WSL.
2. `useradd -m -s /bin/bash ci`; copy in `deploy/ci-runner/wsl.conf` as `/etc/wsl.conf`; `systemctl mask systemd-binfmt.service`; `apt-get install uidmap dbus-user-session slirp4netns git curl ca-certificates unzip iptables`, plus what `scripts/checks.sh` needs that the workflow doesn't install (the workflow's `setup-*` steps bring Node, Python and Java). An Android project also needs `openjdk-17-jdk-headless` in that list (`sdkmanager` runs on Java) and the Android SDK, as `ci`: the command-line tools (developer.android.com, "Command line tools only") unzipped to `/home/ci/android-sdk/cmdline-tools/latest`, then, from its `bin/`, `./sdkmanager --licenses` and the platform and build-tools the project compiles against; without it every run fails with "SDK location not found".
3. Docker's apt repository for Ubuntu (`download.docker.com/linux/ubuntu`, `noble`), then `apt-get install docker-ce docker-ce-cli containerd.io docker-ce-rootless-extras docker-buildx-plugin docker-compose-plugin`.
4. Anything a job needs as root, once (browser libraries for Playwright: `npx playwright@<version> install-deps`).
5. In PowerShell: `wsl --terminate ci-runner`, then `wsl -d <main distro> -u root -e systemctl restart systemd-binfmt`. From now on `ci-runner` starts and stops without touching the main distro.
6. As `ci`: copy in `deploy/ci-runner/ci-start.sh` as `/home/ci/ci-start.sh` (`chmod 700`), download the runner (`github.com/actions/runner` releases, checksum from the release notes) into `~/actions-runner`, then
   `./config.sh --unattended --url https://github.com/GuerraSa/NotionKoSync.koplugin --token TOKEN --name <PC name>-ci --labels ci-runner --work _work`
   (the token from `gh api -X POST repos/GuerraSa/NotionKoSync.koplugin/actions/runners/registration-token --jq .token` in the main distro), and add `DOCKER_HOST=unix:///run/user/1000/docker.sock` and `XDG_RUNTIME_DIR=/run/user/1000` to `~/actions-runner/.env` (an Android project: `ANDROID_HOME=/home/ci/android-sdk` too).
7. Pick it: `gh variable set RUNNER --body ci-runner`.
8. Windows starts it when you sign in, in PowerShell:

```
$a = New-ScheduledTaskAction -Execute "wsl.exe" -Argument "-d ci-runner -u ci -e /home/ci/ci-start.sh"
$t = New-ScheduledTaskTrigger -AtLogOn -User $env:USERNAME
$s = New-ScheduledTaskSettingsSet -ExecutionTimeLimit 0 -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
Register-ScheduledTask -TaskName "CI runner (NotionKoSync.koplugin)" -Action $a -Trigger $t -Settings $s
```

A runner serves one repo. For a second repo on the same PC, register a second runner in its own folder (`~/actions-runner-<repo>`) and start it from a copy of `ci-start.sh`, or move the repos under a GitHub organization and register one runner for all of them.

- **Status:** `gh api repos/GuerraSa/NotionKoSync.koplugin/actions/runners --jq '.runners[] | .name + ": " + .status'`.
- **Back to GitHub's machines** (the PC will be off a while): `gh variable delete RUNNER`. A run waiting for an offline runner waits up to a day.
- **Logs:** in `ci-runner`, `~/runner-actions-runner.log` (the script's lines and the runner's output, UTC; one per runner folder) and `~/dockerd.log`; the runner's own in `~/actions-runner/_diag/`.
- **Never use it on a public repo.**

## GitLab

GitLab's machines run the slow checks, several jobs at once (DECISIONS #7), and `scripts/checks.sh` on every push (DECISIONS #9). Needs a GitLab plan with compute minutes.

1. **A GitHub token for GitLab.** GitHub, *Settings → Developer settings → Personal access tokens → Tokens (classic)*: scopes `repo` and `admin:repo_hook`, expiring with the GitLab plan. It reaches every repo you have: paste it only into GitLab.
2. **Connect the repo.** On gitlab.com: *New project → Run CI/CD for external repository → GitHub*, paste the token, *Connect* beside the repo. GitLab mirrors it and adds a webhook on GitHub. Then *Settings → General → Visibility*: **Private**.
3. **Settings.** *Settings → Repository → Mirroring repositories*: "Trigger pipelines for mirror updates" on. *Settings → CI/CD → General pipelines*: timeout 60 minutes or more. *Settings → Integrations → GitHub*: **Static status check names** on (off, the status's name has the branch in it, and a required check never passes).
4. **The first run:** *Build → Pipelines → Run pipeline* on `main`. Then push a branch: a pipeline starts within a few minutes (GitLab pulls a mirror at most about every 5 minutes).
5. **Its status on GitHub:** `gh api repos/GuerraSa/NotionKoSync.koplugin/commits/main/status --jq '.statuses[] | [.context, .state] | @tsv'`. Note the name of GitLab's (often `ci/gitlab/gitlab.com`) for the ruleset.
6. **Switch:** `gh variable set SLOW_ON --body gitlab`. From the next push GitHub skips the slow checks, and `ci-watch` waits for GitLab's status. GitLab runs `scripts/checks.sh` from its first pipeline: once it passes there, `gh variable set CHECKS_ON --body gitlab` stops GitHub's duplicate run. First set `default: image:` in `.gitlab-ci.yml` to one with the project's tools (node:24 has no pip and no Java).
7. **Require it** (optional): add GitLab's status to the ruleset (`scripts/setup-github.sh`). Then nothing merges until GitLab passes.

A job showing **Waiting for resource** waits for the same job of an older run on its branch; past 15 minutes that one is probably stuck: cancel it from its page.

**To go back:** `gh variable delete SLOW_ON` and `gh variable delete CHECKS_ON`, and take GitLab's status out of the ruleset, or nothing can merge.
