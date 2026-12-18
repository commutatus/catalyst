require "open3"
require "shellwords"

module Catalyst
  class CronJobs
    class UnregisteredJobError < StandardError
      def initialize(command)
        super("\"#{command}\" is not a registered cron job. Register it with config.cron_jobs in config/initializers/catalyst.rb.")
      end
    end

    RAKE_TASK_FORMAT = /\A[a-z0-9_][\w:.-]*(\[[^\[\]]*\])?\z/i
    RAKE_COMMANDS = [%w[rake], %w[bin/rake], %w[./bin/rake], %w[rails], %w[bin/rails], %w[./bin/rails]].flat_map { |command| [command, %w[bundle exec] + command] }.freeze
    FORM_DRAFT_CLEANUP = "catalyst:form_draft_cleanup"
    LEGACY_FORM_DRAFT_CLEANUP = /\Abin\/rails runner "(Catalyst::|Ct|Cm)FormDraft\.where\('expiry_at <= \?', Time\.current\)\.destroy_all"\z/

    Job = Data.define(:key, :class_name, :arguments) do
      def run
        job = class_name.constantize
        (job < ActiveJob::Base) ? perform_once(job.new(*arguments)) : job.new.perform(*arguments)

        yield "Ran #{class_name}"
      end

      private

      # The cron schedule is the retry: a failed run is logged as failed instead of being enqueued again by retry_on,
      # which would run the job a second time outside the cron job's log.
      def perform_once(job)
        job.define_singleton_method(:retry_job) { |options = {}| raise options.fetch(:error) }
        job.perform_now
      end
    end

    RakeTask = Data.define(:key) do
      def run
        Open3.popen3("bundle", "exec", "rake", key, chdir: Rails.root.to_s) do |_stdin, stdout, stderr, wait_thread|
          stdout.each_line { |line| yield line.strip }
          stderr.each_line { |line| yield "ERROR: #{line.strip}" }
          status = wait_thread.value
          raise "Command failed with exit status #{status.exitstatus}" unless status.success?
        end
      end
    end

    class << self
      def rake_task_in(command)
        words = Shellwords.split(command.to_s) - ["RAILS_ENV=#{Rails.env}"]
        task = words.pop
        task if RAKE_COMMANDS.include?(words) && task.match?(RAKE_TASK_FORMAT)
      rescue ArgumentError
        nil
      end
    end

    def initialize
      @entries = {}
      register(FORM_DRAFT_CLEANUP, "Catalyst::FormDraftCleanupJob")
    end

    def register(key, job, args: [])
      @entries[key.to_s] = Job.new(key: key.to_s, class_name: job.to_s, arguments: args)
    end

    def register_rake(*tasks)
      tasks.flatten.each do |task|
        raise ArgumentError, "#{task.inspect} is not a rake task name" unless task.to_s.match?(RAKE_TASK_FORMAT)

        @entries[task.to_s] = RakeTask.new(key: task.to_s)
      end
    end

    def keys = @entries.keys

    def find(command)
      return @entries[FORM_DRAFT_CLEANUP] if command.to_s.match?(LEGACY_FORM_DRAFT_CLEANUP)

      @entries[command.to_s] || rake_entry(self.class.rake_task_in(command))
    end

    def find!(command) = find(command) || raise(UnregisteredJobError, command)

    private

    def rake_entry(task)
      entry = @entries[task]
      entry if entry.is_a?(RakeTask)
    end
  end
end
