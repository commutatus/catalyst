---
title: Record History
sidebar_label: 🕰️ Record History
description: Show changes to associated records in a parent record's history timeline.
sidebar_position: 2
---

# Record History

`paper_trail_associations` adds the versions of associated records to the parent record's **History** page, so one timeline shows changes across the parent and its children.

## Quick example

```ruby title="app/models/application_record.rb"
class ApplicationRecord < ActiveRecord::Base
  include Catalyst::PaperTrailAssociations
  primary_abstract_class
end
```

```ruby title="app/models/production_order.rb"
has_paper_trail
paper_trail_associations :po_items, :attachments
```

## Setup

Add `Catalyst::PaperTrailAssociations` to your host app's `ApplicationRecord`:

```ruby
class ApplicationRecord < ActiveRecord::Base
  include Catalyst::PaperTrailAssociations
  primary_abstract_class
end
```

In the model that needs associated history, call `paper_trail_associations` with the associations to include:

```ruby
has_paper_trail
paper_trail_associations :po_items, :po_parts, :po_pieces, :release_orders, :ro_pieces, :attachments
```

Note:
- `has_paper_trail` must be added to the model as well.
- In the example above, the parent model has `has_many :po_items`, `PoItem` has `has_many :po_parts`, and so on.

Example associations:

```ruby
has_many :po_items, inverse_of: :production_order, dependent: :destroy
has_many :po_parts, through: :po_items
has_many :po_pieces, through: :po_parts
has_many :release_orders, dependent: :destroy
has_many :ro_pieces, through: :release_orders
has_many :attachments, as: :attachable, dependent: :destroy
```

## Related

- [Auditing](./auditing.md)
- [Views](../views/index.md): the `history` action
