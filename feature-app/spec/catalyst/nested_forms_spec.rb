require "rails_helper"

RSpec.describe "Nested forms", type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }
  let(:question_selector) { "input[name^='job[job_questions_attributes]'][name$='[question]']" }

  before do
    login_as(user)
  end

  it "adds rows and drops a removed new row from the submission" do
    visit "/catalyst/jobs/new"

    within "#new_job" do
      fill_in "job_title", with: "Backend Engineer"
      attach_file "job_additional_file", Rails.root.join("spec/support/fixtures/sample.pdf"), make_visible: true

      3.times { click_button "+ Add Question" }
      expect(page).to have_css(question_selector, count: 3)

      questions = all(question_selector)
      questions[0].fill_in with: "First?"
      questions[1].fill_in with: "Second?"
      questions[2].fill_in with: "Third?"

      all("tr.nested-fields")[1].find("[data-action='click->ct-nested-forms#remove']").click
      expect(page).to have_css(question_selector, count: 2)
    end

    # Submits while the removed row is still fading out.
    click_button "Submit"

    expect(page).to have_content("Job was created.")
    expect(Job.last.job_questions.order(:id).pluck(:question)).to eq(["First?", "Third?"])
  end

  def mount_unique_selects(multiple:, values:, options: [["Alpha", "a"], ["Beta", "b"], ["Gamma", "c"]], fetch_config: nil, disabled_rows: [])
    rows = values.each_with_index.map do |selected, index|
      data = {controller: "select", ct_id: "choice", select_unique_value: true}
      if fetch_config
        data[:select_fetch_url_value] = Catalyst::Engine.routes.url_helpers.fetch_options_path(config: fetch_config.signed_payload)
      end
      collection = fetch_config ? options.select { |_label, value| selected.include?(value.to_s) } : options
      collection += [["Select All", "ct_select_all"]] if multiple
      select = ApplicationController.render(Catalyst::UI::Select::Component.new(
        name: "items[#{index}][choice]", multiple:, value: selected, options: collection, data:, disabled: disabled_rows.include?(index)
      ))
      %(<div data-section="draggable" id="unique-row-#{index}">#{select}<input name="items[#{index}][_destroy]" value="0" type="hidden"></div>)
    end.join
    page.execute_script('document.querySelector("#new_job").insertAdjacentHTML("beforeend", arguments[0])',
      %(<div data-controller="ct-nested-forms" id="unique-test">#{rows}</div>))
  end

  [false, true].each do |multiple|
    it "hides preselected duplicates on the first opening of a #{multiple ? "multi" : "single"} select" do
      visit "/catalyst/jobs/new"
      mount_unique_selects(multiple:, values: [["a"], ["a"]])

      within "#unique-row-1" do
        find(".combobox-toggle").click
        expect(page).to have_no_css('.menu-item[data-bs-value="a"]')
        expect(page).to have_css('.menu-item[data-bs-value="b"]')
        expect(page).to have_css('input[data-combobox-value][value="a"]', visible: :all)
        find(".combobox-search-input").fill_in with: "Alpha"
        expect(page).to have_no_css('.menu-item[data-bs-value="a"]')
      end
    end

    it "reserves disabled sibling selections in a #{multiple ? "multi" : "single"} select until the row is removed" do
      visit "/catalyst/jobs/new"
      mount_unique_selects(multiple:, values: [multiple ? %w[a b] : ["a"], []], disabled_rows: [0])
      expect(page).to have_css("#unique-row-0 .combobox-toggle[disabled]")
      expect(page).to have_no_css("#unique-row-0 input[data-combobox-value]", visible: :all)

      within "#unique-row-1" do
        find(".combobox-toggle").click
        expect(page).to have_no_css('.menu-item[data-bs-value="a"]')
        expect(page).to have_css('.menu-item[data-bs-value="c"]')
        if multiple
          expect(page).to have_no_css('.menu-item[data-bs-value="b"]')
          find('.menu-item[data-bs-value="ct_select_all"]').click
          expect(page).to have_css('input[data-combobox-value][value="c"]', visible: :all)
          expect(page).to have_no_css('input[data-combobox-value][value="a"]', visible: :all)
        end
      end

      page.execute_script(<<~JS)
        const destroy = document.querySelector('#unique-row-0 input[name$="[_destroy]"]');
        destroy.value = "1";
        destroy.dispatchEvent(new Event("change", { bubbles: true }));
      JS
      expect(page).to have_css('#unique-row-1 .menu-item[data-bs-value="a"]')
    end

    it "refreshes an open #{multiple ? "multi" : "single"} select when another row is auto-selected" do
      visit "/catalyst/jobs/new"
      mount_unique_selects(multiple:, values: [["a"], []])
      find("#unique-row-1 .combobox-toggle").click
      expect(page).to have_css('#unique-row-1 .menu-item[data-bs-value="b"]')

      page.execute_script(<<~JS)
        return import("catalyst/controllers/select_controller").then(({ selectComboboxValues }) => {
          selectComboboxValues(document.querySelector("#unique-row-0 .combobox-toggle"), ["b"]);
        });
      JS

      expect(page).to have_no_css('#unique-row-1 .menu-item[data-bs-value="b"]')
      expect(page).to have_css('#unique-row-1 .menu-item[data-bs-value="a"]')
    end

    [false, true].each do |preselected|
      it "filters fetched options in a #{preselected ? "preselected" : "blank"} #{multiple ? "multi" : "single"} select without reopening" do
        alpha = FactoryBot.create(:admin_user, first_name: "Unique Alpha")
        beta = FactoryBot.create(:admin_user, first_name: "Unique Beta")
        gamma = FactoryBot.create(:admin_user, first_name: "Unique Gamma")
        options = [alpha, beta, gamma].map { |record| [record.first_name, record.id.to_s] }
        config = Catalyst::Models::FetchConfig.new(model: "User", title_method: :first_name)
        visit "/catalyst/jobs/new"
        mount_unique_selects(multiple:, values: [[alpha.id.to_s], preselected ? [alpha.id.to_s] : []], options:, fetch_config: config)

        within "#unique-row-1" do
          find(".combobox-toggle").click
          expect(page).to have_css(".menu-item[data-bs-value='#{beta.id}']")
          expect(page).to have_no_css(".menu-item[data-bs-value='#{alpha.id}']")
          find(".combobox-search-input").fill_in with: "Unique"
          expect(page).to have_css('turbo-frame.combobox-options[complete][src*="search=Unique"]', visible: :all)
          expect(page).to have_css(".menu-item[data-bs-value='#{gamma.id}']")
          expect(page).to have_no_css(".menu-item[data-bs-value='#{alpha.id}']")
        end

        page.execute_script('document.querySelector("#unique-row-0 .combobox-clear").click()')
        expect(page).to have_css("#unique-row-1 .menu-item[data-bs-value='#{alpha.id}']:not(.d-none)", visible: :all)
      end
    end

    it "filters unique #{multiple ? "multi" : "single"} select values between sibling rows" do
      visit "/catalyst/jobs/new"

      mount_unique_selects(multiple:, values: [multiple ? %w[a b] : ["a"], []])

      within "#unique-row-1" do
        find(".combobox-toggle").click
        expect(page).to have_no_css('.menu-item[data-bs-value="a"]')
        expect(page).to have_css('.menu-item[data-bs-value="c"]')
        if multiple
          expect(page).to have_no_css('.menu-item[data-bs-value="b"]')
          find('.menu-item[data-bs-value="ct_select_all"]').click
          expect(page).to have_css('input[data-combobox-value][value="c"]', visible: :all)
          expect(page).to have_no_css('input[data-combobox-value][value="a"]', visible: :all)
        end
      end

      page.execute_script(<<~JS)
        const independent = document.createElement("div");
        independent.dataset.controller = "ct-nested-forms";
        independent.id = "independent-unique-test";
        independent.append(document.querySelector("#unique-row-1").cloneNode(true));
        independent.firstElementChild.id = "independent-row";
        independent.querySelector(".menu").classList.remove("show");
        document.querySelector("#new_job").append(independent);
      JS
      expect(page).to have_css('#independent-row .menu-item[data-bs-value="a"]:not(.d-none)', visible: :all)

      page.execute_script('document.querySelector("#unique-row-0 .combobox-clear").click()')
      page.execute_script('document.querySelector("#unique-row-1 .combobox-toggle").dispatchEvent(new Event("show.bs.combobox", {bubbles: true}))')
      expect(page).to have_css('#unique-row-1 .menu-item[data-bs-value="a"]:not(.d-none)', visible: :all)
      page.execute_script('document.querySelector(\'#unique-row-0 .menu-item[data-bs-value="a"]\').click()')

      page.execute_script('document.querySelector("#unique-row-0 input[name$=\"[_destroy]\"]").value = "1"')
      page.execute_script('document.querySelector("#unique-row-1 .combobox-toggle").dispatchEvent(new Event("show.bs.combobox", {bubbles: true}))')
      expect(page).to have_css('#unique-row-1 .menu-item[data-bs-value="a"]:not(.d-none)', visible: :all)
      expect(page).to have_css('#unique-row-0 input[data-combobox-value][value="a"]', visible: :all)
    end
  end

  it "marks a removed saved row for destruction" do
    job = FactoryBot.create(:job, title: "Product Designer")
    kept = FactoryBot.create(:job_question, job:, question: "Kept?")
    removed = FactoryBot.create(:job_question, job:, question: "Removed?")

    visit "/catalyst/jobs/#{job.id}/edit"

    within "form" do
      attach_file "job_additional_file", Rails.root.join("spec/support/fixtures/sample.pdf"), make_visible: true

      row = find(question_selector) { |input| input.value == "Removed?" }.ancestor("tr.nested-fields")
      row.find("[data-action='click->ct-nested-forms#remove']").click

      expect(page).to have_css(question_selector, count: 1)
      expect(page).to have_field(type: "hidden", with: "1", name: /\[#{removed.id}\]\[_destroy\]/, visible: :all)
    end

    click_button "Submit"

    expect(page).to have_content("Job was updated")
    expect(job.reload.job_questions).to contain_exactly(kept)
  end
end
