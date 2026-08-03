module CmAdminCssBundler
  module_function

  def engine_root
    CmAdmin::Engine.root.to_s
  end

  def output_dir
    Rails.root.join("app/assets/builds").to_s
  end

  def ensure_output_dir
    FileUtils.mkdir_p(File.join(output_dir, "cm_admin"))
  end

  def npm_install!
    system("npm install", chdir: engine_root) || raise("CM Admin `npm install` failed")
  end

  def run_npm!(script, env: {})
    ensure_output_dir
    npm_install!
    system(env, "npm run #{script}", chdir: engine_root) || raise("CM Admin `npm run #{script}` failed")
  end

  def sass_build_command
    mappings = [
      "#{engine_root}/app/assets/stylesheets/cm_admin/cm_admin.css.scss:#{output_dir}/cm_admin/cm_admin.css",
      "#{engine_root}/app/assets/stylesheets/cm_admin/cm_session.css.scss:#{output_dir}/cm_admin/cm_session.css",
      "#{Rails.root}/app/assets/stylesheets/application.scss:#{output_dir}/application.css"
    ]

    CmAdmin.config.layout_css_files.each do |css_file|
      input_path = "#{Rails.root}/app/assets/stylesheets/#{css_file}"
      output_name = File.basename(css_file, File.extname(css_file))
      mappings << "#{input_path}:#{output_dir}/#{output_name}.css"
    end

    node_load_path = ["--load-path=#{engine_root}/node_modules"]

    flags = %w[
      --no-source-map
      --quiet-deps
      --silence-deprecation=color-functions
      --silence-deprecation=abs-percent
      --silence-deprecation=import
      --silence-deprecation=global-builtin
      --silence-deprecation=if-function
    ]

    (mappings + node_load_path + flags).join(" ")
  end

  def tailwind_input
    File.join(engine_root, "app/assets/stylesheets/cm_admin/tailwind/application.css")
  end

  def tailwind_output
    File.join(output_dir, "cm_admin/tailwind.css")
  end

  def tailwind_build_command
    { "TW_INPUT" => tailwind_input, "TW_OUTPUT" => tailwind_output }
  end
end
