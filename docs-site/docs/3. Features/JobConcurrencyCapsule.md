# 🔒 Job Concurrency Capsules

## 📌 Overview

When processing background jobs, you sometimes need to ensure that jobs for a specific resource are processed **sequentially** — one at a time, in order — without duplication, loss, or overlap. This is called a **concurrency capsule**.

A common use case is **OTP delivery**: if a user requests multiple OTPs in quick succession, each OTP email job should be processed one at a time per user, in the order they were requested, without sending duplicate or out-of-order emails.

---

## ⚖️ Solid Queue vs Sidekiq Comparison

| Feature | Solid Queue | Sidekiq |
| --- | --- | --- |
| **Concurrency control** | Built-in via `limits_concurrency` | Requires `sidekiq-unique-jobs` gem |
| **Configuration** | Declarative in the job class | Declarative via `sidekiq_options` or annotations |
| **Semaphore management** | Automatic (DB-backed `solid_queue_semaphores` table) | Automatic (Redis-backed) |
| **Queue isolation** | Dedicated worker in `config/queue.yml` | Dedicated queue in `config/sidekiq.yml` |
| **FIFO ordering within key** | Guaranteed (sorted by `priority ASC, job_id ASC`) | Guaranteed within a queue |
| **Blocked job handling** | `solid_queue_blocked_executions` table | Retry/fetch throttled by unique lock |
| **Duration guarantee** | `duration:` option on `limits_concurrency` | TTL on unique lock |

---

## 🛠️ Solid Queue: Concurrency Capsule

Solid Queue provides native concurrency controls via the `limits_concurrency` method. This uses database-backed semaphores to ensure that only `N` jobs with the same key run simultaneously.

### Example: OTP Email Job with Concurrency = 1

#### 1. Create the Job

```ruby
# app/jobs/otp_email_job.rb
class OtpEmailJob < ApplicationJob
  queue_as :otp

  limits_concurrency to: 1,
                     key: ->(otp_request) { otp_request.user_id },
                     duration: 1.minute

  def perform(otp_request)
    return if otp_request.verified? || otp_request.cancelled? || otp_request.time_out?

    project_name = Rails.configuration.x.project_settings.name
    CmAdmin.send_email(
      to: otp_request.user.email,
      subject: "#{otp_request.otp} is your OTP for #{project_name}",
      partial_file_path: 'cm_admin/mailers/otp/otp_email',
      partial_locals: { otp: otp_request.otp, project_name: project_name }
    )
  end
end
```

**Key options:**

- `to: 1` — Only 1 job per key can run at a time (sequential processing)
- `key:` — A lambda that receives the job arguments and returns a concurrency key. Jobs with the same key share a semaphore. Here, `user_id` ensures per-user sequential processing.
- `duration: 1.minute` — How long Solid Queue guarantees the concurrency limit. If a job runs longer than this, the semaphore expires and a blocked job may be released.

#### 2. Configure a Dedicated Worker

Add a dedicated worker for the `otp` queue in `config/queue.yml`:

```yaml
# config/queue.yml
default: &default
  dispatchers:
    - polling_interval: 1
      batch_size: 500
  workers:
    - queues: "*"
      threads: 3
      processes: <%= ENV.fetch("JOB_CONCURRENCY", 1) %>
      polling_interval: 1
    # Dedicated OTP worker — single thread for strict sequential processing
    - queues: otp
      threads: 1
      processes: 1
      polling_interval: 1

development:
  <<: *default

test:
  dispatchers: []
  workers: []

staging:
  <<: *default

production:
  <<: *default
```

**Why `threads: 1`?** This ensures the worker processes one job at a time from the `otp` queue. Combined with `limits_concurrency to: 1`, this provides a double guarantee:

1. **Worker level** — single thread means only one job is executed at a time
2. **Semaphore level** — `limits_concurrency` prevents any same-user jobs from running simultaneously even across multiple worker processes

#### 3. Enqueue the Job

```ruby
# app/models/otp_request.rb
class OtpRequest < ApplicationRecord
  after_create :enqueue_otp_email
  belongs_to :user

  def enqueue_otp_email
    OtpEmailJob.perform_later(self)
  end
end
```

#### How It Works

1. When an `OtpRequest` is created, `OtpEmailJob.perform_later(self)` enqueues the job to the `otp` queue.
2. Solid Queue tries to acquire a semaphore for the concurrency key (`user_id`). If the semaphore is available (value > 0), the job is moved to `solid_queue_ready_executions`.
3. If the semaphore is exhausted (value = 0, meaning another job for the same user is running), a `SolidQueue::BlockedExecution` record is created instead.
4. When the running job finishes, Solid Queue releases the semaphore and unblocks the next job for that user — in FIFO order (sorted by `priority ASC, job_id ASC`).
5. The dedicated OTP worker (single thread) picks up and processes the ready job.

---

## 🛠️ Sidekiq: Concurrency Capsule (Equivalent)

To achieve the same behavior with Sidekiq, you need the `sidekiq-unique-jobs` gem:

```ruby
# Gemfile
gem 'sidekiq'
gem 'sidekiq-unique-jobs'
```

```ruby
# app/jobs/otp_email_job.rb
class OtpEmailJob < ApplicationJob
  queue_as :otp

  sidekiq_options queue: :otp,
                  unique: :until_executed,
                  unique_args: ->(args) { args.first['user_id'] },
                  lock_ttl: 60,
                  concurrency: 1

  def perform(otp_request)
    # ... same as Solid Queue version
  end
end
```

```yaml
# config/sidekiq.yml
:queues:
  - [otp, 2]
  - [default, 1]
```

> ⚠️ **Note**: Sidekiq's unique jobs work differently — `until_executed` locks the job from enqueue until execution completes. This prevents duplicate enqueuing but doesn't guarantee FIFO ordering the way Solid Queue's blocked executions do.

---

## 📋 Key Differences Summary

| Aspect | Solid Queue `limits_concurrency` | Sidekiq `sidekiq-unique-jobs` |
| --- | --- | --- |
| **Setup** | Built-in, no extra gems | Requires `sidekiq-unique-jobs` gem |
| **Locking mechanism** | DB semaphore (counting semaphore) | Redis lock (unique lock) |
| **FIFO guarantee** | ✅ Yes — blocked jobs released in `priority ASC, job_id ASC` order | ⚠️ Partial — depends on lock type and Redis ordering |
| **Per-key concurrency** | `to: N` with dynamic `key` lambda | `concurrency: N` with `unique_args` lambda |
| **Duration guarantee** | `duration:` option | `lock_ttl:` option |
| **Monitoring** | Flightdeck UI at `/jobs` shows blocked executions | Sidekiq Web UI shows queue depth |
| **Worker isolation** | Dedicated worker in `queue.yml` with `threads: 1` | Dedicated queue in `sidekiq.yml` with weight |

---

## ✅ Best Practices

1. **Use `limits_concurrency` with a dedicated queue** — The combination of `threads: 1` worker + `limits_concurrency to: 1` provides defense-in-depth against concurrent execution.
2. **Set a reasonable `duration`** — Should be longer than your longest expected job runtime. If a job exceeds the duration, the semaphore expires and a blocked job may start, breaking the sequential guarantee.
3. **Guard against stale state in `perform`** — Always check if the resource is still in a valid state before processing (e.g., `return if otp_request.verified?`). A job may be blocked for a while, and by the time it runs, the state may have changed.
4. **Use meaningful concurrency keys** — The key determines which jobs share a semaphore. Use resource IDs (`user_id`, `application_id`) to scope concurrency per resource.
