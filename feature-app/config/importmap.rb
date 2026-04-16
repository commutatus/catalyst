# Pin npm packages by running ./bin/importmap

pin 'application'
pin '@hotwired/turbo-rails', to: 'turbo.min.js'
pin '@hotwired/stimulus', to: 'stimulus.min.js'
pin '@hotwired/stimulus-loading', to: 'stimulus-loading.js'
pin_all_from 'app/javascript/controllers', under: 'controllers'
pin 'trix'
pin '@rails/actiontext', to: 'actiontext.esm.js'
pin 'echarts', to: 'echarts.min.js'
# Auto-pin all cm_admin JS files from the main app.
# Engine modules/* and controllers/* are pinned by the cm-admin engine's own importmap.rb.
# Adding a new file to app/assets/javascripts/cm_admin/ requires no importmap change.
pin_all_from Rails.root.join('app/assets/javascripts/cm_admin'), under: 'cm_admin'
