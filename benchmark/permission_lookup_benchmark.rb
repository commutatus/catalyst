# Benchmarks the permission lookups used while rendering the sidebar, index
# tables, and action buttons.
#
# Run from the feature app so the CmAdmin models and database are available:
#
#   cd feature-app
#   RAILS_ENV=test bundle exec rails benchmark:permissions
#
# Or run the script directly:
#
#   cd feature-app
#   RAILS_ENV=test bundle exec rails runner ../benchmark/permission_lookup_benchmark.rb
#
# Optional:
#   ITERATIONS=50000  number of permission lookups per sample (default: 20000)
#   SAMPLES=5         number of samples per strategy (default: 3, fastest wins)
#
# The benchmark runs inside a transaction that is rolled back, so it does not
# leave roles or permissions behind.

ITERATIONS = Integer(ENV.fetch("ITERATIONS", 20_000))
SAMPLES = Integer(ENV.fetch("SAMPLES", 3))

def monotonic_time
  Process.clock_gettime(Process::CLOCK_MONOTONIC)
end

def fastest_sample(iterations)
  SAMPLES.times.map do
    started_at = monotonic_time
    iterations.times { |index| yield(index) }
    monotonic_time - started_at
  end.min
end

def count_permission_queries(iterations)
  count = 0
  subscriber = lambda do |_name, _started_at, _finished_at, _id, payload|
    count += 1 if payload[:sql].match?(/FROM "cm_permissions"/i)
  end

  ActiveSupport::Notifications.subscribed(subscriber, "sql.active_record") do
    iterations.times { |index| yield(index) }
  end

  count
end

def format_row(label, seconds, operations, queries)
  rate = operations / seconds
  format("  %-22s %9.4f s  %14s ops/s  %8d queries", label, seconds, rate.round.to_s.reverse.scan(/\d{1,3}/).join(",").reverse, queries)
end

def print_section(title)
  puts
  puts title
  puts "-" * 78
end

# Rake tasks do not eager load the app, so only models that happen to be
# referenced would register their cm_admin blocks. Production eager loads every
# model, so do the same here to keep the benchmark deterministic.
Rails.application.eager_load! unless Rails.application.config.eager_load

ActiveRecord::Base.transaction do
  models = CmAdmin.config.cm_admin_models
  permission_pairs = models.flat_map do |model|
    model.available_actions.map { |action| [model.name, action.name] }
  end.uniq
  model_names = models.map(&:name)

  role = CmRole.create!(name: "Permission benchmark #{SecureRandom.hex(4)}")
  permission_rows = permission_pairs.map do |model_name, action_name|
    {cm_role_id: role.id, ar_model_name: model_name, action_name: action_name, scope_name: "all"}
  end
  CmPermission.insert_all(permission_rows) if permission_rows.any?

  loaded_permissions = role.cm_permissions.to_a
  permission_set = CmAdmin::PermissionSet.new(loaded_permissions)
  legacy_permissions = role.cm_permissions

  puts "CmAdmin permission benchmark"
  puts "Ruby #{RUBY_VERSION} | Rails #{Rails.version} | #{permission_pairs.size} permission pairs | #{ITERATIONS} lookups/sample"
  puts "=" * 78

  print_section("Single permission lookup")
  legacy_lookup_time = fastest_sample(ITERATIONS) do |index|
    model_name, action_name = permission_pairs[index % permission_pairs.size]
    ActiveRecord::Base.uncached { legacy_permissions.find_by(ar_model_name: model_name, action_name: action_name) }
  end
  indexed_lookup_time = fastest_sample(ITERATIONS) do |index|
    model_name, action_name = permission_pairs[index % permission_pairs.size]
    permission_set.find_by(ar_model_name: model_name, action_name: action_name)
  end

  legacy_query_count = count_permission_queries(ITERATIONS) do |index|
    model_name, action_name = permission_pairs[index % permission_pairs.size]
    ActiveRecord::Base.uncached { legacy_permissions.find_by(ar_model_name: model_name, action_name: action_name) }
  end
  indexed_query_count = count_permission_queries(ITERATIONS) do |index|
    model_name, action_name = permission_pairs[index % permission_pairs.size]
    permission_set.find_by(ar_model_name: model_name, action_name: action_name)
  end

  puts format_row("legacy relation", legacy_lookup_time, ITERATIONS, legacy_query_count)
  puts format_row("indexed set", indexed_lookup_time, ITERATIONS, indexed_query_count)
  puts format("  %-22s %9.1fx faster", "speedup", legacy_lookup_time / indexed_lookup_time)

  print_section("Full permission sweep (sidebar + all model actions)")
  sweep_iterations = permission_pairs.size
  legacy_sweep_time = fastest_sample(sweep_iterations) do |index|
    model_name, action_name = permission_pairs[index]
    ActiveRecord::Base.uncached { legacy_permissions.find_by(ar_model_name: model_name, action_name: action_name) }
  end
  indexed_sweep_time = fastest_sample(sweep_iterations) do |index|
    model_name, action_name = permission_pairs[index]
    permission_set.find_by(ar_model_name: model_name, action_name: action_name)
  end

  legacy_sweep_queries = count_permission_queries(sweep_iterations) do |index|
    model_name, action_name = permission_pairs[index]
    ActiveRecord::Base.uncached { legacy_permissions.find_by(ar_model_name: model_name, action_name: action_name) }
  end
  indexed_sweep_queries = count_permission_queries(sweep_iterations) do |index|
    model_name, action_name = permission_pairs[index]
    permission_set.find_by(ar_model_name: model_name, action_name: action_name)
  end

  puts format_row("legacy relation", legacy_sweep_time, sweep_iterations, legacy_sweep_queries)
  puts format_row("indexed set", indexed_sweep_time, sweep_iterations, indexed_sweep_queries)
  puts format("  %-22s %9.1fx faster", "speedup", legacy_sweep_time / indexed_sweep_time)

  print_section("Model lookup")
  lookups = ITERATIONS
  legacy_model_time = fastest_sample(lookups) do |index|
    name = model_names[index % model_names.size]
    CmAdmin.config.cm_admin_models.find { |model| model.name == name }
  end
  indexed_model_time = fastest_sample(lookups) do |index|
    name = model_names[index % model_names.size]
    CmAdmin.config.cm_admin_models_by_name[name]
  end

  puts format_row("linear scan", legacy_model_time, lookups, 0)
  puts format_row("name index", indexed_model_time, lookups, 0)
  puts format("  %-22s %9.1fx faster", "speedup", legacy_model_time / indexed_model_time)

  print_section("Index construction")
  build_samples = 100.times.map do
    started_at = monotonic_time
    CmAdmin::PermissionSet.new(loaded_permissions)
    monotonic_time - started_at
  end
  puts format("  %-22s %9.4f ms per build (%d permissions)", "indexed set", build_samples.min * 1_000, loaded_permissions.size)

  raise ActiveRecord::Rollback
end
