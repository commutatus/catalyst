[![Tests](https://github.com/commutatus/catalyst/actions/workflows/test.yml/badge.svg?branch=main)](https://github.com/commutatus/catalyst/actions/workflows/test.yml)
[![License](https://img.shields.io/github/license/commutatus/catalyst)](LICENSE)

## How to contribute to Catalyst

By taking part, you agree to follow our [Code of Conduct](CODE_OF_CONDUCT.md).

#### **Did you find a bug?**

- **Do not open a GitHub issue if the bug is a security vulnerability.** Report it privately through [GitHub security advisories](https://github.com/commutatus/catalyst/security/advisories/new) instead.

- **Make sure the bug was not already reported** by searching the [Issues](https://github.com/commutatus/catalyst/issues).

- If you can't find an open issue for the problem, [open a new one](https://github.com/commutatus/catalyst/issues/new/choose) using the **Bug report** template. Include a **clear title and description**, the Catalyst, Ruby and Rails versions, and the **model DSL** (the `catalyst do … end` block) or a **failing spec** that shows the problem.

#### **Did you write a patch that fixes a bug?**

- Open a pull request against `main` and fill in the template.

- Make sure the description explains the problem and the fix, and links the issue if there is one.

- Add or update specs under `feature-app/spec/`. Every spec runs in `feature-app/`, a Rails app that mounts the engine.

#### **Do you intend to add a new feature or change an existing one?**

- Open an issue with the **Feature request** template first, so we can agree on the approach before you write the code.

- Changes to the model DSL should keep existing host apps working. If they can't, include an upgrade note in `docs-site/docs/upgrading/`.

#### **Did you fix whitespace, format code, or make a purely cosmetic patch?**

Changes that are only cosmetic and add nothing to the stability, functionality or testability of Catalyst will generally not be accepted.

#### **Setting up and running the tests**

Follow the [local setup guide](docs-site/docs/contributing/local-setup.md). In short:

```bash
mise install                      # Ruby and Node versions from .tool-versions
cd feature-app
bundle install
cp config/database.yml.ci config/database.yml   # needs PostgreSQL 17
RAILS_ENV=test bundle exec rails db:create db:migrate
bundle exec rspec spec/path/to/your_spec.rb
```

The suite runs against Rails 8.1 and the Rails `main` branch through [Appraisal](https://github.com/thoughtbot/appraisal); CI runs Rails 8.1 on Ruby 4.0 and 4.1, and Rails `main` on Ruby 4.0. The [version support process](docs-site/docs/contributing/version-support.md) explains how these versions are kept current.

#### **Code style and commits**

- Ruby: [StandardRB](https://github.com/standardrb/standard) (`bundle exec standardrb <files>` from `feature-app/`), including the `Catalyst/*` cops for the model DSL.
- JavaScript and SCSS: `npm run lint` and `npm run format`. Use DOM APIs; jQuery is not allowed.
- New UI is built as [ViewComponents](https://viewcomponent.org) under `app/components/catalyst/`, each with a spec and a Lookbook preview.
- Commit messages follow [Conventional Commits](https://www.conventionalcommits.org/), e.g. `fix(filters): keep selected values after reload`.
- Sign off every commit with `git commit -s` to certify the [Developer Certificate of Origin](https://developercertificate.org/).

#### **Do you want to improve the documentation?**

- The docs site lives in `docs-site/docs/`. Run it with `cd docs-site && npm ci && npm start`.

#### **License**

Catalyst is licensed under the [Apache License 2.0](LICENSE). Contributions you submit are licensed under the same terms.

Thanks! :heart:

Catalyst Team
