module CmAdmin
  class StaticController < ::ActionController::Base
    layout 'static'

    def dashboard; end

    def info
      ua = request.user_agent.to_s

      @ruby_version     = RUBY_VERSION
      @rails_version    = Rails.version
      @environment      = Rails.env
      @rack_version     = Rack.release
      @server_software  = request.env['SERVER_SOFTWARE'] || 'Unknown'
      @system_info = {
        hostname: `hostname`.strip,
        os: `uname -s`.strip,
        os_version: `uname -r`.strip,
        architecture: `uname -m`.strip,
        cpu_cores: Etc.nprocessors,
        cpu_name: `uname -p`.strip,
        user: Etc.getlogin,
        current_time: Time.now.utc
      }
      @ip_address       = request.remote_ip
      @browser_details = OpenStruct.new({
        name: case ua
              when /Chrome/ then 'Chrome'
              when /Firefox/ then 'Firefox'
              when /Safari/ then ua.include?('Chrome') ? 'Chrome' : 'Safari'
            when /Edge/ then 'Edge'
            when /MSIE|Trident/ then 'Internet Explorer'
            else 'Unknown'
            end,
        version: case ua
                 when /Chrome/ then ua.match(/Chrome\/([\d.]+)/)[1]
                 when /Firefox/ then ua.match(/Firefox\/([\d.]+)/)[1]
                 when /Safari/ then ua.include?('Chrome') ? ua.match(/Chrome\/([\d.]+)/)[1] : ua.match(/Version\/([\d.]+)/)[1]
                 when /Edge/ then ua.match(/Edge\/([\d.]+)/)[1]
                 when /MSIE|Trident/ then ua.match(/MSIE ([\d.]+)|rv:([\d.]+)/)[1]
                 else 'Unknown'
                 end,
        platform: case ua
                 when /Windows/i then 'Windows'
                 when /Macintosh/i then 'Mac'
                 when /Linux/i then 'Linux'
                 when /Android/i then 'Android'
                 when /iPhone|iPad/i then 'iOS'
                 else 'Unknown'
                end,
        user_agent: ua
      })
      @cm_admin_gem     =
        { name: 'cm-admin', version: CmAdmin::VERSION }
      @session_data     = session.to_h
      @current_user     = current_user&.attributes.select { |k, _| k.in?(['id', 'email', 'first_name', 'last_name', 'cm_role_id'])}
    end

    def index
      fallback_path = current_user.present? ? "#{CmAdmin::Engine.mount_path}/users" : '/users/sign_in'
      redirect_path = current_user&.cm_role&.default_redirect_path || fallback_path
      redirect_to redirect_path
    end

    def error_403; end
  end
end
