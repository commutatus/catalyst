module Catalyst
  module UI
    module VideoPlayer
      class Component < Catalyst::ApplicationComponent
        PLAYBACK_RATES = [0.5, 1, 1.25, 1.5, 2].freeze
        DEFAULT_PLAYBACK_RATE = 1

        def initialize(blob:)
          @blob = blob
        end

        def filename
          @blob.filename.to_s
        end

        def download_label
          "Download #{filename} (#{number_to_human_size(@blob.byte_size)})"
        end

        def download_url
          @blob.url(disposition: :attachment)
        end

        def stream_path
          helpers.main_app.rails_blob_path(@blob, disposition: :inline)
        end

        def playback_rates
          PLAYBACK_RATES
        end

        def speed_options
          playback_rates.map { |rate| ["#{rate}x", rate.to_s] }
        end

        def default_rate
          DEFAULT_PLAYBACK_RATE.to_s
        end
      end
    end
  end
end
