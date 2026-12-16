module CatalystHelpers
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

  # Bootstrap's delegated data-bs-toggle="dialog" handler is installed when the
  # importmap modules finish loading, so a click right after `visit` can be lost.
  def open_dialog(dialog_id, trigger, wait: Capybara.default_max_wait_time)
    open_dialog = "##{dialog_id}[open]"
    page.document.synchronize(wait) do
      find(trigger).click unless page.has_css?(open_dialog, wait: 0)
      next if page.has_css?(open_dialog, wait: 0.5)

      raise Capybara::ExpectationNotMet, "##{dialog_id} did not open after clicking #{trigger}"
    end
  end

  # Waits until Stimulus has connected the controller, so actions aren't lost
  # to a page whose JavaScript is still loading.
  def wait_for_stimulus_controller(selector, identifier, wait: Capybara.default_max_wait_time)
    page.document.synchronize(wait) do
      connected = page.evaluate_script(<<~JS)
        !!window.Stimulus?.getControllerForElementAndIdentifier(document.querySelector(#{selector.to_json}), #{identifier.to_json})
      JS
      raise Capybara::ExpectationNotMet, "#{identifier} controller not connected" unless connected
    end
  end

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
      query = Rack::Utils.parse_nested_query(URI(state["href"]).query)
      applied = (Catalyst::Utils.decode_filter_params(query["filters"]) || {})["search"].to_s
      loaded = state["src"] == state["href"] && !state["busy"] && state["complete"]
      next if applied == text && loaded

      raise Capybara::ExpectationNotMet,
        "index search #{text.inspect} not applied yet (url search=#{applied.inspect}, frame=#{state.inspect})"
    end
  end

  # Wipes tables and everything that references them via foreign keys.
  # delete_all fails on seeded rows (e.g. users <- blog_posts, leave_requests,
  # ct_roles) because plain deletes respect FK constraints; TRUNCATE ... CASCADE
  # does not.
  # Picks an option in a Catalyst::UI::Select combobox. `selector` can match the
  # hidden input (e.g. "input[name='demo_form[status]']") or the toggle button;
  # the first match's `.ct-combobox` ancestor is used.
  def select_combobox_option(label, selector)
    toggle = all(selector, visible: :all).first
    raise Capybara::ElementNotFound, "no combobox for #{selector}" if toggle.nil?

    menu = open_combobox_menu(toggle.ancestor(".ct-combobox"))
    menu.find(".menu-item", text: label, match: :prefer_exact).click
  end

  def select_combobox_options(labels, selector)
    toggle = all(selector, visible: :all).first
    raise Capybara::ElementNotFound, "no combobox for #{selector}" if toggle.nil?

    box = toggle.ancestor(".ct-combobox")
    menu = open_combobox_menu(box)
    labels.each { |label| menu.find(".menu-item", text: label, match: :prefer_exact).click }
    # Multi-select menus stay open (autoClose "outside"); close it so the
    # fixed-position menu does not overlay later interactions.
    box.find(".combobox-toggle").click
  end

  # Waits for the menu to be positioned before returning it. Bootstrap adds
  # .show first and data-bs-placement only after Popper places the menu, so
  # clicking an item before then can hit the old position, outside a modal,
  # and close the modal instead of selecting the item.
  def open_combobox_menu(box)
    box.find(".combobox-toggle").click
    box.find(".menu.show[data-bs-placement]")
  end

  # A dialog is [open] while its show transition is still running. Menus
  # positioned during it end up offset, and a click can land on the backdrop,
  # which closes the dialog. Wait until the dialog has finished animating.
  def wait_for_open_dialog(wait: 5)
    find("dialog[open]", wait:)
    page.document.synchronize(wait) do
      settled = page.evaluate_script(<<~JS)
        (() => {
          const dialog = document.querySelector("dialog[open]");
          return !!dialog && dialog.getAnimations({ subtree: true }).length === 0;
        })()
      JS
      raise Capybara::ExpectationNotMet, "dialog is still animating" unless settled
    end
  end

  def combobox_for(selector)
    toggle = all(selector, visible: :all).first
    raise Capybara::ElementNotFound, "no combobox for #{selector}" if toggle.nil?

    toggle.ancestor(".ct-combobox")
  end

  def truncate_tables!(*table_names)
    connection = ActiveRecord::Base.connection
    quoted = table_names.map { |name| connection.quote_table_name(name) }.join(", ")
    connection.execute("TRUNCATE #{quoted} CASCADE")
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
    row_texts = all("tbody tr").map(&:text)
    names.map { |name| row_texts.index { |t| t.include?(name) } }
  end

  # Seeds the client-side index view state in sessionStorage. The index
  # page must already be loaded once so the storage key can be read off the
  # rendered modal; revisit the page afterwards for the state to take effect.
  def seed_index_view_state(visible: nil, hidden: nil, per_page: nil)
    storage_key = page.find("#columnActionModal", visible: :all)["data-storage-key"]
    state = {}
    state["columns"] = {"visible" => Array(visible), "hidden" => Array(hidden)} if visible || hidden
    state["perPage"] = per_page.to_s if per_page
    page.execute_script(
      "sessionStorage.setItem('catalyst:view_state:' + arguments[0], JSON.stringify(arguments[1]))",
      storage_key, state
    )
  end

  def index_view_state
    storage_key = page.find("#columnActionModal", visible: :all)["data-storage-key"]
    page.evaluate_script(
      "JSON.parse(sessionStorage.getItem('catalyst:view_state:' + arguments[0]) || '{}')",
      storage_key
    )
  end

  # Reads the step in one script call. Polling through a Capybara element
  # instead races the Turbo Stream that replaces <body> on each step: once the
  # handle goes stale, its visibility check retries for default_max_wait_time.
  PROGRESSIVE_STEP_JS = <<~JS.freeze
    (() => {
      const form = document.querySelector("#new_demo_form") || document.querySelector(".ct-progressive-form");
      return form ? form.getAttribute("data-progressive-form-step-value") : null;
    })()
  JS

  def progressive_step_value
    page.evaluate_script(PROGRESSIVE_STEP_JS)
  end

  def click_progressive_next
    fill_progressive_step_requirements
    before_url = page.current_url
    step_before = progressive_step_value
    find('button[name="wizard_action_next"]', visible: :all).click
    # Poll on a deadline rather than Timeout.timeout — hard-interrupting a
    # WebDriver request mid-flight desyncs the driver connection and poisons
    # every command that follows in the session.
    deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + 5
    loop do
      break if page.has_css?(".is-invalid", wait: 0.1) ||
        (step_before && progressive_step_value != step_before) ||
        (step_before.nil? && page.current_url != before_url) ||
        Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline

      sleep 0.1
    end
  end

  def progressive_field_selector(field_name)
    [
      "input[name*='demo_form[#{field_name}]']",
      "textarea[name*='demo_form[#{field_name}]']",
      "[name*='demo_form[#{field_name}]']"
    ].join(", ")
  end

  def navigate_to_progressive_field(field_name)
    10.times do
      break if page.has_css?(progressive_field_selector(field_name), wait: 0.3, visible: :all)

      click_progressive_next
    end
    page.first(progressive_field_selector(field_name), wait: 0.3, visible: :all)
  end

  def navigate_to_progressive_step(step_index)
    current = progressive_step_value.to_i
    (step_index - current).times { click_progressive_next }
  end

  def fill_progressive_step0_required
    within "#new_demo_form" do
      fill_in "demo_form_name", with: "Test Form"
      fill_in "demo_form_age", with: 30
    end
  end

  def fill_progressive_step_requirements
    # The current step is already rendered when this runs, and most steps have
    # no user_id radios. Without `wait: false`, `all` waits the full
    # default_max_wait_time for a match on every one of those steps.
    radios = page.all("input[name*='demo_form[user_id]']", visible: :all, wait: false)
    return if radios.empty? || radios.any?(&:checked?)

    radio = radios.first
    if page.has_selector?("label[for='#{radio[:id]}']", wait: 0)
      page.find("label[for='#{radio[:id]}']").click
    else
      # Bootstrap 6 toggle buttons nest the input inside the label (no `for`).
      radio.find(:xpath, "ancestor::label[1]").click
    end
  end

  def complete_progressive_form
    10.times do
      break if page.current_url.to_s.match?(%r{/catalyst/demo_forms/\d+\z})

      break unless page.has_css?('button[name="wizard_action_next"]', wait: 0.3, visible: :all)

      click_progressive_next
    end
  end
end
