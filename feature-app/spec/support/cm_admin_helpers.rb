module CmAdminHelpers
  # Helpers for the index page search box rendered by
  # cm_admin/main/filters/_filter_search (Stimulus `filter` controller).
  #
  # Every keyup on the search box triggers a Turbo visit of the index
  # turbo-frame (filter_controller.js#search), so typing a word fires one
  # request per keystroke. Assertions made straight after typing can see the
  # unfiltered (or a partially filtered) table, especially on a loaded machine.
  # `search_index_for` therefore waits until the URL carries the final search
  # value and the frame has finished loading that URL.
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

  def row_positions(*names)
    row_texts = all('tbody tr').map(&:text)
    names.map { |name| row_texts.index { |t| t.include?(name) } }
  end
end
