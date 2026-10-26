require 'rails_helper'

RSpec.describe CmAdmin::DemoFormController, type: :controller do
  include Devise::Test::ControllerHelpers

  let(:default_params) { { use_route: 'cm_admin/demo_forms' } }
  let(:user) { FactoryBot.create(:admin_user) }
  let!(:constant) { FactoryBot.create(:constant) }

  before do
    allow_any_instance_of(CmRole).to receive(:update_trackable_column)
    sign_in user
  end

  def current_draft
    CtFormDraft.for_owner(user).order(:created_at).last
  end

  describe 'nested form fields on a progressive step' do
    it 'retains nested attributes in the draft state' do
      post :create, params: merge_params(
        step: 6,
        demo_form: {
          name: 'Test Form', age: 30, user_id: user.id,
          constant_maps_attributes: { '0' => { constant_id: constant.id } }
        }
      )

      draft = current_draft
      expect(draft).to be_present
      nested = draft.data['constant_maps_attributes'].values.first
      expect(nested['constant_id'].to_i).to eq(constant.id)
    end

    it 'creates nested records when the final step is submitted' do
      post :create, params: merge_params(
        step: 6,
        demo_form: {
          name: 'Test Form', age: 30, user_id: user.id,
          constant_maps_attributes: { '0' => { constant_id: constant.id } }
        }
      )

      expect do
        post :create, params: merge_params(
          step: 7,
          demo_form: { email: 'nested@example.com' }
        )
      end.to change(ConstantMap, :count).by(1)

      demo_form = DemoForm.last
      expect(demo_form.constant_maps.first.constant_id).to eq(constant.id)
      expect(current_draft).to be_nil
    end

    it 'allows destroying nested records through the edit wizard' do
      demo_form = FactoryBot.create(:demo_form, user:)
      constant_map = FactoryBot.create(:constant_map, mappable: demo_form, constant:)

      patch :update, params: merge_params(
        id: demo_form.id,
        step: 5,
        demo_form: {
          constant_maps_attributes: { '0' => { id: constant_map.id, _destroy: '1' } }
        }
      )

      expect do
        patch :update, params: merge_params(
          id: demo_form.id,
          step: 7,
          demo_form: {}
        )
      end.to change(ConstantMap, :count).by(-1)
      expect(ConstantMap.exists?(constant_map.id)).to be(false)
    end
  end

  describe 're-rendering the form' do
    it 'starts a fresh draft, wiping previous wizard state' do
      post :create, params: merge_params(
        step: 0,
        demo_form: { name: 'Test Form', age: 30 }
      )
      draft = current_draft

      get :new, params: default_params

      expect(CtFormDraft.exists?(draft.id)).to be(false)
      expect(assigns(:ar_object).name).to be_nil
    end
  end

  describe 'wizard DSL' do
    let(:action) { CmAdmin::Models::Action.find_by(CmAdmin::Model.find_by(name: 'DemoForm'), name: 'new') }

    it 'declares the nested field inside the Constants step' do
      step = action.steps.find { |s| s.name == 'Constants' }
      expect(step).to be_present

      nested = step.entities.first.section_fields
                                  .map { |f| f[:object] }
                                  .find { |f| f.is_a?(CmAdmin::Models::NestedField) }
      expect(nested.field_name).to eq(:constant_maps)
      expect(nested.fields.map(&:field_name)).to include(:constant_id)
    end
  end
end
