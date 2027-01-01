---
title: AI Tooling
sidebar_label: 🤖 AI Tooling
description: Sync the project's AI rules and skills for Devin and Claude Code with cm-tools.
sidebar_position: 5
---

# AI Tooling

The repo's AI rules and skills come from [ai-workflow-config](https://github.com/commutatus/ai-workflow-config) and are synced with [cm-tools](https://github.com/commutatus/cm-tools). See the "AI rules and skills" section of `AGENTS.md` for how the generated copies are organised.

## Sync the rules

Install `cm-tools`:

```bash
brew tap commutatus/tools https://github.com/commutatus/homebrew-tools
brew install cm-tools
```

Then sync both providers from the repo root, so the two copies stay identical:

```bash
cm-tools ai-config-sync --platform rails --provider devin
cm-tools ai-config-sync --platform rails --provider claude
```

Commit the result and open a PR. Add `--verify` to either command to check whether a sync is needed.

## Related

- [Local setup](./local-setup.md)
