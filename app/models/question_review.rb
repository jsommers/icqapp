# One student's view of a past question: its polls, their responses, and how
# they did.
class QuestionReview
  attr_reader :question

  # Reviews for all of a course's reviewable questions, most recently polled first.
  def self.for(course, user)
    questions = course.questions.reviewable.with_rich_text_content.includes(:polls).to_a
    responses = PollResponse.where(user: user, poll_id: questions.flat_map { |q| q.polls.map(&:id) })
                            .index_by(&:poll_id)
    questions.map { |q| new(q, responses) }.sort_by(&:last_polled_at).reverse
  end

  def initialize(question, responses_by_poll_id)
    @question = question
    @responses_by_poll_id = responses_by_poll_id
  end

  def last_polled_at
    question.polls.map(&:created_at).max
  end

  def last_polled_on
    last_polled_at.localtime.to_date
  end

  # [[round, response], ...] for the rounds the student answered, in round order.
  def responses_by_round
    question.polls.sort_by { |poll| poll.round.to_i }.filter_map do |poll|
      response = @responses_by_poll_id[poll.id]
      [poll.round, response] if response
    end
  end

  # Based on the latest round answered, since students are expected to revise
  # their answers between rounds.
  def status
    _, latest = responses_by_round.last
    return :unanswered unless latest

    { true => :correct, false => :missed, nil => :ungraded }[question.correct?(latest.response)]
  end

  def matches?(q: nil, type: nil, status: nil)
    (q.blank? || text.include?(q.strip.downcase)) &&
      (type.blank? || question.type == type) &&
      (status.blank? || self.status.to_s == status)
  end

  private

  def text
    "#{question.qname}\n#{question.content.to_plain_text}".downcase
  end
end
