class Catalyst::FormDraftCleanupJob < ApplicationJob
  def perform
    Catalyst::FormDraft.where(expiry_at: ..Time.current).destroy_all
  end
end
