---
title: reCAPTCHA Extension
sidebar_label: 🛡️ reCAPTCHA Extension
description: Verify reCAPTCHA tokens on a GraphQL field or mutation.
sidebar_position: 5
doc_type: feature
---

# reCAPTCHA Extension

`CmGraphql::Extensions::RecaptchaExtension` verifies a reCAPTCHA Enterprise token sent with a mutation before it runs. It adds a required `recaptchaToken` argument to the mutation's `input` and calls `RecaptchaVerifier` against the Enterprise API.

## Quick example

```ruby
field :login,
      mutation: Mutations::Auth::Login,
      extensions: [
        CmGraphql::Extensions::RecaptchaExtension
      ]
```

```ruby
# With options
field :login,
      mutation: Mutations::Auth::Login,
      extensions: [
        { CmGraphql::Extensions::RecaptchaExtension => { action: "login", minimum_score: 0.5 } }
      ]
```

```graphql
mutation Login {
  login(
    input: { email: "user@example.com", recaptchaToken: "recaptcha_token" }
  ) {
    accessToken
    expiresAt
  }
}
```

## Setup

Create a [reCAPTCHA Enterprise site](https://www.google.com/recaptcha/admin) and add the keys to your credentials:

```yaml
gcp:
  recaptcha_enterprise_project_id: "your_project_id"
  recaptcha_site_key: "your_site_key"
  recaptcha_api_key: "your_api_key"
```

To override the default score globally, set the constant in an initializer:

```ruby title="config/initializers/constants.rb"
RECAPTCHA_MINIMUM_SCORE = 0.5
```

## Options

| Option          | Description                                                                                           |
| --------------- | ----------------------------------------------------------------------------------------------------- |
| `action`        | The reCAPTCHA action name. Optional when it matches the field name (`login` above needs no `action`). |
| `minimum_score` | Minimum score to accept. Defaults to the `RECAPTCHA_MINIMUM_SCORE` constant.                          |

## How it works

- The extension adds a required `recaptchaToken: String` argument to the field's `input` type — clients always send it inside `input`.
- Before the mutation runs, the token is verified with the Enterprise API. The `action` defaults to the field name and must match the action the token was issued for.
- On failure (missing token, invalid token, action mismatch, low score, or unconfigured credentials) the mutation does not run and a `RecaptchaVerificationFailed` error is raised — an `unprocessable_entity` error with sub-code `recaptcha_verification_failed`.

## Related

- [List API](./list-api.md)
