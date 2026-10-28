namespace :benchmark do
  desc "Benchmark CmAdmin permission lookups"
  task permissions: :environment do
    load Rails.root.join("../benchmark/permission_lookup_benchmark.rb")
  end
end
