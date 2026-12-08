---
title: CM GraphQL
sidebar_label: 🕸️ CM GraphQL
description: Helper utilities for common GraphQL patterns — enums, paging types and a reCAPTCHA extension.
sidebar_position: 1
doc_type: index
slug: /graphql
---

# CM GraphQL

CM GraphQL is a companion library of helper utilities for common GraphQL patterns in Rails apps: building enums, paging types and reCAPTCHA-verified fields. Pair it with `rails generate catalyst:add_graphql`, which sets up the base input, enum and object types the helpers build on.

## Helpers

| Helper                                         | What it does                                                |
| ---------------------------------------------- | ----------------------------------------------------------- |
| [EnumHelper](./enum-helper.md)                 | Builds GraphQL enums from model enums or plain arrays.      |
| [PagingTypeHelper](./paging-type-helper.md)    | Builds a reusable pagination type for a model's list query. |
| [RecaptchaExtension](./recaptcha-extension.md) | Verifies reCAPTCHA tokens on a field or mutation.           |

## Guide

- [List API](./list-api.md) — the recommended setup for a list query: sort input, filter input and a paging type.
