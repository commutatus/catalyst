module Catalyst
  module Admin::Profile
    extend ActiveSupport::Concern

    FORM = proc do
      section "User profile" do
        form_field :user_id, input_type: :single_select,
          fetch_config: {model: "User", scope_name: :task_assignment_options, title_method: :full_name}
        form_field :job_title, input_type: :string
        form_field :biography, input_type: :text
        form_field :birth_date, input_type: :date
        form_field :alternate_email, input_type: :email
        form_field :mobile_phone, input_type: :phone
        form_field :time_zone, input_type: :single_select, collection: ActiveSupport::TimeZone.all.map { |zone| [zone.to_s, zone.name] }
        form_field :avatar, input_type: :single_file_upload, image_preview: true
      end
    end

    included do
      catalyst do
        actions only: []
        icon_name "fa-regular fa-id-card"
        description "One profile per user, independent of project assignments."

        index do
          eager_load_associations [:user]
          filter [:job_title], :search, placeholder: "Search job titles"
          column :formatted_id
          column :user_full_name, header: "User"
          column :job_title
          column :alternate_email
          column :time_zone
        end
        show page_title: :user_full_name do
          tab :profile, "" do
            section "User profile" do
              field :formatted_id
              field :user_full_name, label: "User"
              field :job_title
              field :biography, field_type: :text
              field :birth_date, field_type: :date
              field :alternate_email, field_type: :link_to_email
              field :mobile_phone, field_type: :link_to_phone
              field :time_zone
              field :avatar, field_type: :image
            end
          end
        end
        new page_title: "Add Profile" do
          use_block Catalyst::Admin::Profile::FORM
        end
        edit page_title: "Edit Profile" do
          use_block Catalyst::Admin::Profile::FORM
        end
        destroy
      end
    end
  end
end
