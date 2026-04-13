---
trigger: glob
globs: app/models/**/*
---

# Validations

For each active record model make sure to add sensible validations
1. For date of birth fields make sure to prevent future dates
2. For email fields normalize email to downcase and ensure that email is unique. normalize email like this `normalizes :email, with: ->(email) { email&.downcase }`
3. If there are fields for start and end date on a model; then add a validation that the start date cannot be greater than the end date.