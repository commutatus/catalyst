BRIDGE_APP_URL = if Rails.env.production?
                  'https://bridge.commutatus.com'
                elsif Rails.env.staging?
                  'https://staging.bridge.commutatus.com'
                else
                  'http://localhost:3001'
                end