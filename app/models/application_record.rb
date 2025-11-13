class ApplicationRecord < ActiveRecord::Base
  include CmAdmin::PaperTrailAssociations

  has_paper_trail

  primary_abstract_class
end
