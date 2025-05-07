# 🕒 **Cron Job Setup Documentation**
---

## 📌 Overview

The **CM Cron Job** feature allows you to manage scheduled tasks directly within the `cm-admin` interface.
You can **create**, **edit**, **enable**, **disable**, **execute**, and **view logs** for each cron job.

---

## ✨ Features

* 🔍 **Filters**: Search by **name**, **status**, **last run time**, and **last run status**.
* 📊 **Sortable Columns**: Sort cron jobs by **name**, **updated time**, or **created time**.
* ⚙️ **Custom Actions**:

  * ✅ Enable or ❌ Disable a cron job.
  * ▶️ Manually execute a cron job.
* 🔎 **Detailed Views**:

  * See job **details**: name, cron string, command, status, last run time, and output.
  * Access detailed **logs** for each cron job.

---

## 🛠️ Setup Instructions

### 1. 🧱 Add Cron Job Model

Ensure the following models are included in your application:

* `CmCronJob`
* `CmCronJobLog`

---

### 2. 🔗 Sidekiq Integration

1. Run database migrations:

   ```bash
   rails db:migrate
   ```

2. Start **Sidekiq** to process background jobs.

---

### 3. 🧩 Custom Actions

Defined in the `CmAdmin::CmCronJob` concern:

* 🚫 **Disable Job**: Deactivates a job.
* 🟢 **Enable Job**: Activates a disabled job.
* 🔄 **Execute Job**: Triggers the job manually.
* 🗑️ **Delete Job**: Removes the job from the system.

> ⚠️ **Note**: New cron jobs are **disabled by default**. Click **Enable** to activate.

---

### 4. 📄 Cron Job Log Creation

View job logs in the **Logs** tab:

* 🕑 Start and completion times.
* 📈 Job status.
* 🔍 Detailed log links.

---

## 🧪 Example Usage

### ➕ Adding a New Cron Job

1. Go to the **Add Cron Job** page.

2. Fill in the following:

   * 🏷️ **Name**: Unique name for the job.
   * 🕰️ **Cron String**: Define the schedule (use standard or special strings):

     * `@hourly` – Every hour
     * `@daily` – Every day
     * `@weekly` – Every week
     * `@monthly` – Every month
     * `@yearly` – Every year
   * 💻 **Command**: Command to execute.

3. Click **Save** ✅ to create the job.

---

### ✏️ Editing a Cron Job

1. Open the **Edit Cron Job** page.
2. Update fields as needed.
3. Click **Save** 💾 to apply changes.

---

### 📜 Viewing Logs

1. Go to the **Logs** tab on the cron job’s detail page.
2. Review:

   * ⏱️ Start and completion times
   * 📊 Execution status
   * 🔗 Log output links

---

## ✅ Conclusion

The **CM Cron Job** feature in `cm-admin` offers a powerful, user-friendly interface to manage automated tasks with ease. Follow the steps above to get started and ensure smooth task scheduling in your application! 🚀
