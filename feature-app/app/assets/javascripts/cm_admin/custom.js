document.addEventListener("turbo:load", () => {
  const jobApplicationForm = document.getElementById("new_job_application");
  if (!jobApplicationForm) return;

  const jobSelect = jobApplicationForm.querySelector(
    'select[name="job_application[job_id]"]'
  );
  if (!jobSelect) return;

  jobSelect.addEventListener("change", (event) => {
    const jobId = event.target.value;
    if (!jobId) return;

    const mountPath = window.cmAdminConfig?.mountPath || "";

    const query = new URLSearchParams({
      associated_class: "job",
      associated_id: jobId,
      foreign_key: "job_id",
      referrer: `${mountPath}/jobs/${jobId}/job_applications`,
    });

    window.hasUnsavedChanges = false;
    window.location.href = `${mountPath}/job_applications/new?${query}`;
  });
});
