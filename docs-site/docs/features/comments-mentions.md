---
title: Comments & Mentions
sidebar_label: 💬 Comments & Mentions
description: Add a comments tab with @mentions and email notifications to any show page.
sidebar_position: 4
---

# Comments & Mentions

`comments_tab` adds a **Comments** tab to a model's show page. Users write rich text comments (Lexxy) and `@mention` other users, who are notified by email.

## Quick example

```bash
rails g catalyst:add_comments_with_mentions
rails db:migrate
```

```ruby
class Order < ApplicationRecord
  has_many :comments, as: :commentable, dependent: :destroy, class_name: "Catalyst::Comment"
end
```

```ruby
catalyst do
  comments_tab mentions_model: ::User
end
```

## Setup

### 1. Generate Migrations

```bash
rails g catalyst:add_comments_with_mentions
rails db:migrate
```

Creates two tables:

- `ct_comments` - Stores comments
- `ct_user_mentions` - Tracks mentions

### 2. Set Up Commentable Model

Add the comments association to any model:

```ruby
class Order < ApplicationRecord
  has_many :comments, as: :commentable, dependent: :destroy, class_name: 'Catalyst::Comment'
end
```

### 3. Configure Comments Tab

```ruby
catalyst do
  comments_tab mentions_model: ::User

  index do
    column :id
    # other columns
  end
end
```

## Options

### `comments_tab` Options

| Option           | Type      | Required | Default | Description                                    |
| ---------------- | --------- | -------- | ------- | ---------------------------------------------- |
| `mentions_model` | `Class`   | **Yes**  | -       | The model class for @mentions (e.g., `::User`) |
| `position`       | `Integer` | No       | `1`     | Tab position on the show page                  |
| `default_scopes` | `Array`   | No       | `[]`    | Scopes to apply on mentions_model query        |
| `group_name`     | `String`  | No       | -       | Group the Comments tab under a dropdown menu   |

### Example with All Options

```ruby
comments_tab mentions_model: ::User, position: 2, default_scopes: %i[active verified]
```

## Display Name

This is used to display the name of the user in the comment and mentionable dropdown.

The system looks for `ct_display_name` on the mentionable model. Falls back to `full_name` if not defined.

```ruby
class User < ApplicationRecord
  def ct_display_name
    "#{first_name} #{last_name}"
  end
end
```

## How it works

Lexxy provides the @-mention functionality:

| Feature              | Description                                     |
| -------------------- | ----------------------------------------------- |
| **Trigger**          | Type `@` to open autocomplete dropdown          |
| **Remote Filtering** | Searches mentions_model from server as you type |
| **Space Support**    | Handles names with spaces (e.g., "John Doe")    |

When a user is mentioned:

1. Mention renders as a clickable link in the comment
2. `Catalyst::UserMention` record is created
3. Email notification sent (if not overridden)

## Models

### Catalyst::Comment

| Association   | Type        | Description                  |
| ------------- | ----------- | ---------------------------- |
| `commenter`   | Polymorphic | User who created the comment |
| `commentable` | Polymorphic | Model being commented on     |
| `content`     | Rich Text   | Comment content (ActionText) |

### Catalyst::UserMention

| Association   | Type        | Description                    |
| ------------- | ----------- | ------------------------------ |
| `mentioned`   | Polymorphic | User who was mentioned         |
| `mentionable` | Polymorphic | Comment containing the mention |

## Recipes

### Custom mention partial

Override `to_attachable_partial_path` to change how a mention renders inside a comment:

```ruby
class User < ApplicationRecord
  include Catalyst::ActionTextAttachable

  def to_attachable_partial_path
    "users/mentioned"  # renders app/views/users/_mentioned.html.slim
  end
end
```

Default partial path: `catalyst/main/mentioned`.

### Override email notifications

When a user is mentioned, `Catalyst::Customisation::UserMention#send_email_to_mentioned_user` (included in `Catalyst::UserMention`) sends an email with subject "💬 New Comment on Model-Name" and a link to the comment. To customize it, add a file at the concern's path in your app — it replaces the gem's default, which holds the shipped implementation:

```ruby
# app/models/concerns/catalyst/customisation/user_mention.rb (in your app)
module Catalyst
  module Customisation::UserMention
    def send_email_to_mentioned_user
      subject = "💬 New Comment on Task [#{mentionable.commentable.formatted_id}]"
      Catalyst.send_email(
        to: [mentioned.email, mentionable.commentable.assignees.map(&:email)].flatten.uniq,
        subject: subject,
        partial_file_path: 'catalyst/mailers/comments/mention_notification',
        partial_locals: { comment: mentionable },
        button_text: 'View Comments',
        button_link: mentionable.ct_link
      )
    end
  end
end
```

To disable email notifications entirely:

```ruby
# app/models/concerns/catalyst/customisation/user_mention.rb (in your app)
module Catalyst
  module Customisation::UserMention
    def send_email_to_mentioned_user
    end
  end
end
```

### Custom email template

Override the default partial in the host app:
`app/views/catalyst/mailers/comments/mention_notification.html.slim`

## Requirements

- **ActionText** must be installed
- **Current.user** must be set (used as commenter)
- **paper_trail** gem (both models include `has_paper_trail`)

## Related

- [Email](./email.md)
- [Rich text templates](../fields/rich-text-templates.md)
