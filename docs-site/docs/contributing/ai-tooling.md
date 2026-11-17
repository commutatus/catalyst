---
title: AI Tooling
sidebar_label: 🤖 AI Tooling
description: Sync the project's AI rules and skills for Windsurf, Devin and Claude Code with cm-tools.
sidebar_position: 5
---

# AI Tooling

The repo's AI rules and skills come from [ai-workflow-config](https://github.com/commutatus/ai-workflow-config) and are synced with [cm-tools](https://github.com/commutatus/cm-tools). See the "AI rules and skills" section of `AGENTS.md` for how the generated copies are organised.

## Set up Windsurf

```bash
git rm -rf .windsurf/
brew tap commutatus/tools https://github.com/commutatus/homebrew-tools
brew install cm-tools
cd <repo-path>
rm .github/workflows/sync-windsurf-config.yml
cm-tools windsurf-sync -p rails
```

Commit the result and open a PR.

## Related

- [Local setup](./local-setup.md)
