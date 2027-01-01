---
title: Authentication & OTP
sidebar_label: 📲 Authentication & OTP
description: Built-in OTP and password sign-in for Catalyst, with email and WhatsApp delivery.
sidebar_position: 1
---

# Authentication & OTP

Catalyst ships OTP and password sign-in flows (a Devise strategy, sessions concern, OTP model, delivery providers and views) that you opt into from the initializer.

## Quick example

```ruby title="config/initializers/catalyst.rb"
Catalyst.configure do |config|
  config.auth_method = :otp       # or :password, :custom
end
```

```bash
rails g catalyst:add_otp_requests
rails db:migrate
```

Then update the User model, sessions controller and routes as described in [Setup](#setup).

## Setup

### 1. Choose the auth method in the initializer

```ruby
# config/initializers/catalyst.rb
Catalyst.configure do |config|
  config.auth_method = :otp          # or :password, :custom
  # ...other config
end
```

The gem registers its `CatalystAuthenticatable` Devise strategy and model module itself via `ActiveSupport::Reloader.to_prepare`, for every auth method other than `:custom` (where the host app provides its own). Registration is inert unless the user model declares `devise :catalyst_authenticatable`, so apps that don't use Catalyst's sign-in are unaffected.

### 2. Generate the OTP requests migration

```bash
rails g catalyst:add_otp_requests
rails db:migrate
```

This creates the `otp_requests` table with columns: `otp`, `email` (citext), `expired_at`, `status`, `verified_at`, `user_id` (optional foreign key), and timestamps. An index is added on `email`.

### 3. Update the User model

Add `has_many :otp_requests` to your User model:

```ruby
class User < ApplicationRecord
  has_many :otp_requests, dependent: :destroy, class_name: "Catalyst::OtpRequest"

  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable, :catalyst_authenticatable

  def can_access_admin_panel?
    true # or your own authorization logic
  end
end
```

The sign-in flow runs on `Catalyst::OtpRequest`'s class methods, which you can use for custom flows (invitations, signup verification, …) too:

- `Catalyst::OtpRequest.generate!(user:, delivery_channel:)` — generates a 6-digit OTP, creates the request, delivers it, and cancels any previous active requests. Pass `email:` instead of `user:` for flows without a user record. Raises `ActiveRecord::RecordInvalid` when the resend limit is hit.
- `Catalyst::OtpRequest.verify?(user:, otp:)` — validates the OTP against the latest active request. Accepts `email:` instead of `user:` for email-only flows. A code stops working after `config.otp_max_attempts` attempts.

### 4. Configure the sessions controller

The gem provides an `OtpSessions` concern that handles `validate_email`, `validate_credentials`, `validate_otp`, `validate_password`, `resend_otp`, and `sign_in_with_credentials`. Include it in your app's sessions controller:

```ruby
# app/controllers/users/sessions_controller.rb
module Users
  class SessionsController < Devise::SessionsController
    layout 'ct_session'
    helper Catalyst::ViewHelpers

    include Catalyst::OtpSessions

    # Add any custom actions or overrides here
    # e.g. reset_password_email, send_reset_password_email, update_password
  end
end
```

The concern provides `after_successful_sign_in` and `after_sign_in_redirect_path` as extension points for host apps to customize post-login behavior.

### 5. Configure routes

```ruby
# config/routes.rb
Rails.application.routes.draw do
  devise_for :users, controllers: {
    sessions: 'users/sessions',
    passwords: 'users/passwords'
  }

  devise_scope :user do
    post 'validate_email', to: 'users/sessions#validate_email'
    get 'sign_in_with_credentials', to: 'users/sessions#sign_in_with_credentials'
    post 'validate_credentials', to: 'users/sessions#validate_credentials'
    get 'resend_otp', to: 'users/sessions#resend_otp'
    get 'reset_password_email', to: 'users/sessions#reset_password_email'
    post 'send_reset_password_email', to: 'users/sessions#send_reset_password_email'
    post 'update_password', to: 'users/sessions#update_password'
  end

  mount Catalyst::Engine => '/catalyst'
end
```

## How it works

### Devise Strategy

The `CatalystAuthenticatable` strategy (`lib/devise/strategies/catalyst_authenticatable.rb`) intercepts the `validate_email` action:

1. Extracts the `identifier` from params (supports both `identifier` and legacy `email` param names)
2. Calls `Catalyst.config.user_lookup` to find the user
3. Checks `can_access_admin_panel?` on the user
4. On success:
   - For `:otp` — creates an OTP request (sends the code) and redirects to `sign_in_with_credentials`
   - For `:password` — redirects to `sign_in_with_credentials` (password entry page)
5. On failure — returns a generic error message

### Admin access

`can_access_admin_panel?` decides who can use the admin. Catalyst checks it when a user requests a code, when they sign in with a code or password, and on every request after that. When it returns `false`, sign-in is refused, and open sessions and remember-me cookies end on the next request.

- It runs on every signed-in request, so keep it cheap: read a column or a loaded association rather than calling another service.
- It applies wherever the app uses this Devise model, including pages outside the admin. If some users should sign in to your app but not to the admin, return `true` for them here and limit the admin with [roles](./roles.md).
- If your model overrides `active_for_authentication?`, combine your condition with `super`. Otherwise this check is skipped for open sessions.
- With `auth_method = :custom`, Catalyst doesn't load its Devise module, so add the check to your user model:

```ruby
def active_for_authentication?
  super && can_access_admin_panel?
end
```

### OTP Model

`Catalyst::OtpRequest` (`app/models/catalyst/otp_request.rb`) manages OTP lifecycle:

- **Statuses**: `created`, `verified`, `resent`, `time_out`, `cancelled`
- **Expiry**: 15 minutes by default (scoped via `active` and `timed_out`). Change it with [`otp_expiry`](../customization/configuration.md#otp_expiry)
- **Attempts**: 5 per code by default. Change it with [`otp_max_attempts`](../customization/configuration.md#otp_max_attempts)
- **Rate limiting**: Max 5 OTP requests per 30 seconds per user or email
- **Delivery**: `after_create` callback calls `Catalyst.send_otp` or `Catalyst.send_otp_email`

### Delivery Providers

- **`Catalyst::DeliveryProviders::Email`** — sends OTP via `Catalyst.send_email` using the `catalyst/mailers/otp/otp_email` partial
- **`Catalyst::DeliveryProviders::Gupshup`** — sends OTP via Gupshup WhatsApp API using configured templates

The `Catalyst.send_otp` method routes to the appropriate provider(s) based on `otp_delivery_channel` config.

## Options

The auth system supports three methods configured via `Catalyst.config.auth_method`:

| Method      | Flow                                                                            |
| ----------- | ------------------------------------------------------------------------------- |
| `:otp`      | User enters email or phone → receives OTP → enters OTP to sign in               |
| `:password` | User enters email or phone → enters password to sign in                         |
| `:custom`   | Host app provides its own flow — the gem's Devise strategy is not registered    |

OTP delivery can go through email, phone (WhatsApp via Gupshup), or both. See [Configuration](../customization/configuration.md) for all config options.

## Views

The gem provides these view templates:

- `app/views/users/sessions/new.html.slim` — login form (identifier input)
- `app/views/users/sessions/sign_in_with_credentials.html.slim` — OTP/password entry
- `app/views/users/sessions/_otp_sign_in.html.slim` — OTP input partial
- `app/views/users/sessions/_password_sign_in.html.slim` — password input partial
- `app/views/catalyst/mailers/otp/_otp_email.html.slim` — OTP email template

Host apps can override any of these by creating files at the same paths in the host app's `app/views/` directory.

## Recipes

### Send OTPs over WhatsApp (phone)

To deliver OTPs via phone (e.g. WhatsApp through Gupshup):

#### 1. Configure delivery channel and provider

```ruby
Catalyst.configure do |config|
  config.auth_method = :otp
  config.otp_delivery_channel = :phone_or_email  # or :phone
  config.otp_delivery_provider = :gupshup
end
```

When `otp_delivery_channel` is `:phone_or_email`, the login screen shows a **toggle** that lets the user switch between phone-based and email-based login:

- The form shows a **mobile number field** (with the country-code selector used across Catalyst) by default.
- A **"Use email instead"** link (styled like the "Forgot Password?" link) toggles to an email field; the link then becomes **"Use phone instead"** to switch back. The user can toggle between the two at any time before submitting.
- OTP delivery follows the chosen identifier — a phone number sends the OTP via the configured phone provider only, and an email sends it via email only. This is handled automatically by the Devise strategy and `OtpSessions` concern based on whether the identifier contains `@`.

#### 2. Add Gupshup credentials

```ruby
# config/credentials.yml.enc or rails credentials:edit
gupshup:
  api_key: "your_api_key"
  source_number: "your_sender_number"
  templates:
    otp: "your_gupshup_template_id"
```

#### 3. Ensure User model has `phone_number`

The Gupshup provider calls `user.phone_number` — your User model must have a `phone_number` attribute.

### Custom delivery providers

Pass any object that responds to `#deliver(user:, otp:, template:)`:

```ruby
class MySmsProvider
  def deliver(user:, otp:, template:)
    # your SMS sending logic
  end
end

config.otp_delivery_provider = MySmsProvider.new
```

### Custom user model

By default Catalyst uses the `User` model for authentication lookups, mentions, support tickets, and the history page. Override `user_class` with the model name or class:

```ruby
config.user_class = 'AdminUser'
# or
config.user_class = AdminUser
```

`user_class` is lazily constantized, so it can be set before the model is loaded or after a Rails code reload.

### Custom user lookup

The default `user_lookup` lambda resolves users against `config.user_class` by email first, then by phone number (trailing digits match). Override it for custom logic:

```ruby
config.user_lookup = lambda { |identifier|
  AdminUser.find_by(email: identifier.downcase) ||
    AdminUser.find_by(phone_number: identifier.gsub(/\D/, ''))
}
```

The lambda receives the raw `identifier` string from the login form (which accepts email or phone) and should return a User instance or `nil`.

### Run custom logic after OTP verification

Add `app/models/concerns/catalyst/customisation/otp_request.rb` to your app — it replaces the gem's default concern, which only defines no-op hooks — and override the `after_verified` hook to react when an OTP request is verified, e.g. mark the sign-in channel as verified on the user:

```ruby
module Catalyst
  module Customisation::OtpRequest
    def after_verified
      user&.mark_channel_verified(delivery_channel)
    end
  end
end
```

The hook runs on the verified `Catalyst::OtpRequest` for both user-keyed and email-keyed verification, and is skipped when verification fails. See [Model Customisation](../customization/model-customization.md) for all available hooks.

## Migrating from host-app files

If your host app previously had its own copies of these files, you can remove them — the gem registers its own. When upgrading to Catalyst 10, the `catalyst:upgrade` codemod removes items 1–3 itself; the rest remain manual.

### Files to remove from the host app

1. **`lib/devise/strategies/catalyst_authenticatable.rb`** — The gem now provides this at `lib/devise/strategies/catalyst_authenticatable.rb`, registered by the gem's engine.

2. **`lib/devise/models/catalyst_authenticatable.rb`** — The gem provides this at `lib/devise/models/catalyst_authenticatable.rb`.

3. **Devise module registration in `config/initializers/devise.rb`** — Remove the manual `Devise.add_module(:catalyst_authenticatable, ...)` block. The gem's engine initializer handles this automatically.

4. **OTP methods from User model concern** — If your User model had inline `create_otp_request`, `verify_otp?`, etc. (e.g. in an `Auth::User` concern), or an `include OtpAuthenticatable` line from the v9 setup, delete them — the concern is removed in Catalyst 10. Custom callers move to `Catalyst::OtpRequest.generate!` and `Catalyst::OtpRequest.verify?`.

5. **Session controller actions** — If your `Users::SessionsController` had `validate_email`, `validate_credentials`, `validate_otp`, `resend_otp`, `sign_in_with_credentials` methods, replace them with `include Catalyst::OtpSessions`. Keep only host-app-specific actions like `reset_password_email`, `send_reset_password_email`, `update_password`.

### What stays in the host app

- `Users::SessionsController` — slim controller that includes `Catalyst::OtpSessions` and adds password reset actions
- `Users::PasswordsController` — Devise password reset controller (the gem doesn't provide this)
- Routes — the devise scope routes must remain in the host app's `config/routes.rb`
- `User` model — must declare `devise :catalyst_authenticatable` and `has_many :otp_requests, class_name: "Catalyst::OtpRequest"`

## Related

- [Roles & Permissions](./roles.md)
- [Configuration](../customization/configuration.md)
- [Installation](../getting-started/installation.md)
