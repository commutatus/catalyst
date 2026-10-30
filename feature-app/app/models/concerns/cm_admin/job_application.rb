module CmAdmin
  module JobApplication
    extend ActiveSupport::Concern

    included do
      cm_admin do
        actions only: %i[index show new create destroy]
        icon_name "fa-regular fa-file-user"
        description "Applications submitted for job listings along with the answers to each job question."

        cm_index do
          page_title "Job Applications"

          filter :job_id, :single_select, helper_method: :select_options_for_job
          filter :user_id, :single_select, helper_method: :select_options_for_user

          column :job_title, header: "Job"
          column :user_full_name, header: "Applicant"
          column :created_at, field_type: :datetime, format: "%d %b, %Y %H:%M", header: "Applied At"
        end

        cm_show page_title: :job_title do
          tab :profile, "" do
            cm_show_section "Application Details" do
              field :job_title, label: "Job"
              field :user_full_name, label: "Applicant"
              field :created_at, field_type: :datetime, format: "%d %b, %Y %H:%M", label: "Applied At"
            end

            cm_section "Answers" do
              nested_form_field :job_application_answers do
                field :question
                field :answer
              end
            end
          end
        end

        cm_new page_title: "Apply for Job", page_description: "Answer the questions in the job listing to apply" do
          cm_section "Job", dynamic_fields: lambda { |job_application, assoc_record|
            job_application.job ||= assoc_record if assoc_record.is_a?(::Job)
            job_application.build_answers_for_questions

            if job_application.job.present?
              form_field :job_id, input_type: :hidden, is_required: true, disabled: ->(_) { true }
            else
              form_field :job_id, input_type: :single_select, helper_method: :select_options_for_open_job, is_required: true,
                helper_text: "Select a job to load its questions"
            end

            form_field :job_title, input_type: :string, label: "Job", disabled: ->(_) { true }, display_if: ->(obj) { obj.job.present? }
            form_field :job_description, input_type: :text, disabled: ->(_) { true }, display_if: ->(obj) { obj.job.present? }
          }

          cm_section "Questions" do
            nested_form_field :job_application_answers, is_creatable: ->(_) { false }, is_deletable: ->(_) { false } do
              form_field :question, input_type: :text, disabled: ->(_) { true }
              form_field :answer, input_type: :text
              form_field :job_question_id, input_type: :hidden
            end
          end
        end
      end
    end
  end
end
