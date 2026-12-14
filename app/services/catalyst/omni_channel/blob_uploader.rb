module Catalyst
  module OmniChannel
    module BlobUploader
      module_function

      def upload(content, attachment)
        ActiveStorage::Blob.create_and_upload!(io: StringIO.new(content),
          filename: attachment[:filename].to_s, content_type: attachment[:content_type])
      end
    end
  end
end
