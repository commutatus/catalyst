pin "catalyst/application"
pin "catalyst/custom"
pin "jquery", to: "https://ga.jspm.io/npm:jquery@3.6.0/dist/jquery.js", preload: true
# Bootstrap 6 ships ESM only; the bundle includes its Floating UI and Vanilla Calendar Pro peer dependencies.
pin "bootstrap", to: "bootstrap.bundle.min.js", preload: true # 6.0.0-alpha.1
pin "vanilla-calendar-pro", to: "https://ga.jspm.io/npm:vanilla-calendar-pro@3.4.0/index.mjs"
pin "lexxy", to: "lexxy.min.js" # 1.0.0, from the lexxy gem
pin "@rails/actiontext", to: "https://ga.jspm.io/npm:@rails/actiontext@8.1.100/app/assets/javascripts/actiontext.esm.js"
pin "@rails/actioncable", to: "https://ga.jspm.io/npm:@rails/actioncable@8.1.100/app/assets/javascripts/actioncable.esm.js"
pin "@rails/activestorage", to: "https://ga.jspm.io/npm:@rails/activestorage@8.1.100/app/assets/javascripts/activestorage.esm.js"
pin "local-time", to: "local-time.es2017-esm.js" # from the local_time gem
pin "pako", to: "https://ga.jspm.io/npm:pako@2.1.0/dist/pako.esm.mjs"
pin "@hotwired/stimulus", to: "stimulus.min.js"
pin "@hotwired/stimulus-loading", to: "stimulus-loading.js"
pin "intl-tel-input", to: "intlTelInput.js"
pin "intl-tel-input-utils", to: "intlTelInput_25_3_1_utils.js"
pin "@hotwired/turbo", to: "https://ga.jspm.io/npm:@hotwired/turbo@8.0.4/dist/turbo.es2017-esm.js"
pin "@hotwired/turbo-rails", to: "https://ga.jspm.io/npm:@hotwired/turbo-rails@8.0.4/app/javascript/turbo/index.js"
pin "echarts", to: "echarts.min.js", preload: false # 6.0.0, loaded on demand by the chart controller
pin "driver.js", to: "https://ga.jspm.io/npm:driver.js@1.4.0/dist/driver.js.mjs", preload: false # loaded on demand by the onboarding tour
pin "turndown", to: "https://ga.jspm.io/npm:turndown@7.2.5/lib/turndown.browser.es.js"
pin "@joplin/turndown-plugin-gfm", to: "https://ga.jspm.io/npm:@joplin/turndown-plugin-gfm@1.0.71/lib/turndown-plugin-gfm.cjs.js"

pin_all_from Catalyst::Engine.root.join("app/assets/javascripts/catalyst/modules"), under: "catalyst/modules"
pin_all_from Catalyst::Engine.root.join("app/assets/javascripts/catalyst/controllers"), under: "catalyst/controllers"
pin_all_from Catalyst::Engine.root.join("app/assets/javascripts/catalyst/utils"), under: "catalyst/utils"
