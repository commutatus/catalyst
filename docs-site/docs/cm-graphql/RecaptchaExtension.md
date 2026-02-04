## RecaptchaExtension

To use recaptcha extension in the graphql field, add the following line in the field:

```ruby
  field :login,
          mutation: Mutations::Auth::Login,
          extensions: [
            CmGraphql::Extensions::RecaptchaExtension
          ]
  # With options
  field :login,
          mutation: Mutations::Auth::Login,
          extensions: [
            { CmGraphql::Extensions::RecaptchaExtension => { action: 'login', minimum_score: 0.5 } }
          ]
```

## Sample request

```ruby
mutation Login {
    login(input: { 
        email: "anbu+5@commutatus.com"
    }, recaptchaToken: "recaptcha_token") {
        accessToken
        expiresAt
    }
}
```

## Arguments:
- `action`: Action name. It will be mandatory unless field_name and action passed are not same. For eg: login is the field_name, so the action option can be ignored.
- `minimum_score`: Minimum score for recaptcha. It will be optional. If not provided, it will use the RECAPTCHA_MINIMUM_SCORE constant.


## Credentials
Please create google recaptcha account from [google console](https://www.google.com/recaptcha/admin)
Please update the credentials for recaptcha, format will be 
```ruby
gcp:
  recaptcha_site_key: 'your_site_key'
  recaptcha_secret_key: 'your_secret_key'
```

To override the minimum score for recaptcha instead of using options, add the following line in `config/initializers/constants.rb`:
```ruby
RECAPTCHA_MINIMUM_SCORE = 0.5
```


## Note
- RecaptchaExtension verfier module is derived from the gem [recaptcha](https://github.com/ambethia/recaptcha)
- Make sure the file `app/graphql/mutations/base_mutations.rb` contains resolve method.
```ruby
module Mutations
  class BaseMutation < GraphQL::Schema::RelayClassicMutation
    ...
    ...

    def resolve(**args)
      perform(**args)
    end
  end
end
```
