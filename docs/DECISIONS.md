# Decisions

One entry per choice of library, pattern or rule: what, *why*, and the *trade-off*. Newest last. Change a decision with a new entry that says which one it changes; never rewrite an old one.

The first entries come from the project template (`project-template`), with the reasons learned on not-notion. Keep them, or replace one with a new entry saying why.

**#1 — One command runs every check: `scripts/checks.sh`** (2026-12-24)
Lint, typecheck and tests run from one script. You, the `checks` agent, GitHub Actions and GitLab all call it, so a pass in one is a pass in all. A check's result is its exit code, never the end of its output.
*Why:* when CI and local runs used different commands, a check could pass on one and fail on the other, and agents guessed which command to run.
*Trade-off:* a project with unusual checks edits the script's list by hand.

**#2 — `main` takes pull requests only, from everyone** (2026-12-24)
A ruleset on `main`: no deletion, no force push, a pull request required, no bypass list, so the owner's own pushes and any agent's token go through a pull request too (`.github/rulesets/main.json`, applied by `scripts/setup-github.sh`).
*Why:* an agent's token acts as the owner, so only a rule with no bypass stops it from pushing to `main`.
*Trade-off:* even a one-line docs fix needs a pull request.

**#3 — Two reviews: ponytail-review before a pull request, `/code-review high` before merging** (2026-12-24)
`/ponytail:ponytail-review` checks the change is correct and lean before the pull request is opened; `/code-review high <PR>` hunts bugs before it's merged. Every real finding is fixed, and the pull request says what each found.
*Why:* on not-notion each caught bugs the other missed (a fix in one caller with the shared function still broken; a lock read from the wrong object).
*Trade-off:* a few minutes per pull request.

**#4 — At most 5 pull requests open at once** (2026-12-24)
Drafts included, all agents together. At 5, one is finished (merged, or closed with the owner's OK) before another is opened.
*Why:* sessions that end leave drafts open, and nobody remembers what they were for.
*Trade-off:* a task may wait for one in review.

**#5 — Docs-only pushes run no checks** (2026-12-24)
`checks.yml` skips a push that changes only `docs/` or Markdown (README.md excepted). A newer push to a branch cancels its older run.
*Why:* a note changes nothing the checks test, and CI minutes or a single local runner are limited.
*Trade-off:* don't mark the `checks` job as a required status: a docs-only pull request would wait forever for it. Require GitLab's `ready` status instead, which runs on every push (`docs/CI.md`).

**#6 — CI can run on the owner's machine, picked by a repo variable** (2026-12-24)
Jobs run on `${{ vars.RUNNER || 'ubuntu-latest' }}`: with `RUNNER` set, on a self-hosted runner in a WSL distro of its own, cut off from Windows and the other distros, with rootless Docker (`docs/CI.md`, `deploy/ci-runner/`). Without it, on GitHub's machines.
*Why:* GitHub's free minutes ran out within days on not-notion; the local runner costs nothing and keeps results on the pull request.
*Trade-off:* checks run only while the machine is on, one job at a time. Only for a private repo that only the owner and their agents push to: the runner runs whatever the workflow says.

**#7 — Slow checks can run on GitLab** (2026-12-24)
`scripts/slow-checks.sh` (browser tests, say) runs on GitLab's machines through "CI/CD for external repositories" when the GitHub repo variable `SLOW_ON=gitlab` is set; GitHub runs it otherwise. Each GitLab job runs once at a time per branch (`resource_group`).
*Why:* one local runner queued pull requests for hours when slow tests ran there too.
*Trade-off:* two CI files to keep in step, and a copy of the repo on GitLab.

**#8 — Notes for the next session: NEXT, a history file, and a report per chat** (2026-12-24)
`docs/chats/NEXT.md` says where things stand and what's next, in a few lines; what was merged goes in `docs/chats/history.md`, newest first; each chat ends with `docs/chats/YYYY-MM-DD-topic.md`: what was done, how it was checked, what went wrong, what's next.
*Why:* an agent starts each session knowing nothing; these are what it reads first.
*Trade-off:* a few minutes of writing per task.

**#9 — Checks run on the owner's machine or GitLab by default; a local run counts when no CI can start** (2026-12-24)
Changes #6 and #7. A project sets up the runner on the owner's machine (`RUNNER`), GitLab (it runs `scripts/checks.sh` on every push; the GitHub variable `CHECKS_ON=gitlab` skips GitHub's duplicate run), or both; GitHub's machines are the fallback. When no CI can start for a pull request's head commit (GitHub didn't start the job, the runner is offline, GitLab isn't set up or didn't run), `scripts/checks.sh --install` exit 0 on the owner's machine, in a fresh worktree of that commit, counts as its CI result, with `scripts/slow-checks.sh --install` too if the project has one. The pull request says which commit and where it ran.
*Why:* GitHub stopped starting jobs on the owner's account (a failed payment or the spending limit), so pull requests waited on CI that never ran.
GitLab's job has no switch and no list of changed paths: a wrong variable or a missed folder there would leave a push with no checks anywhere and every status green.
*Trade-off:* GitLab also runs the checks on docs-only pushes, and on GitHub's too until `CHECKS_ON` is set; a local run is only as clean as the machine it ran on, and no status shows on the pull request: the pull request's text is the record. A required status in the ruleset still blocks the merge; take it out while no CI can run.

**#10 — Books, reading sessions and highlights are separate Notion databases** (2026-03-06)
Highlights link to the book; the page number goes on a session, which links to the book.
*Why:* to track a second reading and its progress without a second copy of the book (README).
*Trade-off:* three databases to set up, and the property names in `notion.lua` must match them exactly.

**#11 — The reader picks the book and the session; the choice is remembered by the file's content** (2026-03-06)
The plugin searches by title and shows a menu. The chosen Notion pages are saved in KOReader's settings under a partial MD5 of the book file.
*Why:* not written down; probably because titles in book files are often untidy, so an automatic match could pick the wrong book, and an MD5 survives a renamed file.
*Trade-off:* a new version of the same book file asks again. Changing how the keys are made (`not_book_`, `not_log_`) loses every saved link.

**#12 — `config.lua` is in the repo with placeholders** (2026-03-06)
The plugin loads its key and database IDs from `config.lua`. The one in git holds placeholders; `.gitignore` lists the file too, but that has no effect on a file git already tracks.
*Why:* not written down; probably so a download shows what to fill in.
*Trade-off:* a filled-in copy inside a git clone shows up as a change. Fill it in on the device, not in the clone.

**#13 — The Lua files keep Windows line endings** (2026-12-24)
`.gitattributes` covers only `*.sh`. The Lua files are stored with CRLF and stay that way.
*Why:* converting them would mark every line as changed for no gain; shell scripts need LF to run.
*Trade-off:* an editor that saves LF turns a small change into a whole-file one. Check the diff before a commit.

**#14 — The Lua tests run on Fengari, through `npx`** (2026-12-28)
`scripts/checks.sh` runs `tests/notion_test.lua` with `fengari-node-cli`, a Lua written in JavaScript. The test file has small fakes for `ssl.https`, `json` and `ltn12`, which only KOReader provides. It runs through `-e "dofile(...)"`: given the file as a script, Fengari 0.1.0 prints an error but still exits 0, so a failed test would pass.
*Why:* it needs only Node, which the syntax check already uses, both locally and in CI. No Lua to install.
*Trade-off:* Fengari is Lua 5.3, not LuaJIT, so a call to a library function that 5.1 lacks could pass here and fail on the device. The real JSON and network modules are not tested.
