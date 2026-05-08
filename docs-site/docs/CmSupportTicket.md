# CmAdmin Support Ticket Management 🎫

## Overview

CmSupportTicket is a feature that allows users to create and manage support tickets within the application, which will get synced with the bridge system.


## Usage

As mentioned above, this feature two applications running in parallel.
App1 - Eg DRE - Running on port 3000
App2 - Eg Bridge - Running on port 3001

Bridge development setup:
- Create a project for DRE in the bridge application, where tasks can be created.
- Create a CmAdmin installation and associate the project.
- Once created, copy the project key and add it to the DRE credentials file. It will look like this:
  
  ```yaml
  cm_admin:
    project_access_key: PROJECT_KEY
  ```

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

For development set the project key in credentials file along with host_url

```yaml
cm_admin:
  project_access_key: your_project_key_here
```

For Staging and Production:
- Generate the project key in the bridge application and add it to the environment variable `BUNDLE_CM___GEMS__COMMUTATUS__COM`

Note: This environment variable is shared between both applications for bridge integration. The same production project key from Bridge will be used across both applications. Remember to update the corresponding staging key in the Staging Bridge environment when deploying to staging.


Note:
While running sidekiq, Run sidekiq on one application only, not on both. If we run in parallel, Jobs can run on other application and cause confusion. We need to fix this.


