module Catalyst
  module UI
    module VideoPlayer
      class ComponentPreview < ViewComponent::Preview
        def playground
          render Component.new(blob: sample_blob)
        end

        private

        def sample_blob
          ActiveStorage::Blob.where("content_type LIKE ?", "video/%").last ||
            ActiveStorage::Blob.create_and_upload!(io: StringIO.new(""), filename: "sample.mp4",
              content_type: "video/mp4", identify: false)
        end
      end
    end
  end
end
