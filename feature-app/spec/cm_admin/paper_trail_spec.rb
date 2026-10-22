require 'rails_helper'

RSpec.describe 'PaperTrail defaults' do
  it 'accepts positional options passed by the application default wrapper' do
    model = Class.new(ApplicationRecord) do
      self.table_name = 'constants'
      has_paper_trail({ ignore: [:name] })
    end

    expect(model.paper_trail_options[:ignore]).to contain_exactly('name', 'created_at', 'updated_at')
  end
end
