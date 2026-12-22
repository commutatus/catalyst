require "spec_helper"
require "catalyst/cops/cops_helper"

# Regression net for false positives: a hand-written `catalyst` block packing
# every valid-but-unusual pattern observed across real consumer apps (dre-api,
# uddhava-console, nadim-api, sci-backend, rr-academy, mynvax, bridge). Every
# Catalyst cop — including ones added later — must produce zero offenses on it.
RSpec.describe "Catalyst cops on valid real-world DSL" do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  let(:valid_dsl) do
    <<~RUBY
      catalyst do
        actions only: []
        sort column: "created_at", default_direction: "ASC", datatype: "string"

        index do
          column :receipt_date, field_type: "badge"
          column :status, field_type: :enum, badge_class: {pending: "ct-badge-yellow", paid: "ct-badge-green"}
          filter %i[first_name last_name email], :search
          filter %i[single_col], :multi_select
          filter :status, "single_select"
          filter :bare_column
          sort column: "updated_at", display_name: "Updated", default_direction: :desc
          tab :active, "" do
            column :status
          end
        end

        show do
          section "Details" do
            field :full_name, association_name: :student
            field :full_name, association_name: :coach
            if record.active?
              field :job_id
            else
              field :job_id
            end
          end
          section "Job", dynamic: ->(record, assoc) { record.persisted? } do |record, assoc|
            if record.job.present?
              field :job_id
            else
              field :job_id
            end
          end
        end

        edit dynamic: true do |record, assoc|
          section "Details" do
            form_field :name
          end
        end

        new do
          step "One" do
            section "s" do
              form_field :name, input_type: nil
              nested_form_field :items, display_type: :card, grid_column_count: 3 do
                form_field :item_name
              end
            end
          end
        end

        index do
          custom_action name: :publish, display_type: :route, route_type: "member", verb: "patch"
          custom_action name: :import, display_type: :form_modal, verb: :post, display_if: ->(o) { filter o.pending } do
            form do
              section "" do
                form_field :file, input_type: :custom_string
              end
            end
            on_submit do
              post = ::Post.find(params[:id])
              sort post.comments
              field :draft
              post
            end
          end
          custom_action(**action_options)
          bulk_action name: :archive, display_type: :modal do
            posts = ::Post.where(id: params[:ids])
            sort posts
            column :reviewed
            posts
          end
          bulk_action name: :report, display_type: :form_modal do
            form do
              section "" do
                form_field :by_date
              end
            end
            on_submit do
              records = ::Post.where(id: params[:ids])
              records.update_all(archived: true)
            end
          end
        end
      end
    RUBY
  end

  cop_classes = RuboCop::Cop::Catalyst.constants.filter_map do |const_name|
    const = RuboCop::Cop::Catalyst.const_get(const_name)
    const if const.is_a?(Class) && const < RuboCop::Cop::Base
  end

  cop_classes.each do |cop_class|
    describe cop_class.cop_name do
      subject(:cop) { cop_class.new }

      it "produces no offenses" do
        expect_no_offenses(valid_dsl)
      end
    end
  end
end
