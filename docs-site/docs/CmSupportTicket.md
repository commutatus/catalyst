# Role and Permission Management 🎭

## Overview

CmSupportTicket is a feature that allows users to create and manage support tickets within the application, which will get synced with the bridge system.


## Usage

### Adding migration

Run the following command to add necessary tables and columns

```bash
rails g cm_admin:add_cm_support_ticket
```

This Rake task generates three migration files
- One to create the cm_support_ticket table
- Second to create the cm_support_ticket_user table for assigning users
- Third to add created_by_name and email to cm_comment

### Initializer
Add the CmSupportTicket to zcm_admin.rb file

```ruby
CmAdmin.configure do |config|
  config.included_models = [
    # ... other models,
    CmSupportTicket
  ]
  config.sidebar = [
    # ... other items,
    { path: :cm_index_cm_support_ticket_path }
  ]
end
```

### Credentials

Make sure the project_key is added to the credentials file. Example format:

```yaml
bridge:
  project_key: your_project_key_here
```

