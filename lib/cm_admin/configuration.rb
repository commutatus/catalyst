module CmAdmin
  class Configuration
    attr_accessor :layout, :included_models, :cm_admin_models, :enable_tracking, :project_name, :sidebar,
                  :email_template_settings

    def initialize
      @layout = 'admin'
      @included_models = []
      @cm_admin_models = []
      @enable_tracking = false
      @project_name = ''
      @sidebar = []
      @email_template_settings = {
        show_copyright: true,
        footer_content: nil
      }.with_indifferent_access
    end
  end
end
