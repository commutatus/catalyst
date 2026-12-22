module Catalyst
  module Admin::BlogPost
    module Actions
      ALL = proc do
        custom_action name: "publish", path: ":id/publish", icon_name: "fa fa-check",
          route_type: "member", verb: :patch, display_type: :form_modal,
          display_if: lambda(&:draft?),
          modal_configuration: {title: "Publish Post", confirmation_text: "Publish"},
          success_message: ->(_obj) { {header: "Blog post published successfully."} } do
          form do
            alert_box body: "Publishing this blog post will make it visible on the live website, " \
                            "and the selected date will be displayed as its published date.",
              type: :info
            section "" do
              form_field :published_at, input_type: :date, label: "Publish Date", is_required: true,
                helper_text: "You can only publish on today's date or backdate to a past date. Future dates are not allowed.",
                html_attrs: {data: {max_date: "today"}}
            end
          end
          on_submit do
            blog_post = ::BlogPost.find(params[:id])
            blog_post.publish(published_at: params[:blog_post][:published_at])
            blog_post
          end
        end

        custom_action name: "archive", path: ":id/archive", icon_name: "fa fa-archive",
          route_type: "member", verb: :patch, display_type: :form_modal,
          display_if: ->(obj) { !obj.archived? },
          modal_configuration: {title: "Archive", confirmation_text: "Archive"},
          success_message: ->(_obj) { {header: "Blog post archived successfully."} } do
          form do
            alert_box body: "Archiving this blog post will remove it from public view. The blog can still be edited " \
                            "while archived and can be moved back to Draft later if it needs to be republished.",
              type: :warning
          end
          on_submit do
            blog_post = ::BlogPost.find(params[:id])
            blog_post.archive
            blog_post
          end
        end

        custom_action name: "move_to_draft", display_name: "Move to Draft", path: ":id/move_to_draft",
          icon_name: "fa-solid fa-file-pen", route_type: "member", verb: :patch,
          display_type: :form_modal, display_if: lambda(&:archived?),
          modal_configuration: {title: "Move to Draft", confirmation_text: "Move to Draft"},
          success_message: ->(_obj) { {header: "Blog post moved back to draft."} } do
          form do
            alert_box body: "This blog is currently archived. Moving it to Draft will allow it to go through " \
                            "the publish workflow again before becoming publicly visible.",
              type: :info
          end
          on_submit do
            blog_post = ::BlogPost.find(params[:id])
            blog_post.move_to_draft
            blog_post
          end
        end

        custom_action name: "preview", display_name: "Preview", page_title: "Blog Post Preview",
          page_description: "Preview how this blog post will appear to readers",
          route_type: "member", verb: "get",
          icon_name: "fa-regular fa-eye", path: ":id/preview",
          display_type: :page, partial: "catalyst/blog_post/preview" do
          blog_post = ::BlogPost.find(params[:id])
          blog_post
        end

        custom_action name: "retitle", display_name: "Retitle", page_title: "Retitle Blog Post",
          route_type: "member", verb: :post, icon_name: "fa-solid fa-heading", path: ":id/retitle",
          display_type: :form_page do
          form do
            section "Title" do
              form_field :title, input_type: :string
            end
          end
          on_submit do
            blog_post = ::BlogPost.find(params[:id])
            blog_post.update(title: params.dig(:blog_post, :title))
            blog_post
          end
        end
      end
    end
  end
end
