pin 'cm_admin/application'
pin 'jquery', to: 'https://ga.jspm.io/npm:jquery@3.6.0/dist/jquery.js', preload: true
pin 'bootstrap', to: 'https://ga.jspm.io/npm:bootstrap@5.1.3/dist/js/bootstrap.esm.js', preload: true
pin '@popperjs/core', to: 'https://ga.jspm.io/npm:@popperjs/core@2.11.5/lib/index.js', preload: true
pin 'flatpickr', to: 'https://ga.jspm.io/npm:flatpickr@4.6.13/dist/esm/index.js'
pin 'moment', to: 'https://ga.jspm.io/npm:moment@2.29.4/moment.js'
pin 'trix', to: 'https://ga.jspm.io/npm:trix@2.1.3/dist/trix.esm.min.js'
pin '@rails/actiontext', to: 'https://ga.jspm.io/npm:@rails/actiontext@7.1.3-4/app/assets/javascripts/actiontext.esm.js'
pin 'daterangepicker', to: 'https://ga.jspm.io/npm:daterangepicker@3.1.0/daterangepicker.js'
pin '@nathanvda/cocoon', to: 'https://ga.jspm.io/npm:@nathanvda/cocoon@1.2.14/cocoon.js'
pin 'select2', to: 'https://ga.jspm.io/npm:select2@4.1.0-rc.0/dist/js/select2.js'
pin "local-time", to: 'https://ga.jspm.io/npm:local-time@3.0.2/app/assets/javascripts/local-time.es2017-esm.js'
pin "@hotwired/stimulus", to: "stimulus.min.js"
pin "@hotwired/stimulus-loading", to: "stimulus-loading.js"
pin '@stimulus-components/chartjs', to: '@stimulus-components--chartjs.js'
pin 'chart.js', to: 'https://cdn.jsdelivr.net/npm/chart.js@4.5.0/dist/chart.js'
pin '@kurkle/color', to: '@kurkle--color.js'
pin "intl-tel-input", to: "https://ga.jspm.io/npm:intl-tel-input@25.3.1/build/js/intlTelInput.js"

# External libraries for interactive dashboards
pin "chartkick", to: "chartkick.js"
pin "Chart.bundle", to: "Chart.bundle.js"

pin_all_from CmAdmin::Engine.root.join('app/assets/javascripts/cm_admin/modules'), under: 'cm_admin/modules'
pin_all_from CmAdmin::Engine.root.join('app/assets/javascripts/cm_admin/controllers'), under: 'cm_admin/controllers'
