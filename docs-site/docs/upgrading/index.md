---
title: "Upgrade Guide"
sidebar_label: ⬆️ Upgrade Guide
description: "Per-version upgrade notes for Catalyst: breaking changes, migrations and checklists."
doc_type: index
---

# Upgrade Guide

This guide helps you upgrade between versions of Catalyst (formerly CM Admin). Each version has its own guide listing breaking changes, method renames, and migration steps.

A guide is published for every release that needs action from the host app, such as new generators or migrations, breaking or deprecated APIs, and configuration changes. Releases without a guide can be upgraded by bumping the gem version. When you skip several versions, apply each guide in order, oldest first. Every release, with or without a guide, is listed in the [Changelog](../release-notes/index.md).

## For AI Agents

- Before upgrading, read every guide between the app's current version and the target version, oldest first. [`releases.json`](https://docs.catalyst.betterplatforms.net/releases.json) lists every release. Entries that have a guide also include `upgrade_guide_url` and `requires_manual_intervention`.
- When a guide starts with a **Manual intervention required** notice, or `requires_manual_intervention` is `true`, don't apply that upgrade automatically. Summarize the steps for the user and get their confirmation before you run commands or change code.
- Major version upgrades always need the user's confirmation.

## Versions

- [v11.1.3](./v11.1.3.md)
- [v11.1.2](./v11.1.2.md)
- [v11.1.1](./v11.1.1.md)
- [v11.1.0](./v11.1.0.md)
- [v11.0.4](./v11.0.4.md)
- [v11.0.3](./v11.0.3.md)
- [v11.0.2](./v11.0.2.md)
- [v11.0.0](./v11.0.0.md)
- [v10.3.5](./v10.3.5.md)
- [v10.3.4](./v10.3.4.md)
- [v10.3.2](./v10.3.2.md)
- [v10.3.0](./v10.3.0.md)
- [v10.2.0](./v10.2.0.md)
- [v10.1.4](./v10.1.4.md)
- [v10.1.2](./v10.1.2.md)
- [v10.1.0](./v10.1.0.md)
- [v10.0.5](./v10.0.5.md)
- [v10.0.4](./v10.0.4.md)
- [v10.0.0](./v10.0.0.md)
- [v9.5.4](./v9.5.4.md)
- [v9.5.2](./v9.5.2.md)
- [v9.3.0](./v9.3.0.md)
- [v9.2.10](./v9.2.10.md)
- [v9.2.9](./v9.2.9.md)
- [v9.2.8](./v9.2.8.md)
- [v9.2.7](./v9.2.7.md)
- [v9.2.5](./v9.2.5.md)
- [v9.2.4](./v9.2.4.md)
- [v9.0.0](./v9.0.0.md)
- [v8.5.2](./v8.5.2.md)
- [v8.4.1](./v8.4.1.md)
- [v8.4.0](./v8.4.0.md)
- [v8.3.3](./v8.3.3.md)
- [v8.2.18](./v8.2.18.md)
- [v8.2.0](./v8.2.0.md)
- [v8.0.3](./v8.0.3.md)
- [v8.0.0](./v8.0.0.md)
