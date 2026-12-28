module PollsHelper
  def row_class(question, value)
    correct = question.is_a?(NumericQuestion) ? question.correct?(value) : question.answer == value
    correct ? "correct" : ""
  end
end
