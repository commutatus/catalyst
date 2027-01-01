require "catalyst/font_awesome"

module Catalyst::CssBundler
  PHONE_INPUT_IMAGES = %w[flags.webp flags@2x.webp globe.webp globe@2x.webp].freeze

  module_function

  def engine_root
    Catalyst::Engine.root.to_s
  end

  def output_dir
    Rails.root.join("app/assets/builds").to_s
  end

  def ensure_output_dir
    FileUtils.mkdir_p(File.join(output_dir, "catalyst"))
  end

  def npm_install!
    omit_dev = Rails.env.development? ? "" : " --omit=dev"
    system("npm install#{omit_dev}", chdir: engine_root) || raise("Catalyst `npm install` failed")
  end

  def copy_phone_input_images!
    target = File.join(output_dir, "catalyst/intl-tel-input")
    FileUtils.mkdir_p(target)
    FileUtils.cp(PHONE_INPUT_IMAGES.map { |image| File.join(engine_root, "node_modules/intl-tel-input/build/img", image) }, target)
  end

  def run_npm!(script, env: {})
    ensure_output_dir
    npm_install!
    copy_phone_input_images!
    Catalyst::FontAwesome.prepare!(output_dir)
    system(env, "npm run #{script}", chdir: engine_root) || raise("Catalyst `npm run #{script}` failed")
  end

  def sass_build_command
    mappings = [
      "#{engine_root}/app/assets/stylesheets/catalyst/application.css.scss:#{output_dir}/catalyst/application.css",
      "#{engine_root}/app/assets/stylesheets/catalyst/ct_session.css.scss:#{output_dir}/catalyst/ct_session.css",
      "#{Catalyst::FontAwesome.entry_path}:#{output_dir}/catalyst/fontawesome.css"
    ]

    host_stylesheet = Rails.root.join("app/assets/stylesheets/application.scss")
    mappings << "#{host_stylesheet}:#{output_dir}/application.css" if host_stylesheet.exist?

    Catalyst.config.layout_css_files.each do |css_file|
      input_path = "#{Rails.root}/app/assets/stylesheets/#{css_file}"
      output_name = File.basename(css_file, File.extname(css_file))
      mappings << "#{input_path}:#{output_dir}/#{output_name}.css"
    end

    node_load_path = ["--load-path=#{engine_root}/node_modules"]
    stylesheet_import_paths = Catalyst.config.stylesheet_import_paths.map { |path| "--load-path=#{path}" }

    flags = %w[
      --no-source-map
      --quiet-deps
      --silence-deprecation=color-functions
      --silence-deprecation=abs-percent
      --silence-deprecation=import
      --silence-deprecation=global-builtin
      --silence-deprecation=if-function
    ]

    (mappings + node_load_path + stylesheet_import_paths + flags).join(" ")
  end
end
