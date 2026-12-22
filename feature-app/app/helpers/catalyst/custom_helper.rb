module Catalyst
  module CustomHelper
    def select_options_for_ct_role(_ = nil, _ = nil)
      ::Catalyst::Role.pluck(:name, :id)
    end

    def select_options_for_user(_ = nil, _ = nil)
      ::User.all.map { |user| [user.full_name, user.id] }
    end

    def select_options_for_leave_type(_ = nil, _ = nil)
      ::LeaveType.order(:name).pluck(:name, :id)
    end

    def select_options_for_active_leave_type(_ = nil, _ = nil)
      ::LeaveType.active.order(:name).pluck(:name, :id)
    end

    def all_constant_types_option(_ = nil, _ = nil)
      ::CONSTANT_TYPES.map { |constant_type| [constant_type.to_s.titleize, constant_type] }
    end

    def select_options_for_constant_parent(_ = nil, _ = nil)
      ::Constant.pluck(:name, :id)
    end

    def select_options_for_constant(_ = nil, _ = nil)
      ::Constant.order(:name).pluck(:name, :id)
    end

    ::CONSTANT_TYPES.each do |constant_type|
      define_method :"select_options_for_#{constant_type}" do |_ = nil, _ = nil|
        ::Constant.send(constant_type).order(:position, :name).map { |c| [c.name, c.id] }
      end
    end

    def select_options_for_demo_form_status(_ = nil, _ = nil)
      ::DemoForm.statuses.keys.map { |status| [status.to_s.titleize, status] }
    end

    def select_options_for_job_status(_ = nil, _ = nil)
      ::Job.statuses.keys.map { |status| [status.to_s.titleize, status] }
    end

    def select_options_for_job(_ = nil, _ = nil)
      ::Job.order(:title).pluck(:title, :id)
    end

    def select_options_for_open_job(_ = nil, _ = nil)
      ::Job.open.order(:title).pluck(:title, :id)
    end

    def select_options_for_user_form_status(_ = nil, _ = nil)
      ::UserForm.statuses.keys.map { |status| [status.to_s.titleize, status] }
    end

    def select_options_for_demo_form_default_status(_ = nil, _ = nil)
      ::DemoFormDefault.statuses.keys.map { |status| [status.to_s.titleize, status] }
    end

    def select_options_for_demo_form_default_filter_with_status(_ = nil, _ = nil)
      ::DemoFormDefaultFilterWith.statuses.keys.map { |status| [status.to_s.titleize, status] }
    end

    def select_options_for_is_active(_ = nil, _ = nil)
      [%w[Active true], %w[Inactive false]]
    end

    def select_options_for_blog_category(_ = nil, _ = nil)
      ::BlogCategory.order(:name).pluck(:name, :id)
    end

    def select_options_for_blog_post_status(_ = nil, _ = nil)
      ::BlogPost.statuses.keys.map { |status| [status.to_s.titleize, status] }
    end

    def blog_post_preview_link(record, _field_name)
      content_tag(:a, href: "#{Catalyst::Engine.mount_path}/blog_posts/#{record.id}/preview") do
        content_tag(:span, "Preview") +
          content_tag(:i, "", class: "fa-regular fa-eye", style: "margin-left: 5px;")
      end.html_safe
    end

    def job_apply_link(record, _field_name)
      return unless record.open?

      mount_path = Catalyst::Engine.mount_path
      apply_url = "#{mount_path}/job_applications/new?" + {
        associated_class: "job",
        associated_id: record.id,
        foreign_key: "job_id",
        referrer: "#{mount_path}/jobs/#{record.id}/job_applications"
      }.to_query
      render Catalyst::UI::Button::Component.new(label: "Apply", href: apply_url, variant: :secondary, data: {turbo_frame: "_top"})
    end

    def select_options_for_preference(_ = nil, _ = nil)
      [
        ["Option 1", "option_1"],
        ["Option 2", "option_2"],
        ["Option 3", "option_3"]
      ]
    end

    def select_options_for_credit_value(_ = nil, _ = nil)
      [["Full Day (1.0)", 1.0], ["Half Day (0.5)", 0.5]]
    end

    def select_options_for_tag_ids(_ = nil, _ = nil)
      [["Tag A", 1], ["Tag B", 2]]
    end

    def select_options_for_data_status(_ = nil, _ = nil)
      [["Draft", "draft"], ["Live", "live"]]
    end
  end
end
