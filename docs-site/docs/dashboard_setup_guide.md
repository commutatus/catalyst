# CmAdmin Interactive Dashboard System

## Overview

The CmAdmin Interactive Dashboard System allows you to create fully interactive, namespaced dashboards with dynamic widgets. These dashboards can be global or associated with specific models and can be embedded in model views or other sections.

This guide will walk you through setting up and using the dashboard system in your CmAdmin application.

## Setup

### Database Setup

First, you need to run the migration to create the necessary tables:

```bash
rails db:migrate
```

## Creating Dashboards

### Global Dashboards

Global dashboards are not associated with any specific model and can be accessed directly:

dashboard "Admin Dashboard" do
  box "User Statistics" do
    metric value: -> { User.count }
    summary data: -> { User }
    chart "User Signups", type: :line, data: -> { User.group_by_day(:created_at).count }
    change_over_period -> { User }
  end

  box "Post Statistics" do
    chart "Posts by Category", type: :pie, data: -> { Post.group(:category).count }
    table "Recent Posts", data: -> { Post.order(created_at: :desc).limit(5) }
  end
end


# app/models/concerns/cm_admin/user.rb

module CmAdmin
  module User
    extend ActiveSupport::Concern
    included do
      cm_admin do
        actions only: []
        set_icon 'fa fa-user'
        cm_dashboard do
          dashboard "User Dashboard" do
            box "User Statistics" do
              metric value: :user_count
              summary data: :user_all
              chart "User Signups", type: :line, data: :user_group_by_day
              change_over_period :user_all
            end

            box "Post Statistics" do
              chart "Posts by Category", type: :pie, data: :post_group_by_category
              table "Recent Posts", data: :post_recent
            end
          end
        end
        cm_index do
          page_title 'User'

          filter %i[email first_name last_name], :search, placeholder: 'Search'
          filter :created_at, :date, placeholder: 'Created at'
          filter :updated_at, :date, placeholder: 'Updated at'

          sort_column :created_at
          sort_direction :desc

          column :full_name
          column :email
          column :cm_role_name, header: 'Role'
          column :created_at, field_type: :date, format: '%d %b, %Y'
          column :updated_at, field_type: :date, format: '%d %b, %Y', header: 'Last Updated At'
        end

        cm_show page_title: :full_name do
          tab :profile, '' do
            cm_show_section 'Dashboard' do
              box "User Statistics" do
                metric value :user_count
                summary data :user_all
                chart "User Signups", type: :line, data: :user_group_by_day
                change_over_period :user_all
              end

              box "Post Statistics" do
                chart "Posts by Category", type: :pie, data: :post_group_by_category
                table "Recent Posts", data: :post_recent
              end
            end
            cm_show_section 'User Details' do
              field :email
              field :first_name
              field :last_name
              field :cm_role_name, label: 'Role'
            end
            cm_show_section 'Log Details' do
              field :created_at, field_type: :date, format: '%d %b, %Y'
              field :updated_at, field_type: :date, format: '%d %b, %Y', label: 'Last Updated At'
            end
          end
        end

        cm_new page_title: 'Add User', page_description: 'Enter all details to add User' do
          cm_section 'Details' do
            form_field :email, input_type: :string
            form_field :first_name, input_type: :string
            form_field :last_name, input_type: :string
            form_field :cm_role_id, input_type: :single_select, helper_method: :select_options_for_cm_role,
                                    label: 'Role', placeholder: 'Select Role'
          end
        end

        cm_edit page_title: 'Edit User', page_description: 'Enter all details to edit User' do
          cm_section 'Details' do
            form_field :email, input_type: :string
            form_field :first_name, input_type: :string
            form_field :last_name, input_type: :string
            form_field :cm_role_id, input_type: :single_select, helper_method: :select_options_for_cm_role,
                                    label: 'Role', placeholder: 'Select Role'
          end
        end
      end
    end
  end
end