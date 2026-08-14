# 🕒 **Cron Job Setup Documentation**
## 📌 Overview

The **CM Cron Job** feature allows you to manage scheduled tasks directly within the `cm-admin` interface.
You can **create**, **edit**, **enable**, **disable**, **execute**, and **view logs** for each cron job from a user-friendly dashboard.

---

## ✨ Features

* 🔍 **Filters**: Search cron jobs by:

  * Name
  * Status
  * Last run time
  * Last run status

* 📊 **Sortable Columns**:

  * Name
  * Updated time
  * Created time

* ⚙️ **Custom Actions**:

  * ✅ Enable or ❌ Disable a cron job
  * ▶️ Manually execute a cron job

* 🔎 **Detailed Views**:

  * Job information: name, cron string, command, status, last run time, output
  * Access logs for each run

---

## 🛠️ Setup Instructions

### 1. 📦 Run the CMAdmin Scheduler Generator

Generate the necessary files:

```bash
# Creates migrations for cm_cron_jobs and cm_cron_job_logs tables
rails g cm_admin:add_cm_cron

# Creates adapter config file (adds cm_admin_cron_scheduler if not already present)
# For SolidQueue (default) — adds to config/recurring.yml (auto-loaded by SolidQueue)
rails g cm_admin:add_background_scheduler

# For Sidekiq — adds to config/schedule.yml (auto-loaded by sidekiq-cron)
rails g cm_admin:add_background_scheduler --adapter=sidekiq
```

> ⚠️ **Existing apps**: If you already have cron jobs set up from a previous version (using Sidekiq), run the improvements generator to add the `next_run_at` column:
>
> ```bash
> rails g cm_admin:cm_cron_improvements
> ```
>
> This generates and runs a migration to add `next_run_at` to the `cm_cron_jobs` table.

---

### 2. 🧱 Ensure Required Models Exist

Your application must include the following models:

* `CmCronJob`
* `CmCronJobLog`

---

### 3. 🔗 Integrate SolidQueue

The cron job system uses `ActiveJob::Base` subclasses, so it works with any ActiveJob adapter. SolidQueue is the recommended backend.

1. Add the `solid_queue` gem to your Gemfile:

   ```ruby
   # Gemfile
   gem 'solid_queue'
   ```

2. Run the SolidQueue install generator:

   ```bash
   bin/rails generate solid_queue:install
   ```

   This creates `config/queue.yml`, `config/recurring.yml`, and `db/queue_schema.rb`.

3. Create and run the required SolidQueue database migrations:

   ```bash
   rails db:prepare
   ```

4. Configure the Active Job adapter to use SolidQueue:

   ```ruby
   # config/environments/production.rb
   config.active_job.queue_adapter = :solid_queue
   ```

   Repeat for other environments as needed (e.g., `staging.rb`, `development.rb`).

5. Set up the SolidQueue worker process alongside the application:

   ```bash
   bin/jobs
   ```

> 💡 **Note**:
>
> * `rails g cm_admin:add_background_scheduler` adds `cm_admin_cron_scheduler` to `config/recurring.yml` (SolidQueue) or `config/schedule.yml` (Sidekiq) with `CronJobSchedulerJob` on queue `cm_jobs`, depending on the `--adapter` option. Both files are auto-loaded by their respective gems. Merges into existing files without overwriting other entries.
> * It runs every minute, checks for due cron jobs by `next_run_at`, and enqueues `CronJobExecutionJob` for each.
> * On app boot, active cron jobs with no `next_run_at` are automatically scheduled via `config.after_initialize`.
> * The Flightdeck UI is mounted at `/jobs` for monitoring SolidQueue jobs.

---

### 3a. 🔗 Using Sidekiq as an Alternative Backend

The implementation is written in a universal way using `ActiveJob::Base`, so you can switch to Sidekiq if needed:

1. Add Sidekiq to your Gemfile and set it as the ActiveJob adapter:

   ```ruby
   # Gemfile
   gem 'sidekiq'
   gem 'sidekiq-cron'
   ```

   ```ruby
   # config/environments/production.rb
   config.active_job.queue_adapter = :sidekiq
   ```

2. Run the background scheduler generator with Sidekiq adapter:

   ```bash
   rails g cm_admin:add_background_scheduler --adapter=sidekiq
   ```

   This adds `cm_admin_cron_scheduler` to `config/schedule.yml` (auto-loaded by sidekiq-cron):

   ```yaml
   # config/schedule.yml
   cm_admin_cron_scheduler:
     cron: "* * * * *"
     class: "CronJobSchedulerJob"
     queue: cm_jobs
   ```

3. Ensure the `cm_jobs` queue is configured in your Sidekiq setup:

   ```yaml
   # config/sidekiq.yml
   :queues:
     - [cm_jobs, 1]
     - default
   ```

> 💡 **Note**: When using Sidekiq, the Flightdeck UI (`/jobs`) won't be available. Use Sidekiq's built-in Web UI instead for monitoring.

---

### 4. 🧩 Use Custom Actions

Available via the `CmAdmin::CmCronJob` concern:

* 🚫 **Disable Job** – Deactivates an active job.
* 🟢 **Enable Job** – Activates a disabled job.
* 🔄 **Execute Job** – Runs a job immediately.
* 🗑️ **Delete Job** – Removes the job permanently.

> ⚠️ **Note**: Newly created jobs are disabled by default. Use the **Enable** button to activate them.

---

### 5. 📄 View Cron Job Logs

Each job’s **Logs** tab includes:

* 🕑 Start and completion timestamps
* 📈 Execution status
* 🔍 Links to detailed log output

---

## 🧪 Example Usage

### ➕ Add a New Cron Job

1. Navigate to the **Add Cron Job** page.

2. Provide the following details:

   * 🏷️ **Name**: A unique identifier for the job.
   * 🕰️ **Cron String**: Set the schedule using a valid cron expression. Common presets:

     * `@hourly` – Every hour
     * `@daily` – Every day
     * `@weekly` – Every week
     * `@monthly` – Every month
     * `@yearly` – Every year
   * 💻 **Command**: The shell command to be executed.

3. Click **Save** ✅ to create the job.

---

### ✏️ Edit an Existing Cron Job

1. Open the **Edit Cron Job** page for the desired job.
2. Modify the necessary fields.
3. Click **Save** 💾 to update the job.

---

### 📜 View Job Logs

1. Visit the **Logs** tab on a cron job’s detail page.
2. Review:

   * ⏱️ Start and end times
   * 📊 Status of execution
   * 🔗 Link to output logs

---

## ✅ Conclusion

The **CM Cron Job** feature in `cm-admin` empowers you to manage scheduled tasks with confidence. With detailed controls, logging, and SolidQueue support, you can automate background operations efficiently and reliably. 🚀
