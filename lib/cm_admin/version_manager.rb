module CmAdmin
  class VersionManager
    class << self
      def rails7?
        Rails::VERSION::MAJOR == 7
      end

      def rails8?
        Rails::VERSION::MAJOR == 8
      end

      def use_importmap?
        (rails7? || rails8?) && File.exist?('config/importmap.rb')
      end
    end
  end
end
