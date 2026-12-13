class Poll < ApplicationRecord
  belongs_to :question
  has_many :poll_responses, dependent: :destroy
  has_many :users, through: :poll_responses

  validates_associated :question

  scope :active, -> { where(isopen: true) }

  after_create_commit :activate_question
  after_update_commit :deactivate_question

  def self.closeall(course)
    active.joins(:question).where(questions: { course_id: course.id }).update_all(isopen: false)
  end

  protected

  def activate_question
    pr = self.new_response
    broadcast_replace_to question.course, :active_question, partial: 'courses/activequestion', target: 'activequestion', locals: { course: self.question.course, question: self.question, poll: self, poll_response: pr, activepoll: true }
  end

  def deactivate_question
    broadcast_replace_later_to question.course, :active_question, partial: 'courses/activequestion', target: 'activequestion', locals: { course: self.question.course, question: self.question, poll: self, activepoll: false }
  end
end
