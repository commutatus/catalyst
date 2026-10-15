require 'rails_helper'

RSpec.describe CmAdmin::DemoFormController, type: :controller do
  include Devise::Test::ControllerHelpers

  let(:default_params) { { use_route: 'cm_admin/demo_forms' } }
  let(:user) { FactoryBot.create(:admin_user) }
  let(:draft_context) { { owner: user, ar_model_name: 'DemoForm', ar_action_name: 'new', record_id: 'new' } }

  before do
    allow_any_instance_of(CmRole).to receive(:update_trackable_column)
    sign_in user
  end

  describe 'POST #create on a progressive step with no submitted fields' do
    before do
      post :create, params: merge_params(step: 4, commit_action: 'submit', wizard_action_back: 'Back')
    end

    it 'redirects back to the previous step without a step query param' do
      expect(response).to have_http_status(:found)
      expect(response.location).to end_with('/cm_admin/demo_forms/new')
      expect(CtFormDraft.find_by(draft_context).step_index).to eq(3)
    end
  end

  describe 'POST #save_progressive_form autosave' do
    it 'persists the current step values and step index in the draft record' do
      post :save_progressive_form, params: merge_params(step: 0, model_name: 'demo_form', action_name: 'new', demo_form: { name: 'Draft Name' })
      draft = CtFormDraft.find_by(draft_context)
      expect(draft.data['name']).to eq('Draft Name')
      expect(draft.step_index).to eq(0)
    end
  end

  describe 'POST #save_progressive_form autosave on edit' do
    let!(:demo_form) { FactoryBot.create(:demo_form, user:) }

    it 'persists the current step values and step index in a record-scoped draft' do
      post :save_progressive_form, params: merge_params(step: 2, model_name: 'demo_form', action_name: 'edit', record_id: demo_form.id, demo_form: { name: 'Edited Draft' })
      draft = CtFormDraft.find_by(owner: user, ar_model_name: 'DemoForm', ar_action_name: 'edit', record_id: demo_form.id.to_s)
      expect(draft.data['name']).to eq('Edited Draft')
      expect(draft.step_index).to eq(2)
    end
  end

  describe 'GET #edit with saved progressive state' do
    let!(:demo_form) { FactoryBot.create(:demo_form, user:) }

    before do
      post :save_progressive_form, params: merge_params(step: 2, model_name: 'demo_form', action_name: 'edit', record_id: demo_form.id, demo_form: { name: 'Edited Draft' })
    end

    it 'renders the saved step directly without redirecting' do
      get :edit, params: merge_params(id: demo_form.id)
      expect(response).to have_http_status(:ok)
      expect(assigns(:ar_object).name).to eq('Edited Draft')
    end
  end

  describe 'GET #new with saved progressive state' do
    before do
      post :save_progressive_form, params: merge_params(step: 1, model_name: 'demo_form', action_name: 'new', demo_form: { name: 'Draft Name' })
    end

    it 'renders the saved step directly without redirecting' do
      get :new, params: default_params
      expect(response).to have_http_status(:ok)
      expect(assigns(:ar_object).name).to eq('Draft Name')
    end
  end

  describe 'GET #new progressive footer' do
    render_views

    it 'shows Back and Next with icons on a middle step' do
      FactoryBot.create(:ct_form_draft, draft_context.merge(step_index: 1))
      get :new, params: default_params
      expect(response.body).to include('wizard_action_back', 'fa-solid fa-chevron-left', 'fa-solid fa-chevron-right')
    end

    it 'hides Back on the first step' do
      get :new, params: default_params
      expect(response.body).not_to include('wizard_action_back')
    end

    it 'shows a check icon on the last step' do
      FactoryBot.create(:ct_form_draft, draft_context.merge(step_index: 6))
      get :new, params: default_params
      expect(response.body).to include('wizard_action_next', 'fa-solid fa-check')
    end
  end

  describe 'progressive stepper sliding window' do
    render_views

    it 'shows up to four steps with labels on all but the last, dropping the first after the second step' do
      FactoryBot.create(:ct_form_draft, draft_context.merge(step_index: 2))
      get :new, params: default_params
      expect(response.body).to include('cm-form-stepper__label" title="Timeline')
      expect(response.body).to include('cm-form-stepper__label" title="Content')
      expect(response.body).not_to include('cm-form-stepper__label" title="Details')
      expect(response.body).not_to include('cm-form-stepper__label" title="Contact')
    end

    it 'labels the first three steps on the first step and leaves the last step unlabeled' do
      get :new, params: default_params
      expect(response.body).to include('cm-form-stepper__label" title="Details')
      expect(response.body).to include('cm-form-stepper__label" title="Attributes')
      expect(response.body).to include('cm-form-stepper__label" title="Timeline')
      expect(response.body).not_to include('cm-form-stepper__label" title="Contact')
    end

    it 'shows only the final three steps with the last step label when it is active' do
      FactoryBot.create(:ct_form_draft, draft_context.merge(step_index: 6))
      get :new, params: default_params
      expect(response.body).to include('cm-form-stepper__label" title="Contact')
      expect(response.body).not_to include('cm-form-stepper__label" title="Details')
    end
  end

  describe 'form toolbar' do
    render_views

    it 'shows Save Draft, Discard and the autosaved state' do
      post :save_progressive_form, params: merge_params(step: 0, model_name: 'demo_form', action_name: 'new', demo_form: { name: 'Draft Name' })
      get :new, params: merge_params(step: 0)
      expect(response.body).to include('Save Draft', 'Discard', 'Autosaved', 'btn btn-danger discard-form')
    end
  end

  describe 'progressive step tracking without query params' do
    render_views

    it 'exposes the current step index on the form tag' do
      FactoryBot.create(:ct_form_draft, draft_context.merge(step_index: 2))
      get :new, params: default_params
      expect(response.body).to include('data-progressive-form-step-value="2"')
    end

    it 'advances by redirecting to the plain form path and saving the step in the draft' do
      FactoryBot.create(:ct_form_draft, draft_context.merge(step_index: 0))
      post :create, params: merge_params(step: 0, commit_action: 'submit', demo_form: { name: 'Test Form', age: 30, currency_id: 1 })
      expect(response).to have_http_status(:found)
      expect(response.location).to end_with('/cm_admin/demo_forms/new')
      expect(CtFormDraft.find_by(draft_context).step_index).to eq(1)
    end
  end

  describe 'progressive error step links' do
    render_views

    it 'links validation errors to the step containing the field' do
      FactoryBot.create(:ct_form_draft, draft_context.merge(step_index: 6))
      post :create, params: merge_params(step: 6, demo_form: { name: '', age: 25, form_url: 'https://example.com' })
      expect(response.body).to include('Name can&#39;t be blank')
      expect(response.body).to include('cm-error-step-link')
      expect(response.body).to include('Details')
    end
  end

  describe 'normal form footer icons' do
    render_views

    before do
      allow_any_instance_of(CmAdmin::Models::Action).to receive(:progressive?).and_return(false)
    end

    it 'renders icons on the new form submit buttons' do
      get :new, params: default_params
      expect(response.body).to include('fa-check', 'fa-plus', 'Submit and add another')
    end

    it 'renders icons on the edit form submit buttons' do
      demo_form = FactoryBot.create(:demo_form, user:)
      get :edit, params: merge_params(id: demo_form.id)
      expect(response.body).to include('fa-check', 'fa-arrow-right', 'Submit and continue')
    end
  end

  describe 'autosave for a normal (non-progressive) form' do
    before do
      allow_any_instance_of(CmAdmin::Models::Action).to receive(:progressive?).and_return(false)
    end

    it 'persists values in the draft without a step index' do
      post :save_progressive_form, params: merge_params(step: 0, model_name: 'demo_form', action_name: 'new', demo_form: { name: 'Normal Draft' })
      draft = CtFormDraft.find_by(draft_context)
      expect(draft.data['name']).to eq('Normal Draft')
      expect(draft.step_index).to be_nil
    end

    it 'hydrates the form on revisit without redirecting' do
      post :save_progressive_form, params: merge_params(model_name: 'demo_form', action_name: 'new', demo_form: { name: 'Normal Draft' })
      get :new, params: default_params
      expect(response).to have_http_status(:ok)
      expect(assigns(:ar_object).name).to eq('Normal Draft')
    end

    it 'clears the draft after a successful create' do
      post :save_progressive_form, params: merge_params(model_name: 'demo_form', action_name: 'new', demo_form: { name: 'Normal Draft' })
      post :create, params: merge_params(commit_action: 'submit', demo_form: { name: 'Saved Name', age: 25, user_id: user.id })
      expect(CtFormDraft.find_by(draft_context)).to be_nil
    end

    it 'hydrates a normal edit form from the draft' do
      demo_form = FactoryBot.create(:demo_form, user:)
      post :save_progressive_form, params: merge_params(model_name: 'demo_form', action_name: 'edit', record_id: demo_form.id, demo_form: { name: 'Edited Normal Draft' })
      get :edit, params: merge_params(id: demo_form.id)
      expect(response).to have_http_status(:ok)
      expect(assigns(:ar_object).name).to eq('Edited Normal Draft')
    end
  end
end
