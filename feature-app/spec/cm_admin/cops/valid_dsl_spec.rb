require "spec_helper"
require "rubocop-cm_admin"
require "rubocop/rspec/cop_helper"
require "rubocop/rspec/expect_offense"

# Regression net for false positives: a hand-written `cm_admin` block packing
# every valid-but-unusual pattern observed across real consumer apps (dre-api,
# uddhava-console, nadim-api, sci-backend, rr-academy, mynvax, bridge). Every
# CmAdmin cop — including ones added later — must produce zero offenses on it.
RSpec.describe "CmAdmin cops on valid real-world DSL" do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  let(:valid_dsl) do
    <<~RUBY
      cm_admin do
        sort column: "created_at", default_direction: "ASC", datatype: "string"

        cm_index do
          column :receipt_date, field_type: "badge"
          column :status, field_type: :enum, badge_class: {pending: "cm-badge-yellow", paid: "cm-badge-green"}
          filter %i[first_name last_name email], :search
          filter %i[single_col], :multi_select
          filter :status, "single_select"
          filter :bare_column
          sort column: "updated_at", display_name: "Updated", default_direction: :desc
          tab :active, "" do
            column :status
          end
        end

        cm_show do
          cm_section "Details" do
            field :full_name, association_name: :student
            field :full_name, association_name: :coach
            if record.active?
              field :job_id
            else
              field :job_id
            end
          end
          cm_section "Job", dynamic_fields: ->(record, assoc) {
            if record.job.present?
              field :job_id
            else
              field :job_id
            end
          } do
          end
        end

        cm_new do
          step "One" do
            form_field :name, input_type: nil
            nested_form_field :items, display_type: :card, grid_column_count: 3
          end
        end

        custom_action name: :publish, display_type: :route, route_type: "member", verb: "patch"
        custom_action name: :import, display_type: :form_modal, display_if: ->(o) { filter o.pending } do
          form do
            form_field :file, input_type: :custom_string
          end
          on_submit do
            post = ::Post.find(params[:id])
            sort post.comments
            field :draft
            post
          end
        end
        custom_action(**action_options)
        bulk_action name: :archive do
          posts = ::Post.where(id: params[:ids])
          sort posts
          column :reviewed
          posts
        end
        bulk_action name: :report, display_type: :form_page do
          sort by_date
        end
      end
    RUBY
  end

  cop_classes = RuboCop::Cop::CmAdmin.constants.filter_map do |const_name|
    const = RuboCop::Cop::CmAdmin.const_get(const_name)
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
