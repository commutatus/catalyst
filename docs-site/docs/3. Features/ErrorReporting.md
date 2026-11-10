# Error reporting

cm-admin reports the errors it rescues through `Rails.error` with `source: "cm_admin"`. Inside cm-admin, use
`CmAdmin.report_error(error, **context)`.

- **Airbrake / Errbit:** nothing to do. When the `airbrake` gem is loaded, cm-admin forwards its own errors to
  `Airbrake.notify`.
- **Sentry:** set `config.rails.register_error_subscriber = true` in your Sentry initialiser. It defaults to
  `false`, and without it cm-admin's errors are not sent.
