export function recordOnboardingEvent(key, event) {
  return fetch(
    `${window.catalystConfig.mountPath}/onboardings/${key}/${event}`,
    {
      method: "POST",
      keepalive: true,
      headers: {
        "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]')
          ?.content,
      },
    },
  );
}
