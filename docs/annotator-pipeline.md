# The 7-step annotator pipeline and the token-safety design

This page describes the workflow the kit was built for and the rules that keep a shared
subscription token out of places it should not be. It is written for anyone setting up a
similar kit for their own annotator team.

## Who runs what

The pipeline produces Harbor-format coding tasks: a folder with `task.toml`, `instruction.md`,
an `environment/` (Dockerfile plus the repository at the base commit), a `solution/` (the gold
change) and `tests/` (the verifier). Annotators are freelance engineers. Before the kit, most
checks after "build the task" were run by the ML team on the annotator's behalf, which made the
ML team a queue every task waited in. The kit moves steps 3 to 7 onto the annotator's own machine
so the ML team only reviews the result.

## The seven steps

```mermaid
flowchart TD
  S1[1. Pick and verify a proposal] --> S2[2. Build the task<br/>pass the contract check]
  S2 --> S3[3. Gates<br/>oracle = 1, no-op = 0]
  S3 -->|fail| S2
  S3 --> S4[4. Rubric check<br/>LLM-judged quality rubric]
  S4 -->|fail| S2
  S4 --> S5[5. Benchmark<br/>N agent runs, pass rate]
  S5 --> S6[6. Trial analysis<br/>why each run passed or failed]
  S6 -->|task's fault| S2
  S6 --> S7[7. Artifacts and submission<br/>artifact folder, PR, tracker update]
```

| Step | What the annotator does | What decides "done" | Tooling |
|---|---|---|---|
| 1. Pick and verify a proposal | Takes an open row from the proposals list, puts their name on it, checks that the repository builds and the proposed change is real. | Owner set; repository and change confirmed. | Tracker only. |
| 2. Build the task | Writes the instruction, the environment, the gold solution and the tests. | The deterministic contract checker reports no errors. | Contract-check skill (plain Python, no model calls). |
| 3. Gates | Runs the gold solution (oracle) and a do-nothing agent (no-op) through Harbor. | Oracle scores 1. No-op scores 0, with every fail-to-pass test failing and every pass-to-pass test passing. | Gates skill (Docker + Harbor, no token needed). |
| 4. Rubric check | Has a model grade the task against the programme's quality rubric, with the gate results attached as evidence. | Every criterion passes, or each failure has a written justification. | Rubric skill (Claude Code on the subscription token). |
| 5. Benchmark | Runs the coding agent on the task several times (for example 5 trials, 2 at a time). | Pass rate recorded; runs land in the agreed difficulty band. | Bench skill (Harbor + Claude Code agent). Can also be run by the ML team; either way it is logged. |
| 6. Trial analysis | Has a model read each rollout and say whether a failure was the agent's fault or the task's, and whether a pass was earned. | No rollout blames the task; or the task goes back to step 2. | Trial-analysis skill (Claude Code on the subscription token). |
| 7. Artifacts and submission | Assembles the artifact folder (results, logs, trajectories, analysis, rubric output), opens the PR, updates the tracker. | PR open, tracker row current. | Artifacts skill (no token needed). |

The loops back to step 2 matter as much as the forward path. A failed gate, a failed rubric
criterion or a rollout that fails because of the task (not the agent) sends the annotator back
to fix the task, bump its version and re-run from step 3.

### Why the order is fixed

- Steps 2 and 3 cost nothing in model usage. They catch the most common defects (bundle shape,
  a gold patch that does not apply, tests that pass on the untouched repo) before any token is spent.
- Step 4 runs before step 5 because a rubric failure usually means rewriting the instruction or
  the tests, which would invalidate any benchmark runs already done.
- Step 6 needs step 5's rollouts, and step 7 needs everything before it.

## Token-safety design

Steps 4, 5 and 6 call a model. Annotators run them on a Claude subscription token, not on an API
key. The kit treats that token as a credential that is easy to leak by accident, because the
tools write a lot of files (run folders, logs, artifact bundles) that end up in pull requests.

Rules the kit states and the scripts back up:

1. **Subscription token only, never an API key.** The skills read `CLAUDE_CODE_OAUTH_TOKEN`.
   `check_token.sh` warns if `ANTHROPIC_API_KEY` is set, because an API key bills per token
   and bypasses the subscription the team budgets for.
2. **One place for the token.** The shell profile or a git-ignored `.env` file, created with
   `claude setup-token`. `.env.example` ships with an empty value; `.gitignore` covers `.env`,
   `*.env` and `claude.env`.
3. **Check by name, never by value.** `check_token.sh` prints the variable name and where it
   was found. Nothing in the kit echoes the token, so a pasted terminal log is safe to share.
4. **Never into chat, commits, READMEs or run folders.** Annotators are told this directly,
   because the most likely leak is pasting a failing command (with the token inline) into a
   chat channel or a bug report.
5. **Installed skills never carry a token file.** `install.sh` deletes any `.env`-style file it
   finds inside a skill folder after copying, so a maintainer's local token cannot travel with
   the skills.
6. **A tracked env file is an incident.** `check_token.sh` warns if the env file is tracked by
   git, and the instruction is to remove it from the index and rotate the token, not just delete it.
7. **Models run inside containers.** The benchmark and analysis steps run the agent in a
   container and pass the token in through an env file, so it does not appear in process
   arguments or in the task folder.

## Daily tracking

The kit also fixes what "status" means so a lead can read the team's state from one tracker
instead of asking each person:

| Tab | One row per | Updated when |
|---|---|---|
| Tasks | task | status, stage, gate results or PR link changes |
| Updates | task per working day | every working day the task is active: what changed, blocker, next step |
| Benchmarks | benchmark run | after every run, including runs the ML team does for the annotator (marked with the route) |

Logging every benchmark run, whoever ran it, is what lets the team see total model usage per task
and spot tasks that are being re-benchmarked without a fix in between.
