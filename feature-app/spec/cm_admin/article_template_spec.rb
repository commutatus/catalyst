require 'rails_helper'

RSpec.describe 'CM Admin Article Management', type: :system do
  include Warden::Test::Helpers

  let(:cm_role) { FactoryBot.create(:cm_role) }
  let(:users) { FactoryBot.create_list(:user, 5, cm_role: cm_role) }
  let(:user) { users.first }
  let(:article) { FactoryBot.create(:article) }

  before do
    login_as(user, scope: :user)
  end

  describe 'Article Create form' do
    before do
      visit cm_admin.cm_new_article_path
    end

    describe 'fields display' do
      it 'displays title field correctly' do

        expect(page).to have_field('article[title]', type: 'text', disabled: false)
      end

      it 'displays content field correctly' do
        expect(page).to have_field('article[content]', type: 'textarea', disabled: false)
      end

      it 'displays category field correctly' do
        expect(page).to have_select('article[category]', options: ['Select Category', 'News', 'Blog', 'Tutorial', 'Review'], selected: 'News')
      end

      it 'displays published field correctly' do
        expect(page).to have_field('article[published]', type: 'checkbox', disabled: false)
      end

      it 'displays readed field correctly' do

        expect(page).to have_field('article[readed]', type: 'radio', disabled: false)
      end

      it 'displays reviewed field correctly' do
        expect(page).to have_field('article[reviewed]', type: 'checkbox', disabled: false)
      end

      it 'displays published_at field correctly' do
        expect(page).to have_field('article[published_at]', type: 'text', readonly: true)
      end

      it 'displays image correctly' do
        expect(page).to have_field('article[image]', type: 'file')
      end

      it 'displays docs correctly' do
        expect(page).to have_field('article[docs][]', type: 'file')
      end
    end

    describe 'CSS classes' do
      it 'renders components with correct CSS' do

        title_input = find('input[name="article[title]"]')
        expect(title_input[:class]).to include('field-control')

        content_input = find('textarea[name="article[content]"]')
        expect(content_input[:class]).to include('field-control')

        category_select = find('select[name="article[category]"]')
        expect(category_select[:class].split(' ')).to include('field-control', 'select-2')

        published_checkbox = find('input[name="article[published]"]')
        expect(published_checkbox[:class]).to include('field-control')

        readed_radio = all('input[name="article[readed]"]').first
        expect(readed_radio[:class]).to include('form-check-input')


        reviewed_checkbox = find('input[name="article[reviewed]"]')
        expect(reviewed_checkbox[:class]).to include('form-check-input')

        published_at_input = find('input[name="article[published_at]"]')
        expect(published_at_input[:class]).to include('field-control')
      end
    end
  end

  describe 'Article Edit form' do
    before do
      visit cm_admin.cm_edit_article_path(article.id)
    end

    describe 'fields display' do
      it 'displays the title field correctly' do

        expect(page).to have_field('article[title]', type: 'text', disabled: false, with: article.title)
      end

      it 'displays the content field correctly' do
        expect(page).to have_field('article[content]', type: 'textarea', disabled: false, with: article.content)
      end

      it 'displays the category field correctly' do

        expect(page).to have_select('article[category]', options: ['Select Category', 'News', 'Blog', 'Tutorial', 'Review'], selected: article.category.capitalize)
      end

      it 'displays the published field correctly' do
        expect(page).to have_field('article[published]', type: 'checkbox', checked: article.published)
      end

      it 'displays the readed field correctly' do
        expect(page).to have_field('article[readed]', type: 'radio', disabled: false)
      end

      it 'displays the reviewed field correctly' do
        expect(page).to have_field('article[reviewed]', type: 'checkbox', checked: article.reviewed)
      end

      it 'displays the published_at field correctly' do
        expect(page).to have_field('article[published_at]', type: 'text', readonly: true)
      end

      it 'displays the attached image correctly' do
        expect(page).to have_content('sample_image.png')
      end

      it 'displays the attached docs correctly' do

        expect(page).to have_content('sample_file_1.pdf')
        expect(page).to have_content('sample_file_2.pdf')
      end
    end

    describe 'update article' do
      it 'successfully updates the article' do
        fill_in 'article[title]', with: 'Updated Article Title'
        click_button 'Save'

        expect(article.reload.title).to eq('Updated Article Title')
        expect(page).to have_css('.cm-toast-container .toast-body', text: 'Article was updated', visible: true, wait: 5)
      end
    end
  end

  describe 'Article Show form' do
    before do
      visit cm_admin.cm_show_article_path(article.id)
    end

    it 'displays the article title correctly' do
      expect(page).to have_content(article.title)
    end

    it 'displays the article content correctly' do
      expect(page).to have_content(article.content)
    end

    it 'displays the article category correctly' do
      expect(page).to have_content(article.category)
    end

    it 'displays the article published status correctly' do
      published_status = article.published ? 'TRUE' : 'FALSE'
      expect(page).to have_css(".card-info__description .status-tag.neutral", text: published_status)
    end

    it 'displays the article readed status correctly' do
      expect(page).to have_css(".card-info__description .status-tag.neutral", text: article.readed.upcase)
    end

    it 'displays the article reviewed status correctly' do
      reviewed_status = article.reviewed ? 'TRUE' : 'FALSE'
      expect(page).to have_css(".card-info__description .status-tag.neutral", text: reviewed_status)
    end

    it 'displays the edit article link correctly' do
      expect(page).to have_link('Edit', href: cm_admin.cm_edit_article_path(article.id))
    end

    it 'displays the delete article modal and link correctly' do
      find("a[data-bs-toggle='modal'][data-bs-target='#ArticleDestroyModal-#{article.id}']").click
      expect(page).to have_selector("form[action='#{cm_admin.cm_destroy_article_path(article.id)}?from_action=show'] button", text: 'Destroy')
    end

    it 'displays the article image correctly if present' do
      expect(page).to have_content('sample_image.png')
      expect(page).to have_link('sample_image.png', href: /sample_image.png/)
    end

    it 'displays the article docs correctly if present' do
      expect(page).to have_link('sample_file_1.pdf', href: /sample_file_1.pdf/)
      expect(page).to have_link('sample_file_2.pdf', href: /sample_file_2.pdf/)
    end
  end
end
