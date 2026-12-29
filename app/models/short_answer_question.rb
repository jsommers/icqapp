# A practice question answered by typing something that isn't a decimal number,
# such as 0x1F or 0011.
class ShortAnswerQuestion < Question
  BASES = { "0x" => 16, "0b" => 2 }.freeze

  def new_poll(h={})
    Poll.new(:type => "FreeResponsePoll", :question => self, **h)
  end

  def prompt
    "Type your answer"
  end

  # Case and spaces never matter. An answer written with 0x or 0b is compared by
  # value, so the prefix and leading zeros are optional; any other must match
  # exactly, since its leading zeros may be the point (a 4-bit 0011).
  def correct?(response)
    expected = tidy(answer)
    return nil if expected.empty?

    given = tidy(response)
    base = BASES[expected[0, 2]]
    value = Integer(expected, base, exception: false) if base
    value ? Integer(given, base, exception: false) == value : given == expected
  end

  private

  def tidy(text)
    text.to_s.downcase.gsub(/\s+/, "")
  end
end
