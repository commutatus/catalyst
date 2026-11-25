module CmAdmin
  module Job
    extend ActiveSupport::Concern

    STATUS_TAG_COLOR = {draft: "cm-badge-yellow", open: "cm-badge-green", closed: "cm-badge-gray"}.freeze

    included do
      cm_admin do
        actions only: []
        icon_name "fa-regular fa-briefcase"
        description "Job listings with a set of questions that applicants answer when applying."

        cm_index do
          page_title "Jobs"

          eager_load_associations %i[job_questions job_applications]

          filter %i[title], :search, placeholder: "Search"
          filter :status, :multi_select, helper_method: :select_options_for_job_status

          column :title
          column :status, field_type: :badge, badge_class: STATUS_TAG_COLOR
          column :questions_count, header: "Questions"
          column :applications_count, header: "Applications"
          column :created_at, field_type: :date, format: "%d %b, %Y"
          column :apply, field_type: :custom, helper_method: :job_apply_link, header: "", exportable: false
        end

        cm_show page_title: :title do
          tab :profile, "" do
            cm_show_section "Job Details" do
              field :title
              field :status, field_type: :badge, badge_class: STATUS_TAG_COLOR
              field :description, field_type: :text
            end

            cm_section "Questions", display_if: ->(job) { job.job_questions.present? } do
              nested_form_field :job_questions do
                field :question
                field :is_required
              end
            end
          end

          tab :applications, "job_applications", associated_model: :job_applications, layout_type: "cm_association_index",
            associated_model_name: "JobApplication" do
            column :user_full_name, header: "Applicant"
            column :created_at, field_type: :datetime, format: "%d %b, %Y %H:%M", header: "Applied At"
          end
        end

        cm_new page_title: "Add Job", page_description: "Enter the job details and the questions applicants should answer" do
          cm_section "Details" do
            form_field :title, input_type: :string, is_required: true
            form_field :description, input_type: :text
            form_field :status, input_type: :single_select, helper_method: :select_options_for_job_status, default_value: "draft"
            form_field :additional_file, input_type: :single_file_upload, is_required: true
          end
          cm_section "Questions" do
            nested_form_field :job_questions, submit_text: "+ Add Question" do
              form_field :question, input_type: :string
              form_field :question_type, input_type: :single_select, label: "Type",
                collection: [["Text", "text"], ["Rating", "rating"]],
                html_attrs: {data: {action: "change->fields#show",
                                    cm_visible_id: "rating_scale",
                                    cm_toggle_value: "rating"}}
              form_field :rating_scale, input_type: :integer, label: "Rating Scale",
                helper_text: "Highest rating value applicants can pick, e.g. 5",
                html_attrs: {data: {fields_target: "cmVisible"}}
              form_field :is_required, input_type: :check_box
            end
          end
        end

        cm_edit page_title: "Edit Job", page_description: "Update the job details and questions" do
          cm_section "Details" do
            form_field :title, input_type: :string, is_required: true
            form_field :description, input_type: :text
            form_field :status, input_type: :single_select, helper_method: :select_options_for_job_status
            form_field :additional_file, input_type: :single_file_upload, is_required: true
          end
          cm_section "Questions" do
            nested_form_field :job_questions, submit_text: "+ Add Question" do
              form_field :question, input_type: :string
              form_field :question_type, input_type: :single_select, label: "Type",
                collection: [["Text", "text"], ["Rating", "rating"]],
                html_attrs: {data: {action: "change->fields#show",
                                    cm_visible_id: "rating_scale",
                                    cm_toggle_value: "rating"}}
              form_field :rating_scale, input_type: :integer, label: "Rating Scale",
                helper_text: "Highest rating value applicants can pick, e.g. 5",
                html_attrs: {data: {fields_target: "cmVisible"}}
              form_field :is_required, input_type: :check_box
            end
          end
        end
      end
    end
  end
end
