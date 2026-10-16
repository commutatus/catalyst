module CmAdminHelpers
  def fill_in_search_field(text)
    # Set the value in one shot - per-keystroke typing races with the Turbo
    # re-render that replaces the search input after each keyup.
    page.execute_script(<<~JS)
      const input = document.querySelector('input[data-filter-target="searchInput"]');
      const setter = Object.getOwnPropertyDescriptor(window.HTMLInputElement.prototype, 'value').set;
      setter.call(input, #{text.inspect});
      input.dispatchEvent(new Event('input', { bubbles: true }));
      input.dispatchEvent(new KeyboardEvent('keyup', { bubbles: true }));
    JS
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
end