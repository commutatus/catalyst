pin 'cm_admin/application'
pin 'cm_admin/custom'
pin 'jquery', to: 'https://ga.jspm.io/npm:jquery@3.6.0/dist/jquery.js', preload: true
pin 'bootstrap', to: 'https://ga.jspm.io/npm:bootstrap@6.0.0-alpha.1/dist/js/bootstrap.js', preload: true
pin '@floating-ui/dom', to: 'https://ga.jspm.io/npm:@floating-ui%2Fdom@1.8.0/dist/floating-ui.dom.mjs', preload: true
pin '@floating-ui/core', to: 'https://ga.jspm.io/npm:@floating-ui%2Fcore@1.8.0/dist/floating-ui.core.mjs', preload: true
pin '@floating-ui/utils', to: 'https://ga.jspm.io/npm:@floating-ui%2Futils@0.2.12/dist/floating-ui.utils.mjs', preload: true
pin '@floating-ui/utils/dom', to: 'https://ga.jspm.io/npm:@floating-ui%2Futils@0.2.12/dist/floating-ui.utils.dom.mjs', preload: true
pin 'vanilla-calendar-pro', to: 'https://ga.jspm.io/npm:vanilla-calendar-pro@3.4.0/index.mjs', preload: true
pin 'flatpickr', to: 'https://ga.jspm.io/npm:flatpickr@4.6.13/dist/esm/index.js'
pin 'flatpickr-year-select-plugin', to: 'https://ga.jspm.io/npm:flatpickr-year-select-plugin@1.3.1/dist/flatpickr-year-select-plugin.mjs'
pin 'date-fns', to: 'https://ga.jspm.io/npm:date-fns@3.6.0/index.mjs'
pin 'moment', to: 'https://ga.jspm.io/npm:moment@2.29.4/moment.js'
pin 'lexxy', to: 'lexxy.js' # 1.0.0
pin '@rails/actiontext', to: 'https://ga.jspm.io/npm:@rails/actiontext@8.1.100/app/assets/javascripts/actiontext.esm.js'
pin '@rails/activestorage', to: 'https://ga.jspm.io/npm:@rails/activestorage@8.1.100/app/assets/javascripts/activestorage.esm.js'
pin 'daterangepicker', to: 'https://ga.jspm.io/npm:daterangepicker@3.1.0/daterangepicker.js'
pin "local-time", to: 'https://ga.jspm.io/npm:local-time@3.0.2/app/assets/javascripts/local-time.es2017-esm.js'
pin "pako", to: 'https://ga.jspm.io/npm:pako@2.1.0/dist/pako.esm.mjs'
pin "@hotwired/stimulus", to: "stimulus.min.js"
pin "@hotwired/stimulus-loading", to: "stimulus-loading.js"
pin "intl-tel-input", to: 'intlTelInput.js'
pin "intl-tel-input-utils", to: 'intlTelInput_25_3_1_utils.js'
pin '@hotwired/turbo', to: 'https://ga.jspm.io/npm:@hotwired/turbo@8.0.4/dist/turbo.es2017-esm.js'
pin '@hotwired/turbo-rails', to: 'https://ga.jspm.io/npm:@hotwired/turbo-rails@8.0.4/app/javascript/turbo/index.js'
pin 'echarts', to: 'echarts.min.js'

pin_all_from CmAdmin::Engine.root.join('app/assets/javascripts/cm_admin/modules'), under: 'cm_admin/modules'
pin_all_from CmAdmin::Engine.root.join('app/assets/javascripts/cm_admin/controllers'), under: 'cm_admin/controllers'
pin_all_from CmAdmin::Engine.root.join('app/assets/javascripts/cm_admin/utils'), under: 'cm_admin/utils'
