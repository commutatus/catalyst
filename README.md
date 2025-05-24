# CmAdmin

[![Gem Version](https://badge.fury.io/rb/cm-admin.svg)](https://badge.fury.io/rb/cm-admin)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
[![Ruby](https://img.shields.io/badge/ruby-%3E%3D%203.3.0-red.svg)](https://www.ruby-lang.org/)
[![Rails](https://img.shields.io/badge/rails-%3E%3D%207.0-red.svg)](https://rubyonrails.org/)

A robust and feature-rich admin panel gem for Ruby on Rails applications. CmAdmin provides a streamlined and efficient solution for building customized admin panels with precision and ease.

## ✨ Features

- **Quick Setup**: Get your admin panel running in minutes
- **Role Management**: Built-in user roles and permissions system
- **Email Templates**: Customizable email template management
- **Cron Jobs**: Integrated job scheduling with Sidekiq
- **File Uploads**: Support for file attachments and uploads
- **Custom Filters**: Advanced filtering capabilities
- **Date Formatting**: Flexible date and time formatting options
- **Ajax Integration**: Select2 integration for better UX
- **Show/Hide Content**: Dynamic content visibility controls
- **Export Functionality**: Built-in data export capabilities
- **Responsive Design**: Mobile-friendly admin interface

## 🚀 Quick Start

### Installation

Add this line to your application's Gemfile:

```ruby
gem 'cm-admin'
```

And then execute:

```bash
bundle install
```

Or install it yourself as:

```bash
gem install cm-admin
```

### Setup

Generate the admin panel in your Rails application:

```bash
rails g cm_admin:install
```

This will create the necessary files and configurations to get started.

## 📖 Documentation

- **[Complete Documentation](https://docs.cm-admin.commutatus.com/)** - Comprehensive guides and API reference
- **[Demo Application](http://cm-admin.labs.commutatus.com)** - Live demo to explore features
- **[Demo Repository](https://github.com/commutatus/cm-admin-panel-demo)** - Example implementation

### Feature Guides

- [Role Management](docs/RoleManagement.md) - User roles and permissions
- [Email Templates](docs/CmAdminEmail.md) - Customizable email system
- [Cron Job Setup](docs/CronJobSetup.md) - Background job scheduling
- [Custom Filters](docs/CustomFilterMethod.md) - Advanced filtering
- [Date Formatting](docs/CmDateFormat.md) - Date and time utilities
- [Show/Hide Content](docs/ShowHideContent.md) - Dynamic content controls
- [Select2 Integration](docs/ListingSelectTwoAjax.md) - Enhanced select inputs
- [Alert System](docs/AddingAlert.md) - Notification management

## 🛠️ Requirements

- **Ruby**: >= 3.3.0
- **Rails**: >= 7.0
- **Dependencies**: Sidekiq, Pundit, Pagy, and more (see gemspec for full list)

## 🔧 Development

After checking out the repo, run `bin/setup` to install dependencies:

```bash
bin/setup
```

Run the test suite:

```bash
rake spec
```

Start an interactive console:

```bash
bin/console
```

Install the gem locally:

```bash
bundle exec rake install
```

### Documentation

Any markdown and ruby files added to the `docs/` folder will be automatically included in the yard documentation.

## 🚢 Deployment

To release a new version of the gem, use GitHub Actions:

1. Go to the **Actions** tab in your repository
2. Click on the **Bump Gem** workflow
3. Click **Run workflow**
4. Choose the **Bump Type** (patch, minor, major)
5. Click **Run Workflow**

This will automatically bump the version and push the changes to the repository.

## 🤝 Contributing

We welcome contributions! Here's how you can help:

1. Fork the repository
2. Create your feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add some amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

Bug reports and pull requests are welcome on [GitHub](https://github.com/commutatus/cm-admin).

## 📄 License

The gem is available as open source under the terms of the [MIT License](https://opensource.org/licenses/MIT).

## 👥 Authors

- **Michael** - [mkv@commutatus.com](mailto:mkv@commutatus.com)
- **Anbazhagan** - [anbublacky@gmail.com](mailto:anbublacky@gmail.com)
- **Ayza** - [ayza@commutatus.com](mailto:ayza@commutatus.com)
- **Barath** - [barath@commutatus.com](mailto:barath@commutatus.com)
- **Pranav** - [pranav@commutatus.com](mailto:pranav@commutatus.com)
- **Mahaveer** - [mahaveer@commutatus.com](mailto:mahaveer@commutatus.com)
- **Austin** - [austin@commutatus.com](mailto:austin@commutatus.com)

---

<p align="center">
  Made with ❤️ by <a href="https://commutatus.com">Commutatus</a>
</p>
