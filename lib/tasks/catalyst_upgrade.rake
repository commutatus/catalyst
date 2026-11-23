namespace :catalyst do
  desc "Rewrite this app from cm-admin names to Catalyst names (a dry run unless APPLY=1; DIFF=1 shows the changes)"
  task :upgrade do
    require "catalyst/upgrade"

    root = (defined?(Rails) && Rails.root) || Pathname.pwd
    apply = ENV["APPLY"] == "1"
    force = ENV["FORCE"] == "1"

    if apply && !force
      unless Catalyst::Upgrade.ready?
        abort "The Catalyst engine is not installed yet. Switch the Gemfile to the catalyst gem first, " \
          "or run without APPLY=1 for a dry run."
      end
      unless `git -C #{root} status --porcelain 2>/dev/null`.strip.empty?
        abort "Commit or stash your changes first, so the upgrade can be reviewed and undone with git."
      end
    end

    runner = Catalyst::Upgrade::Runner.new(root:)
    runner.apply! if apply
    runner.report($stdout, diff: ENV["DIFF"] == "1", applied: apply)
  end
end
