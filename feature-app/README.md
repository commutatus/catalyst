# Catalyst - Starter Pack

This is a repository to start all backend projects at Commutatus, once you complete the following set of tasks, you should be up and running; including deployment to Hatchbox in about 30 minutes!

Things to do

- Find and replace all instances of the word `CHANGE_ME` in the project.
- In `/config`, rename the `database.config.template` to `database.config`
- Run `EDITOR='nano' rails credentials:edit --environment production`; `EDITOR='nano' rails credentials:edit --environment staging`; `EDITOR='nano' rails credentials:edit --environment development`
- You can take the template from the file located in `config/credentials/environment.yml.enc.template`; remember to delete this file.
- There are project settings on `application.rb`, fill them out.
- Login to Postmark, create a server, and get the API token, add that to the credentials file.
- On the Postmark Server, titled, "Starter Pack", click on the `Templates` tab.
- Click on `Push to another server`, push all layouts and templates to the server you created for this project
- Run `rails db:create`, `rails db:setup`, `rails s` - and you should have a server up and running!
- Configure [Request Queue Time](https://github.com/commutatus/cmadmin-starterpack/wiki/Add-Request-Queuing-in-Scout-APM).
- Configure [Slack Notifications for Hatchbox Deployments](https://github.com/commutatus/cm-admin-starterpack/wiki/Slack-notifications-for-Hatchbox-Deployments)
- Delete this part of the ReadMe file and fill the Project's Read me below!

# Project Name

[](https://github.com/commutatus/cmadmin-starterpack/blob/main/README.md#project-name)

This is a sample description of the project, just mention a line about the client and say it's their Admin Panel or API

---

**Platform Architecture**

- The platform implements a public GraphQL API.
- Authentication is managed via an access_token which is sent as an Authorization Header.
- User Interfaces consumes the GraphQL API
- The admin panel of the project is built on Catalyst, which is a gem managed by Commutatus

---

**Tech Stack**

- Ruby on Rails

---

**System Requirements**

- [Ruby](https://www.ruby-lang.org/en/downloads/) version **3.3.0** or above.
- [Imagemagick](https://imagemagick.org/) for image processing

---

**Third Party Tools**

- [Postmark](https://postmarkapp.com/) for transactional emails.
- [AWS S3](https://aws.amazon.com/s3/) for Storage

---

**Deployment**

- Deployments are triggered to Hatbox via an their "Automated Deployment" feature

---

**Credentials**

- Postmark API Key
- AWS Access Key & Secret
- Airbrake Project Key
- Scout APM key

---

**Running locally**

- To run this project in localhost, do the following:
  - `bundle install`
  - `rails db:setup`
  - `rails s`
- To seed the database run `rails db:seed`
