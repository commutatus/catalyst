pin "cm_admin/application"
pin "cm_admin/custom"
pin "jquery", to: "https://ga.jspm.io/npm:jquery@3.6.0/dist/jquery.js", preload: true
# Bootstrap 6 ships ESM only; the bundle includes its Floating UI and Vanilla Calendar Pro peer dependencies.
# Upgrading? Recheck cm_admin/utils/datepicker_time_extension.js, which patches Bootstrap internals.
pin "bootstrap", to: "bootstrap.bundle.min.js", preload: true # 6.0.0-alpha.1
pin "lexxy", to: "lexxy.js" # 1.0.0
# Only for its time extension, which the Bootstrap bundle leaves out; keep at the version Bootstrap bundles.
pin "vanilla-calendar-pro", to: "vanilla-calendar-pro.js" # 3.4.0
pin "@rails/actiontext", to: "https://ga.jspm.io/npm:@rails/actiontext@8.1.100/app/assets/javascripts/actiontext.esm.js"
pin "@rails/actioncable", to: "https://ga.jspm.io/npm:@rails/actioncable@8.1.100/app/assets/javascripts/actioncable.esm.js"
pin "@rails/activestorage", to: "https://ga.jspm.io/npm:@rails/activestorage@8.1.100/app/assets/javascripts/activestorage.esm.js"
pin "local-time", to: "https://ga.jspm.io/npm:local-time@3.0.2/app/assets/javascripts/local-time.es2017-esm.js"
pin "pako", to: "https://ga.jspm.io/npm:pako@2.1.0/dist/pako.esm.mjs"
pin "@hotwired/stimulus", to: "stimulus.min.js"
pin "@hotwired/stimulus-loading", to: "stimulus-loading.js"
pin "intl-tel-input", to: "intlTelInput.js"
pin "intl-tel-input-utils", to: "intlTelInput_25_3_1_utils.js"
pin "@hotwired/turbo", to: "https://ga.jspm.io/npm:@hotwired/turbo@8.0.4/dist/turbo.es2017-esm.js"
pin "@hotwired/turbo-rails", to: "https://ga.jspm.io/npm:@hotwired/turbo-rails@8.0.4/app/javascript/turbo/index.js"
pin "echarts", to: "echarts.min.js", preload: false # 6.0.0, loaded on demand by the chart controller
pin "turndown", to: "https://ga.jspm.io/npm:turndown@7.2.4/lib/turndown.browser.es.js"
pin "turndown-plugin-gfm", to: "https://ga.jspm.io/npm:turndown-plugin-gfm@1.0.2/lib/turndown-plugin-gfm.cjs.js"

pin_all_from CmAdmin::Engine.root.join("app/assets/javascripts/cm_admin/modules"), under: "cm_admin/modules"
pin_all_from CmAdmin::Engine.root.join("app/assets/javascripts/cm_admin/controllers"), under: "cm_admin/controllers"
pin_all_from CmAdmin::Engine.root.join("app/assets/javascripts/cm_admin/utils"), under: "cm_admin/utils"
