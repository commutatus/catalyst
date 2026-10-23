class BaseException < StandardError
  def initialize(message = nil)
    super
    @message = message
  end

  def message
    @message || 'Hello!'
  end
end
