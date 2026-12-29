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

  # The practice bank: questions uploaded for students to try without a poll.
  serialize :tags, type: Array, coder: JSON
  scope :practice, -> { where(practice: true) }

  # Practice questions students may see now. One that's being polled is hidden
  # until the poll closes, so that its answer isn't given away.
  scope :practicable, -> { practice.where.not(id: Poll.active.where.not(question_id: nil).select(:question_id)) }

  # Everything but practice questions that have never been used in a poll.
  scope :in_class, -> { where(practice: false).or(where(id: Poll.where.not(question_id: nil).select(:question_id))) }

  # Generated practice questions have many versions with different numbers, each a
  # hash of "text", "answer", and maybe "options" and "explanation". The question's
  # own fields are those of the first version, which is what a poll uses.
  serialize :versions, type: Array, coder: JSON

  # Multiple choice options as content: one per line.
  def self.options_html(options)
    options.map { |o| ERB::Util.html_escape(o) }.join("<br>")
  end

  # An unsaved copy of the question with the given version's fields, or the
  # question itself if it has no versions.
  def version(index)
    return self if versions.empty?

    fields = versions.fetch(index)
    dup.tap do |copy|
      copy.assign_attributes(
        qname: fields["text"], answer: fields["answer"], explanation: fields["explanation"],
        content: Question.options_html(fields["options"] || [])
      )
    end
  end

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
