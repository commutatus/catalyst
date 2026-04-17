## Description
CM Admin supports tracking changes to associated models by specifying them in the `paper_trail_associations` configuration. This is particularly useful when you want to track changes to related models.


## Usage

In ApplicationRecord add the following line
`include CmAdmin::PaperTrailAssociations`

In the respective model, add the following line
```
  has_paper_trail
  paper_trail_associations :po_items, :po_parts, :po_pieces, :release_orders, :ro_pieces, :attachments
```

Note: 
- has_paper_trail will be already present.
- Eg here Model has_many po_items and PoItem has_many parts, PoPart has_many Pieces

In the model.

```
has_many :po_items, inverse_of: :production_order, dependent: :destroy
  has_many :po_parts, through: :po_items
  has_many :po_pieces, through: :po_parts
  has_many :release_orders, dependent: :destroy
  has_many :ro_pieces, through: :release_orders
  has_many :attachments, as: :attachable, dependent: :destroy

```