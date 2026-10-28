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
      query = Rack::Utils.parse_nested_query(URI(state["href"]).query)
      applied = (CmAdmin::Utils.decode_filter_params(query["filters"]) || {})["search"].to_s
      loaded = state["src"] == state["href"] && !state["busy"] && state["complete"]
      next if applied == text && loaded

      raise Capybara::ExpectationNotMet,
        "index search #{text.inspect} not applied yet (url search=#{applied.inspect}, frame=#{state.inspect})"
    end
  end

  # Wipes tables and everything that references them via foreign keys.
  # delete_all fails on seeded rows (e.g. users <- blog_posts, leave_requests,
  # cm_roles) because plain deletes respect FK constraints; TRUNCATE ... CASCADE
  # does not.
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
end
