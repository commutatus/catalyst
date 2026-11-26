require "rails_helper"

RSpec.describe Catalyst::ViewHelpers::FormHelper do
  let(:helper) { Object.new.extend(described_class) }

  def visible_steps(total, current)
    helper.send(:visible_progressive_step_indexes, total, current)
  end

  describe "#visible_progressive_step_indexes" do
    it "shows every step when the stepper does not collapse" do
      expect(visible_steps(4, 2)).to eq([0, 1, 2, 3])
    end

    it "keeps the window at the start while the first three steps are current" do
      expect(visible_steps(8, 0)).to eq([0, 1, 2, 7])
      expect(visible_steps(8, 1)).to eq([0, 1, 2, 7])
      expect(visible_steps(8, 2)).to eq([0, 1, 2, 7])
    end

    it "slides the window once the fourth step becomes current" do
      expect(visible_steps(8, 3)).to eq([2, 3, 4, 7])
      expect(visible_steps(8, 4)).to eq([3, 4, 5, 7])
    end

    it "shows the tail window on the last step" do
      expect(visible_steps(8, 7)).to eq([5, 6, 7])
    end
  end
end
