class ApplicationRecord < ActiveRecord::Base
  include Catalyst::PaperTrailAssociations

  primary_abstract_class
end
