require "rails_helper"

RSpec.describe Catalyst::Mcp::FormInput do
  let(:ct_model) { Catalyst::Model.find_by(name: "DemoForm") }
  let(:new_action) { Catalyst::Models::Action.find_by(ct_model, name: "new") }
  let(:entities) do
    action = new_action
    [
      Catalyst::Models::Section.new("Details", action, ct_model, nil, nil, nil) do
        form_field :name, input_type: :string, is_required: true
        form_field :age, input_type: :integer
        form_field :is_active, input_type: :switch, default_value: true
        form_field :is_featured, input_type: :check_box
        form_field :description, input_type: :text, display_if: ->(record) { record.is_active? }
        form_field :price, input_type: :decimal, disabled: ->(record) { record.is_featured? }
        form_field :preference, input_type: :string, display_if: ->(_record, params) { params.dig(:demo_form, :age).to_i > 30 }
        form_field :api_token, input_type: :string, default_value: :select_options_for_is_active
        form_field :renewal_date, input_type: :hidden, default_value: proc { Date.new(2030, 1, 1) }
        form_field :position, input_type: :hidden
        form_field :birth_date, input_type: :hidden, default_value: proc { Date.new(2000, 1, 1) },
          display_if: ->(record) { record.is_active? }
        form_field :image, input_type: :single_file_upload
        form_field :status, input_type: :single_select, helper_method: :select_options_for_demo_form_status
        form_field :currency_id, input_type: :single_select, helper_method: :select_options_for_currency
        form_field :tag_ids, input_type: :multi_select, helper_method: :select_options_for_tag_ids
        form_field :category_ids, input_type: :checkbox_group, helper_method: :select_options_for_category

        nested_form_section "Contact", display_if: ->(record) { record.age.to_i >= 18 } do
          form_field :email, input_type: :email
        end

        row do
          form_field :phone, input_type: :phone
          section "Row section", display_if: ->(record) { record.is_featured? } do
            form_field :theme_color, input_type: :color_picker
          end
        end

        nested_form_field :constant_maps, is_creatable: ->(record) { record.name != "locked" } do
          form_field :constant_id, input_type: :single_select, helper_method: :select_options_for_tag
          form_field :file, input_type: :single_file_upload
        end
      end,
      Catalyst::Models::Section.new("Hidden", action, ct_model, ->(record) { record.is_featured? }, nil, nil) do
        form_field :form_url, input_type: :string
      end
    ]
  end
  let(:form_input) { described_class.new(DemoForm, entities) }
  let(:all_args) do
    {
      "name" => "Form", "is_active" => false, "is_featured" => false, "age" => 10,
      "description" => "Desc", "price" => 10, "preference" => "x", "email" => "a@b.co",
      "phone" => "123", "theme_color" => "#fff", "form_url" => "https://x.co"
    }
  end

  describe "#schema" do
    let(:schema) { form_input.schema.deep_stringify_keys }
    let(:properties) { schema["properties"] }

    it "collects fields from sections, nested sections, rows and sections inside rows" do
      expect(properties.keys).to include("name", "description", "email", "phone", "theme_color", "form_url")
    end

    it "marks fields required by is_required, presence validators or non-optional belongs_to" do
      expect(schema["required"]).to eq(["name", "age"])
      expect(properties["constant_maps_attributes"]["items"]["required"]).to eq(["constant_id"])
    end

    it "skips hidden fields" do
      expect(properties.keys).not_to include("renewal_date", "position", "birth_date")
    end

    it "describes file upload fields as base64 or url objects" do
      expect(properties["image"]["type"]).to eq("object")
      expect(properties["image"]["properties"].keys).to include("base64", "filename", "content_type", "url")
    end

    it "exposes the helper method for multi-value fields" do
      expect(properties["tag_ids"]).to include("type" => %w[array null])
      expect(properties["tag_ids"]).to include("x-helper-method" => "select_options_for_tag_ids")
    end

    it "exposes nested form fields as <association>_attributes" do
      nested = properties["constant_maps_attributes"]
      expect(nested["type"]).to eq("array")
      expect(nested["items"]["properties"].keys).to eq(["constant_id", "file"])
      expect(nested["items"]["properties"]["constant_id"]).to include("x-helper-method" => "select_options_for_tag", "x-model-name" => "ConstantMap")
    end

    it "builds the DemoForm new schema including its nested constant maps" do
      real = described_class.for_new_action(ct_model).schema.deep_stringify_keys
      expect(real["properties"]).to include("constant_maps_attributes")
    end
  end

  describe "#invoke_helper" do
    it "invokes built-in filter option helpers" do
      record = Catalyst::PlatformSetting.new(name: "Login Layout")

      options = form_input.send(:invoke_helper, :ct_platform_setting_value_options, record, :value)

      expect(options).to eq(%w[background_image split_screen])
    end
  end

  describe "#attributes_for" do
    it "drops fields whose own, section or nested section display_if is false" do
      attributes = form_input.attributes_for(all_args)

      expect(attributes.keys).not_to include("description", "email", "theme_color", "form_url")
      expect(attributes).to include("name" => "Form", "phone" => "123", "price" => 10)
    end

    it "keeps conditional fields once the input satisfies their conditions" do
      attributes = form_input.attributes_for(all_args.merge("is_active" => true, "is_featured" => true, "age" => 40))

      expect(attributes).to include("description" => "Desc", "email" => "a@b.co", "theme_color" => "#fff",
        "form_url" => "https://x.co", "preference" => "x")
    end

    it "evaluates display_if against form default values" do
      attributes = form_input.attributes_for(all_args.except("is_active"))

      expect(attributes).to include("is_active" => true, "description" => "Desc")
    end

    it "drops disabled fields" do
      expect(form_input.attributes_for(all_args.merge("is_featured" => true)).keys).not_to include("price")
    end

    it "resolves symbol defaults on input fields through the custom helper" do
      attributes = form_input.attributes_for(all_args)

      expect(attributes["api_token"]).to eq([["Active", "true"], ["Inactive", "false"]])
    end

    it "applies defaults for visible hidden fields" do
      attributes = form_input.attributes_for(all_args)

      expect(attributes).to include("renewal_date" => Date.new(2030, 1, 1))
    end

    it "converts base64 file values into attachables" do
      attributes = form_input.attributes_for(all_args.merge("image" => {"base64" => Base64.strict_encode64("png"), "filename" => "logo.png"}))

      expect(attributes["image"].original_filename).to eq("logo.png")
      expect(attributes["image"].read).to eq("png")
    end

    it "rejects file values that are not objects" do
      record = DemoForm.new
      expect { form_input.attributes_for(all_args.merge("image" => "nope"), record:) }.to raise_error(ActiveRecord::RecordInvalid)
      expect(record.errors[:base]).to include("file must be an object with signed_id, base64 or url")
    end

    it "ignores supplied values for hidden fields and always sends the resolved value" do
      attributes = form_input.attributes_for(all_args.merge("renewal_date" => "1999-01-01", "position" => 99))

      expect(attributes).to include("renewal_date" => Date.new(2030, 1, 1), "position" => 0)
    end

    it "sends hidden fields only when their display_if passes" do
      expect(form_input.attributes_for(all_args).keys).not_to include("birth_date")
      expect(form_input.attributes_for(all_args.merge("is_active" => true))).to include("birth_date" => Date.new(2000, 1, 1))
    end

    it "permits only declared nested fields" do
      tag = FactoryBot.create(:constant, :tag)
      attributes = form_input.attributes_for(all_args.merge("constant_maps_attributes" => [{"constant_id" => tag.id, "mappable_id" => 99}]))

      expect(attributes["constant_maps_attributes"]).to eq([{"constant_id" => tag.id}])
    end

    it "drops nested rows when is_creatable is false" do
      attributes = form_input.attributes_for(all_args.merge("name" => "locked", "constant_maps_attributes" => [{"constant_id" => 1}]))

      expect(attributes.keys).not_to include("constant_maps_attributes")
    end

    it "accepts select values within the helper method options" do
      currency = FactoryBot.create(:constant, :currency)
      category = FactoryBot.create(:constant, :category)
      attributes = form_input.attributes_for(all_args.merge(
        "status" => "published", "currency_id" => currency.id, "tag_ids" => [1, 2], "category_ids" => [category.id]
      ))

      expect(attributes).to include("status" => "published", "currency_id" => currency.id,
        "tag_ids" => [1, 2], "category_ids" => [category.id])
    end

    it "rejects single select values outside the helper method options" do
      tag = FactoryBot.create(:constant, :tag)

      expect { form_input.attributes_for(all_args.merge("currency_id" => tag.id)) }
        .to raise_error(ActiveRecord::RecordInvalid, /invalid option/)
    end

    it "rejects multi select values outside the helper method options" do
      expect { form_input.attributes_for(all_args.merge("tag_ids" => [1, 99])) }
        .to raise_error(ActiveRecord::RecordInvalid, /99/)
    end

    it "rejects checkbox group values outside the helper method options" do
      tag = FactoryBot.create(:constant, :tag)

      expect { form_input.attributes_for(all_args.merge("category_ids" => [tag.id])) }
        .to raise_error(ActiveRecord::RecordInvalid, /Category ids/)
    end

    it "rejects enum values that assignment cannot cast" do
      expect { form_input.attributes_for(all_args.merge("status" => "bogus")) }
        .to raise_error(ActiveRecord::RecordInvalid, /bogus/)
    end

    it "treats blank select values as no selection" do
      attributes = form_input.attributes_for(all_args.merge("currency_id" => "", "tag_ids" => []))

      expect(attributes).to include("currency_id" => "", "tag_ids" => [])
    end

    it "rejects nested select values outside the helper method options" do
      currency = FactoryBot.create(:constant, :currency)

      expect {
        form_input.attributes_for(all_args.merge("constant_maps_attributes" => [{"constant_id" => currency.id}]))
      }.to raise_error(ActiveRecord::RecordInvalid)
    end

    context "with a fetch_config field" do
      let(:entities) do
        action = new_action
        [
          Catalyst::Models::Section.new("Details", action, ct_model, nil, nil, nil) do
            form_field :user_id, input_type: :single_select, helper_method: :select_options_for_user,
              fetch_config: {model: "User", scope_name: "catalyst_search"}
          end
        ]
      end

      it "accepts values outside the helper options without option validation" do
        attributes = form_input.attributes_for({"user_id" => "999"})

        expect(attributes).to include("user_id" => "999")
      end
    end
  end

  describe "foreign key exposure" do
    let(:blog_post_ct_model) { Catalyst::Model.find_by(name: "BlogPost") }
    let(:blog_post_form) { described_class.for_new_action(blog_post_ct_model) }

    it "exposes belongs_to foreign keys missing from the form as optional inputs" do
      schema = blog_post_form.schema.deep_stringify_keys

      expect(schema["properties"]["user_id"]).to include(
        "type" => %w[string integer null],
        "x-model-name" => "User",
        "description" => a_string_including("ID of the associated User record")
      )
      expect(schema["required"]).not_to include("user_id")
    end

    it "does not expose foreign keys already declared as form fields" do
      schema = blog_post_form.schema.deep_stringify_keys

      expect(schema["properties"]["blog_category_id"]).to include("x-helper-method" => "select_options_for_blog_category")
    end

    it "does not expose foreign keys on edit forms" do
      schema = described_class.for_edit_action(blog_post_ct_model).schema.deep_stringify_keys

      expect(schema["properties"].keys).not_to include("user_id")
    end

    it "does not expose audit foreign keys" do
      schema = described_class.for_new_action(Catalyst::Model.find_by(name: "Catalyst::Role")).schema.deep_stringify_keys

      expect(schema["properties"].keys).not_to include("created_by_id")
    end

    it "assigns foreign key values passed as arguments" do
      user = FactoryBot.create(:user)
      attributes = blog_post_form.attributes_for({"title" => "Post", "user_id" => user.id})

      expect(attributes).to include("user_id" => user.id)
    end
  end

  describe "editing mode" do
    let(:form_input) { described_class.new(DemoForm, entities, editing: true) }
    let(:record) do
      FactoryBot.create(:demo_form, name: "Existing", is_active: false, position: 5, renewal_date: Date.new(2026, 5, 5))
    end

    it "does not apply form defaults to unsubmitted fields" do
      attributes = form_input.attributes_for(all_args.except("is_active", "api_token"), record:)

      expect(attributes.keys).not_to include("is_active", "api_token")
    end

    it "resolves hidden fields to the record's current value instead of their default" do
      attributes = form_input.attributes_for(all_args, record:)

      expect(attributes).to include("position" => 5, "renewal_date" => record.renewal_date)
      expect(attributes.keys).not_to include("birth_date")
    end

    it "updates existing nested rows matched by id and passes _destroy through" do
      child = record.constant_maps.create!(constant: FactoryBot.create(:constant, :tag))
      new_tag = FactoryBot.create(:constant, :tag)
      attributes = form_input.attributes_for(
        all_args.merge("constant_maps_attributes" => [
          {"id" => child.id, "constant_id" => new_tag.id},
          {"id" => child.id, "_destroy" => "1"}
        ]), record:
      )

      expect(attributes["constant_maps_attributes"]).to eq([
        {"constant_id" => new_tag.id, "id" => child.id},
        {"id" => child.id, "_destroy" => "1"}
      ])
    end

    it "still gates brand new nested rows on is_creatable" do
      attributes = form_input.attributes_for(
        all_args.merge("name" => "locked", "constant_maps_attributes" => [{"constant_id" => 1}]), record:
      )

      expect(attributes.keys).not_to include("constant_maps_attributes")
    end
  end

  describe "dynamic fields" do
    let(:dynamic_builder) do
      proc do |_record, _assoc_record|
        form_field "data[title]", input_type: :string
        form_field "data[views]", input_type: :integer
        form_field "data[cover]", input_type: :single_file_upload
        form_field "data[status]", input_type: :single_select, helper_method: :select_options_for_data_status
        form_field "data[secret]", input_type: :string, display_if: ->(item) { item.is_featured? }
        form_field :mood, input_type: :string
      end
    end
    let(:dynamic_section) do
      Catalyst::Models::Section.new("Content", new_action, ct_model, nil, nil, nil, nil, dynamic: true, &dynamic_builder)
    end
    let(:dynamic_form) { described_class.new(DemoForm, [dynamic_section], loose_attributes: {"data" => :object}) }

    describe "#schema" do
      it "exposes loose attributes as free-form objects" do
        properties = dynamic_form.schema.deep_stringify_keys["properties"]

        expect(properties["data"]).to include("type" => "object", "additionalProperties" => true)
      end

      it "counts loose attributes as inputs" do
        expect(described_class.new(DemoForm, [], loose_attributes: {"data" => :object}).any_input?).to be(true)
      end

      it "maps additional_permitted_fields to loose attribute kinds" do
        allow(ct_model).to receive(:additional_permitted_fields).and_return([{data: {}, meta: []}, :legacy_flag])

        expect(described_class.loose_attributes_for(ct_model)).to eq(
          "data" => :object, "meta" => :array, "legacy_flag" => :any
        )
      end
    end

    describe "#attributes_for" do
      it "evaluates dynamic sections against the record and assigns nested values" do
        attributes = dynamic_form.attributes_for({"data" => {"title" => "Hi", "views" => 3}, "mood" => "calm"})

        expect(attributes["data"]).to eq({"title" => "Hi", "views" => 3})
        expect(attributes["mood"]).to eq("calm")
      end

      it "reads fields from rows and nested sections inside a dynamic section" do
        section = Catalyst::Models::Section.new("Content", new_action, ct_model, nil, nil, nil, nil, dynamic: true) do |_record, _assoc|
          row { form_field "data[title]", input_type: :string }
          nested_form_section("Extra", display_if: ->(item) { item.is_featured? }) do
            form_field "data[note]", input_type: :string
          end
        end
        form = described_class.new(DemoForm, [section], loose_attributes: {"data" => :object})

        expect(form.attributes_for({"data" => {"title" => "Hi", "note" => "n", "other" => 1}})["data"])
          .to eq({"title" => "Hi", "other" => 1})
        expect(form.attributes_for({"data" => {"note" => "n"}}, record: DemoForm.new(is_featured: true))["data"])
          .to eq({"note" => "n"})
      end

      it "keeps keys with no matching dynamic field for the model to validate" do
        attributes = dynamic_form.attributes_for({"data" => {"unknown" => "x"}})

        expect(attributes["data"]).to eq({"unknown" => "x"})
      end

      it "drops dynamic values whose field display_if fails" do
        attributes = dynamic_form.attributes_for({"data" => {"title" => "Hi", "secret" => "s"}})

        expect(attributes["data"]).to eq({"title" => "Hi"})
      end

      it "keeps dynamic values whose field display_if passes" do
        attributes = dynamic_form.attributes_for({"data" => {"secret" => "s"}}, record: DemoForm.new(is_featured: true))

        expect(attributes["data"]).to eq({"secret" => "s"})
      end

      it "converts base64 file values inside loose attributes into attachables" do
        attributes = dynamic_form.attributes_for(
          {"data" => {"cover" => {"base64" => Base64.strict_encode64("png"), "filename" => "logo.png"}}}
        )

        expect(attributes["data"]["cover"].original_filename).to eq("logo.png")
      end

      it "converts signed upload blobs inside loose attributes into signed blob ids" do
        user = FactoryBot.create(:user)
        Current.user = user
        ActiveStorage::Current.url_options = {host: "www.example.com"}
        checksum = Digest::MD5.base64digest("png")
        request = Catalyst::Mcp::Upload.request_upload(filename: "logo.png", byte_size: 3, checksum:)
        ActiveStorage::Blob.find_signed(request[:signed_id], purpose: Catalyst::Mcp::Upload::SIGNED_ID_PURPOSE)
          .upload_without_unfurling(StringIO.new("png"))

        attributes = dynamic_form.attributes_for({"data" => {"cover" => {"signed_id" => request[:signed_id]}}})

        blob = ActiveStorage::Blob.find_signed(request[:signed_id], purpose: Catalyst::Mcp::Upload::SIGNED_ID_PURPOSE)
        expect(attributes["data"]["cover"]).to eq(blob.signed_id)
      ensure
        Current.reset
        ActiveStorage::Current.url_options = nil
      end

      it "leaves plain string values of dynamic file fields untouched" do
        attributes = dynamic_form.attributes_for({"data" => {"cover" => "media-123"}})

        expect(attributes["data"]["cover"]).to eq("media-123")
      end

      it "rejects dynamic select values outside the helper options" do
        expect { dynamic_form.attributes_for({"data" => {"status" => "bogus"}}) }
          .to raise_error(ActiveRecord::RecordInvalid, /bogus/)
      end

      it "accepts dynamic select values within the helper options" do
        attributes = dynamic_form.attributes_for({"data" => {"status" => "live"}})

        expect(attributes["data"]["status"]).to eq("live")
      end

      it "passes loose values through untouched when no dynamic fields resolve to them" do
        loose_form = described_class.new(DemoForm, [], loose_attributes: {"data" => :object})

        expect(loose_form.attributes_for({"data" => {"any" => 1}})["data"]).to eq({"any" => 1})
      end

      it "does not send the attribute when the argument is absent" do
        expect(dynamic_form.attributes_for({}).keys).not_to include("data")
      end
    end
  end
end
