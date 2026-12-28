class Question < ApplicationRecord
  has_rich_text :content

  belongs_to :course
  has_many :polls, :dependent => :destroy
  validates :qname, presence: true
  validates_associated :course
  validate :content_length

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
    if type == 'MultiChoiceQuestion' && content.to_plain_text.length < 5
      errors.add(:content, "missing sufficient length")
    end
  end

  def prompt; end
end
