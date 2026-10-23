module CmAdminHelpers
  INDEX_SEARCH_INPUT_SELECTOR = '[data-filter-target="searchInput"]'.freeze
  INDEX_FRAME_STATE_JS = <<~JS.freeze
    (() => {
      const frame = document.querySelector('turbo-frame#index_records');
      return {
        href: window.location.href,
        src: frame && frame.getAttribute('src') ? new URL(frame.getAttribute('src'), window.location.href).href : null,
        busy: !!(frame && frame.hasAttribute('busy')),
        complete: !!(frame && frame.hasAttribute('complete'))
      };
    })()
  JS

  def search_input_selector
    INDEX_SEARCH_INPUT_SELECTOR
  end

  def search_index_for(text, wait: 10)
    search_box = find(search_input_selector)
    search_box.set(text)
    search_box.send_keys(:return)
    wait_for_index_search(text, wait:)
  end

  def wait_for_index_search(text, wait: 10)
    page.document.synchronize(wait) do
      state = page.evaluate_script(INDEX_FRAME_STATE_JS)
      query = Rack::Utils.parse_nested_query(URI(state['href']).query)
      applied = (CmAdmin::Utils.decode_filter_params(query['filters']) || {})['search'].to_s
      loaded = state['src'] == state['href'] && !state['busy'] && state['complete']
      next if applied == text && loaded

      raise Capybara::ExpectationNotMet,
            "index search #{text.inspect} not applied yet (url search=#{applied.inspect}, frame=#{state.inspect})"
    end
  end

  # Retries the block until its expectations pass, for checks Capybara can't wait on
  # by itself (e.g. a record updated by a form submission). Use instead of `sleep`.
  # (Capybara's `synchronize` can't do this: RSpec failures aren't StandardErrors.)
  def eventually(wait: Capybara.default_max_wait_time)
    deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + wait
    begin
      yield
    rescue RSpec::Expectations::ExpectationNotMetError
      raise if Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline

      sleep 0.05
      retry
    end
  end

  def row_positions(*names)
    row_texts = all('tbody tr').map(&:text)
    names.map { |name| row_texts.index { |t| t.include?(name) } }
  end

  # Seeds the client-side index view state in sessionStorage. The index
  # page must already be loaded once so the storage key can be read off the
  # rendered modal; revisit the page afterwards for the state to take effect.
  def seed_index_view_state(visible: nil, hidden: nil, per_page: nil)
    storage_key = page.find('#columnActionModal', visible: :all)['data-storage-key']
    state = {}
    state['columns'] = { 'visible' => Array(visible), 'hidden' => Array(hidden) } if visible || hidden
    state['perPage'] = per_page.to_s if per_page
    page.execute_script(
      "sessionStorage.setItem('cm_admin:view_state:' + arguments[0], JSON.stringify(arguments[1]))",
      storage_key, state
    )
  end

  def index_view_state
    storage_key = page.find('#columnActionModal', visible: :all)['data-storage-key']
    page.evaluate_script(
      "JSON.parse(sessionStorage.getItem('cm_admin:view_state:' + arguments[0]) || '{}')",
      storage_key
    )
  end

  # --- Progressive form helpers ---
  # DemoForm new/edit forms are multi-step, so the footer shows a single
  # "Next"/"Submit" button (name="wizard_action_next") instead of a submit button.
  # Clicking it advances the wizard; on the final step it submits the form.

  def click_progressive_next
    fill_progressive_step_requirements
    before_url = page.current_url
    form_selector = page.has_selector?('#new_demo_form', wait: 0) ? '#new_demo_form' : '.cm-progressive-form'
    step_before = page.first(form_selector, minimum: 0)&.[]('data-progressive-form-step-value')
    find('button[name="wizard_action_next"]', visible: :all).click
    Timeout.timeout(5) do
      sleep 0.1 until page.has_css?('.is-invalid', wait: 0.1) ||
                      (step_before && page.first(form_selector, minimum: 0)&.[]('data-progressive-form-step-value') != step_before) ||
                      (step_before.nil? && page.current_url != before_url)
    end
  rescue Timeout::Error
    # The page re-rendered in place (e.g. validation errors) - that's fine.
  end

  def progressive_field_selector(field_name)
    [
      "input[name*='demo_form[#{field_name}]']",
      "select[name*='demo_form[#{field_name}]']",
      "textarea[name*='demo_form[#{field_name}]']",
      "[name*='demo_form[#{field_name}]']"
    ].join(', ')
  end

  # Advances the wizard until the given field is rendered on the current step.
  # Safe to call for fields on the first step (already present).
  # Note: several inputs (flatpickr, file uploads, switches) are hidden, so all
  # visibility states are matched.
  def navigate_to_progressive_field(field_name)
    10.times do
      break if page.has_css?(progressive_field_selector(field_name), wait: 0.3, visible: :all)

      click_progressive_next
    end
    page.first(progressive_field_selector(field_name), wait: 0.3, visible: :all)
  end

  # Advances the wizard to a specific step index (0-based).
  def navigate_to_progressive_step(step_index)
    form_selector = page.has_selector?('#new_demo_form', wait: 0) ? '#new_demo_form' : '.cm-progressive-form'
    current = page.first(form_selector, minimum: 0)&.[]('data-progressive-form-step-value').to_i
    (step_index - current).times { click_progressive_next }
  end

  # Fills the required Details step fields on the new form so the wizard can advance.
  def fill_progressive_step0_required
    within '#new_demo_form' do
      fill_in 'demo_form_name', with: 'Test Form'
      fill_in 'demo_form_age', with: 30
    end
  end

  # The Settings step can't advance while `belongs_to :user` is unmet — pick the
  # first user radio when the field is rendered and nothing is checked.
  def fill_progressive_step_requirements
    radios = page.all("input[name*='demo_form[user_id]']", visible: :all)
    return if radios.empty? || radios.any?(&:checked?)

    page.find("label[for='#{radios.first[:id]}']").click
  end

  # Clicks Next through the remaining steps and submits on the final step,
  # which redirects to the record's show page.
  def complete_progressive_form
    10.times do
      break if page.current_url.to_s.match?(%r{/cm_admin/demo_forms/\d+\z})

      break unless page.has_css?('button[name="wizard_action_next"]', wait: 0.3, visible: :all)

      click_progressive_next
    end
  end
end
