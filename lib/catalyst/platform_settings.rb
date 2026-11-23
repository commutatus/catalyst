module Catalyst
  module PlatformSettings
    CACHE_NAMESPACE = "catalyst/platform_settings"
    NOT_PROVIDED = Object.new.freeze

    class NotFound < KeyError; end

    class << self
      def [](slug)
        found, value = lookup(slug)
        raise NotFound.new(not_found_message(slug), receiver: self, key: slug) unless found

        value
      end

      def fetch(slug, default = NOT_PROVIDED)
        found, value = lookup(slug)
        return value if value.present?
        return yield(slug) if block_given?
        return default unless default.equal?(NOT_PROVIDED)
        raise NotFound.new(not_found_message(slug), receiver: self, key: slug) unless found

        value
      end

      def bust_cache!(*slugs)
        Rails.cache.delete_multi(slugs.compact.uniq.map { |slug| cache_key(slug) })
      end

      private

      def lookup(slug)
        Rails.cache.fetch(cache_key(slug)) { load_from_database(slug.to_s) }
      end

      def cache_key(slug)
        "#{CACHE_NAMESPACE}/#{slug}"
      end

      def load_from_database(slug)
        return [false, nil] unless ::Catalyst::PlatformSetting.table_exists?

        setting = ::Catalyst::PlatformSetting.includes(file_attachment: :blob).find_by(slug: slug)
        return [false, nil] unless setting

        [true, setting.file.attached? ? blob_redirect_path(setting.file) : setting.value]
      end

      def not_found_message(slug)
        "Platform setting #{slug.to_s.inspect} not found. Create it on the Platform Settings page " \
          "or run Catalyst::PlatformSetting.add_cm_default_settings."
      end

      # Returns a permanent link (/rails/active_storage/blobs/redirect/...) that is
      # safe to cache. Each request to it redirects to a freshly signed storage URL,
      # unlike file.url, which is itself a signed URL that expires within minutes.
      def blob_redirect_path(attachment)
        Rails.application.routes.url_helpers.rails_blob_path(attachment, only_path: true)
      end
    end
  end
end
