module PollsHelper
  # Typed answers are graded by value; choices have to match exactly.
  def response_correct?(question, value)
    case question
    when NumericQuestion, ShortAnswerQuestion then question.correct?(value)
    else question.answer == value
    end
  end

  def row_class(question, value)
    correct = response_correct?(question, value)
    correct ? "correct" : ""
  end
end
