class ApplicationRecord < ActiveRecord::Base
  include CmAdmin::PaperTrailAssociations

  primary_abstract_class
end
