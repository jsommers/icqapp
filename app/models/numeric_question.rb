class NumericQuestion < Question
  def new_poll(h={})
    Poll.new(:type => "NumericPoll", :question => self, **h)
  end

  # Matches the step of the number field students respond with.
  DECIMALS = 2

  def prompt
    "Enter a number"
  end

  def correct?(response)
    expected = to_number(answer)
    return nil if expected.nil?

    to_number(response) == expected
  end

  private

  def to_number(value)
    Float(value.to_s, exception: false)&.round(DECIMALS)
  end
end
