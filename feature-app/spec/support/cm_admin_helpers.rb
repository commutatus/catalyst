module CmAdminHelpers
  def fill_in_search_field(text)
    fill_in_search_box = find('[data-behaviour="input-search"]')
    fill_in_search_box.set(text)
    fill_in_search_box.send_keys(:return)
  end
  
  def row_positions(*names)
    row_texts = all('tbody tr').map(&:text)
    names.map { |name| row_texts.index { |t| t.include?(name) } }
  end
end
