pin "catalyst/application"
pin "catalyst/custom"
# Bootstrap 6 ships ESM only; the bundle includes its Floating UI and Vanilla Calendar Pro peer dependencies.
pin "bootstrap", to: "bootstrap.bundle.min.js", preload: true # 6.0.0-alpha.2
pin "vanilla-calendar-pro", to: "vanilla-calendar-pro.js" # 3.4.0
pin "lexxy", to: "lexxy.min.js" # 1.0.0, from the lexxy gem
pin "@rails/actiontext", to: "@rails--actiontext.js" # 8.1.100
pin "@rails/actioncable", to: "@rails--actioncable.js" # 8.1.100
pin "@rails/activestorage", to: "@rails--activestorage.js" # 8.1.100
pin "local-time", to: "local-time.es2017-esm.js" # from the local_time gem
pin "pako", to: "pako.js" # 2.1.0
pin "@hotwired/stimulus", to: "stimulus.min.js"
pin "@hotwired/stimulus-loading", to: "stimulus-loading.js"
pin "intl-tel-input", to: "intlTelInput.js"
pin "intl-tel-input-utils", to: "intlTelInput_25_3_1_utils.js"
pin "@hotwired/turbo", to: "@hotwired--turbo.js" # 8.0.4
pin "@hotwired/turbo-rails", to: "@hotwired--turbo-rails.js" # 8.0.4
pin "echarts", to: "echarts.min.js", preload: false # 6.0.0, loaded on demand by the chart controller
pin "motion/mini", to: "motion-mini.min.js" # motion 15.0.2, wrapped by catalyst/utils/motion
pin "turndown", to: "turndown.js" # 7.2.5
pin "@joplin/turndown-plugin-gfm", to: "@joplin--turndown-plugin-gfm.js" # 1.0.71

pin_all_from Catalyst::Engine.root.join("app/assets/javascripts/catalyst/modules"), under: "catalyst/modules"
pin_all_from Catalyst::Engine.root.join("app/assets/javascripts/catalyst/controllers"), under: "catalyst/controllers"
pin_all_from Catalyst::Engine.root.join("app/assets/javascripts/catalyst/utils"), under: "catalyst/utils"
pin_all_from Catalyst::Engine.root.join("app/assets/javascripts/catalyst/constants"), under: "catalyst/constants"
