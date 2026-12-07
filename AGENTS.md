# Neon Swarm Architect — Agent Instructions

Before exploring or modifying this repository, read `knowledge/index.yaml` first and open **only** the specific markdown files under `knowledge/` relevant to your current task.

- Keep `plugin.json` strictly limited to Antigravity schema-valid top-level fields.
- Keep `.agents/skills.json` pointing to `skills` (zero duplication between local workspace loading and `agy plugin install`).
- Ensure all shell scripts under `skills/swarm-prompt-architect/scripts/` remain POSIX/bash portable across both **macOS** and **Linux** (no Linux-only `flock` or GNU `date +%s%3N`).
- Run `node /Users/volpicel/AGY/neon-christmas/scripts/validate-plugin.mjs .` before committing or releasing.
