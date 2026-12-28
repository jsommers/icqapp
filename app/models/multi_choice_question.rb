class MultiChoiceQuestion < Question
  def new_poll(h={})
    Poll.new(:type => "MultiChoicePoll", :question => self, **h)
  end

  def prompt
    "Submit response"
  end

  def options
    content.to_plain_text.each_line.map(&:strip)
  end

  # Ungraded when the recorded answer isn't one of the options, since then no
  # response could ever match it.
  def correct?(response)
    expected = normalize(answer)
    return nil if expected.empty? || options.none? { |opt| normalize(opt) == expected }

    normalize(response) == expected
  end

  private

  def normalize(text)
    text.to_s.strip.downcase
  end
end
