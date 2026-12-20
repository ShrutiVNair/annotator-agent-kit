# Changelog

## 2026-12-21 (public version)

- Generalised for publication: the skill source is now set with `SKILLS_SRC` or `SKILLS_REPO_URL`
  (plus optional `SKILLS_REPO_REF`), and the skill list comes from `skills.manifest` instead of being
  hard-coded. No team repositories, documents or trackers are referenced.
- Added `check_token.sh` (reports the token variable by name only; warns on an API key or a
  git-tracked env file) and `.env.example`.
- `install.sh` now strips any `.env`-style file from installed skills and fails if a skill in the
  manifest is missing from the source.
- Added `docs/annotator-pipeline.md`.

## 2026-12-11 (internal version)

- First kit: six skills covering pipeline steps 2 to 7, an install script, README with install,
  token-safety and daily-tracking instructions.
- One step of the pipeline (an adversarial probe) was deliberately left out of the first release.
