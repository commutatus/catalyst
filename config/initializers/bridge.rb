BRIDGE_APP_URL = if Rails.env.production?
                   'https://bridge.commutatus.com'
                 elsif Rails.env.development?
                   'http://localhost:3001'
                 else
                   'https://staging.bridge.commutatus.com'
                 end
