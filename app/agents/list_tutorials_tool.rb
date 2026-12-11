class ListTutorialsTool < RubyLLM::Tool
  description <<~TEXT.squish
    List the guided tours of the admin panel that this user can take, each with a url that opens its page and starts it.
    Call it when the user asks how to do or find something in the admin panel.
  TEXT

  def execute
    Catalyst::Authorization.load_permissions
    Catalyst::Onboarding.permitted.map do |definition|
      {
        title: definition.title,
        description: definition.description,
        category: definition.category,
        steps: definition.steps.pluck(:title),
        url: definition.tour_path
      }
    end
  end
end
