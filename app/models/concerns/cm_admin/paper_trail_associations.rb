module CmAdmin
  module PaperTrailAssociations
    extend ActiveSupport::Concern

    def all_versions_including_associations(associations = nil)
      associations ||= self.class.paper_trail_associations

      all_versions = versions.to_a

      associations.each do |association_name|
        association = self.class.reflect_on_association(association_name)
        next unless association

        associated_records = send(association_name)
        associated_records = [associated_records] unless associated_records.respond_to?(:each)

        associated_records.compact.each do |record|
          next unless record.respond_to?(:versions)

          # Add direct versions
          all_versions += record.versions.to_a

          # Recursively get nested versions if the record has the method
          all_versions += record.all_versions_including_associations if record.respond_to?(:all_versions_including_associations)
        end
      end

      all_versions.uniq.sort_by(&:created_at).reverse
    end

    class_methods do
      def paper_trail_associations(*associations)
        if associations.any?
          @paper_trail_associations = associations
        else
          @paper_trail_associations || []
        end
      end
    end
  end
end
