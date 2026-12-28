class Question < ApplicationRecord
  has_rich_text :content

  belongs_to :course
  has_many :polls, :dependent => :destroy
  validates :qname, presence: true
  validates_associated :course
  validate :content_length

  # Questions students may review: polled at least once, with no poll open now.
  scope :reviewable, -> {
    polled = Poll.where.not(question_id: nil)
    where(id: polled.select(:question_id)).where.not(id: polled.active.select(:question_id))
  }

  def active_poll
    polls.active.first
  end

  # true or false if the response can be graded against the recorded answer,
  # nil if it can't (no usable answer, or a type that isn't auto-graded).
  def correct?(_response)
    nil
  end

protected
  def content_length
    return unless type == 'MultiChoiceQuestion'

    # Options can be as short as "A" and "B", so length only matters without
    # at least two of them.
    text = content.to_plain_text
    if text.length < 5 && text.lines.count(&:present?) < 2
      errors.add(:content, "missing sufficient length")
    end
  end

  def prompt; end
end
