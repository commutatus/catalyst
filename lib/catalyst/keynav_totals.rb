module Catalyst
  module KeynavTotals
    attr_accessor :total_count

    def count = total_count

    def from = self.in.positive? ? ((page - 1) * limit) + 1 : 0

    def to = self.in.positive? ? from + self.in - 1 : 0
  end
end
