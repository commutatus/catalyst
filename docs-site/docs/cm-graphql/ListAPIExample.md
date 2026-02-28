
# Ideal GraphQL Configuration

This guide shows the recommended setup for CM GraphQL using:

- **[EnumHelper](./EnumHelper.md)** for reusable enum types in sort inputs and filters
- **[PagingTypeHelper](./PagingTypeHelper.md)** for standardized list response types

> In all examples below, replace `ModelName` with the model where you want this implemented.

## 1) Define enum types using EnumHelper

Use `EnumHelper` for sort direction and model-specific sortable columns.

```ruby
module Types
  module Enums
    module Base
      SortDirection =  CmGraphql::Types::Enums::EnumHelper.enum_from_array(%w[asc desc], 'SortDirection')
    end

    module ModelName
      SortColumn = CmGraphql::Types::Enums::EnumHelper.enum_from_array(
        %w[id created_at updated_at],
        'ModelNameSortColumn'
      )
    end
  end
end
```

## 2) Define input types for filters, sort, and paging

```ruby
module Types
  module Inputs
    class ModelNameSort < Types::BaseInputObject
      argument :column, Types::Enums::ModelName::SortColumn, required: true
      argument :direction, Types::Enums::Base::SortDirection, required: true
    end

    class ModelNameFilter < Types::BaseInputObject
      # Add model-specific filter fields here
      # argument :name, String, required: false
    end
  end
end
```

`Types::Inputs::Base::Paging` is expected to be your shared paging input.

## 3) Define the list query using PagingTypeHelper

For list queries, use this structure:

```ruby
module Queries
  module ModelName
    class List < Queries::BaseQuery
      description 'list records on a model'

      argument :filters, Types::Inputs::ModelNameFilter, required: false
      argument :sort, Types::Inputs::ModelNameSort, required: false
      argument :pagination, Types::Inputs::Base::Paging, required: false

      type Types::PagingTypeHelper.paging_type_for_model(model: ::ModelName), null: true

      def resolve(filters: nil, pagination: nil, sort: nil)
        per_page = pagination&.per_page || DEFAULT_PER_PAGE
        page = pagination&.page_no || 1
        ::ModelName.filters(filters).order_by(sort&.column, sort&.direction).list(per_page, page)
      end
    end
  end
end
```

## 4) Add the query to your root `QueryType`

```ruby
module Types
  class QueryType < Types::BaseObject
    field :model_names,
      resolver: Queries::ModelName::List,
      description: 'List ModelName records'
  end
end
```