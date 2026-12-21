# annotator-agent-kit

Packaging that lets a team of freelance annotators install a set of Claude Code skills and run a
7-step coding-task pipeline on their own machines, with a token-safety design and a daily-tracking
routine built in.

## Context

At Deccan AI I led the starting phase of ProdSWE, a programme that produces long-horizon,
Harbor-format software-engineering tasks for evaluating coding agents. Tasks are written by
freelance annotators. This repo is a generalised, public version of the annotator kit I put
together for that programme in December 2026.

## Problem

The team already had the tools: six agent skills maintained by the team that check a task's
contract, run the oracle and no-op gates, grade the task against a quality rubric, benchmark it
with a coding agent, analyse the rollouts and assemble the artifact folder. What annotators did
not have was a way to get those skills onto their machines in one step, a clear order to run them
in, and rules for the subscription token several of the skills need. Without that, steps after
"build the task" fell back to the ML team, which turned it into a queue.

## What I built / my role

I **implemented the packaging**, working with Claude Code:

- **`install.sh`**: installs a list of skills from a local folder or a git repository into
  `~/.claude/skills`, replaces (never merges) each skill so stale files do not linger, strips any
  `.env`-style file from what it installs, and warns about missing prerequisites
  (Python version, Docker, Harbor, the `claude` CLI).
- **Token-safety rules** and **`check_token.sh`**, which confirms the token is available by
  printing only its variable name, and warns if an API key is set or the env file is tracked by git.
- **The README and the 7-step workflow**: which skill runs at which step, what "done" means at
  each step, and when to loop back.
- **Daily-tracking instructions**: what annotators update every day and where, so a lead can read
  the team's state from one tracker.
- **CHANGELOG** and an update path (`git pull && bash install.sh`).

I did **not** write the skills. They are maintained by the team and are not included here; this
repo only installs whatever skills you point it at.

## Architecture

```mermaid
flowchart LR
  subgraph Source["Skill source (yours, not in this repo)"]
    R[(git repo or<br/>local folder)]
  end
  M[skills.manifest] --> I
  R --> I[install.sh]
  I --> D["~/.claude/skills/&lt;skill&gt;"]
  I --> P{prerequisite checks<br/>python, docker, harbor, claude}
  I --> T[check_token.sh<br/>name only, never value]
  E[.env<br/>git-ignored] --> T
  D --> CC[Claude Code]
  CC --> PL[7-step pipeline<br/>see docs/annotator-pipeline.md]
```

The pipeline itself:

```mermaid
flowchart LR
  A[1 Pick proposal] --> B[2 Build + contract check] --> C[3 Gates] --> D[4 Rubric] --> E[5 Benchmark] --> F[6 Trial analysis] --> G[7 Artifacts + PR]
```

Steps 2, 3 and 7 use no model calls. Steps 4, 5 and 6 run on the annotator's Claude subscription
token. The full write-up, including why the order is fixed and how the token is protected, is in
[docs/annotator-pipeline.md](docs/annotator-pipeline.md).

## Stack

Bash, Claude Code skills, Docker, Harbor, Python 3.11+ (required by the skills, not by this repo).

## Results

- Internal kit built on 11 December 2026 as part of the ProdSWE starting phase, packaging six
  skills that cover pipeline steps 2 to 7.
- It moved the gates, rubric check, benchmark, trial analysis and artifact assembly onto the
  annotator's own machine, so the ML team reviews results instead of running every step.

## What I learned

- **Packaging is a product.** The skills worked before the kit existed; adoption depended on a
  one-command install, an order to run things in, and a short list of rules.
- **Credential rules must be backed by the tooling.** "Never paste the token" is easier to follow
  when nothing in the kit ever prints it, and when the installer removes token files a maintainer
  might have left inside a skill.
- **Leave steps out on purpose.** The first release shipped without one planned step (an
  adversarial probe) rather than with a half-ready one, and said so in the changelog.
- **Status needs a definition.** Asking for one update row per task per day, and one row per
  benchmark run whoever ran it, made the tracker usable for planning.

## Repo layout

```
annotator-agent-kit/
├── README.md
├── install.sh               installs skills listed in skills.manifest, checks prerequisites
├── check_token.sh           confirms the token by variable name only
├── skills.manifest.example  copy to skills.manifest and edit
├── .env.example             placeholder for CLAUDE_CODE_OAUTH_TOKEN
├── docs/
│   └── annotator-pipeline.md  the 7 steps, token-safety design, daily tracking
├── CHANGELOG.md
└── LICENSE
```

## How to run

```bash
cp skills.manifest.example skills.manifest      # list the skill folders you want
cp .env.example .env                             # then: claude setup-token, paste into .env

# from a local folder that has one sub-folder per skill
SKILLS_SRC=/path/to/your/skills bash install.sh

# or from a git repo, pinned to a ref
SKILLS_REPO_URL=git@github.com:your-org/your-skills.git SKILLS_REPO_REF=v1.2.0 bash install.sh

bash check_token.sh                              # prints the variable name, never the value
```

Other options (`SKILLS_DEST`, `SKILLS_SUBDIR`, `MIN_PYTHON`, `REQUIRED_TOOLS`) are listed at the top
of `install.sh`. Restart Claude Code after installing.

---

By [Shruti Vinod Nair](https://github.com/ShrutiVNair) · Portfolio: [shrutivnair.vercel.app](https://shrutivnair.vercel.app) · [LinkedIn](https://www.linkedin.com/in/shrutivnair/)
