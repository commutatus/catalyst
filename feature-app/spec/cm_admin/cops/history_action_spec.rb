require "spec_helper"
require "rubocop-cm_admin"
require "rubocop/rspec/cop_helper"
require "tmpdir"

RSpec.describe RuboCop::Cop::CmAdmin::HistoryAction do
  include CopHelper

  subject(:cop) { described_class.new }

  def offenses_for(model_source, concern_name = "thing")
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, "#{concern_name}.rb"), model_source)
      source = <<~RUBY
        cm_admin do
          actions only: [:index, :history]
        end
      RUBY
      inspect_source(source, File.join(dir, "concerns/cm_admin/#{concern_name}.rb"))
    end
  end

  it "flags history without has_paper_trail" do
    expect(offenses_for("class Thing < ApplicationRecord\nend")).not_to be_empty
  end

  it "accepts history when the model declares it" do
    expect(offenses_for("class Thing < ApplicationRecord\n  has_paper_trail\nend")).to be_empty
  end

  it "accepts history inherited through an STI parent" do
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, "attachment.rb"), "class Attachment < ApplicationRecord\n  has_paper_trail\nend")
      File.write(File.join(dir, "client_document.rb"), "class ClientDocument < Attachment\nend")
      offenses = inspect_source("cm_admin do\n  actions only: [:history]\nend",
        File.join(dir, "concerns/cm_admin/client_document.rb"))
      expect(offenses).to be_empty
    end
  end

  it "flags when the resolved parent lacks it" do
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, "base_thing.rb"), "class BaseThing < ApplicationRecord\nend")
      File.write(File.join(dir, "thing.rb"), "class Thing < BaseThing\nend")
      offenses = inspect_source("cm_admin do\n  actions only: [:history]\nend",
        File.join(dir, "concerns/cm_admin/thing.rb"))
      expect(offenses).not_to be_empty
    end
  end

  it "stays silent when the model file is missing or ancestry unresolvable" do
    Dir.mktmpdir do |dir|
      offenses = inspect_source("cm_admin do\n  actions only: [:history]\nend",
        File.join(dir, "concerns/cm_admin/missing_model.rb"))
      expect(offenses).to be_empty
    end
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, "thing.rb"), "class Thing < External::Base\nend")
      offenses = inspect_source("cm_admin do\n  actions only: [:history]\nend",
        File.join(dir, "concerns/cm_admin/thing.rb"))
      expect(offenses).to be_empty
    end
  end
end
