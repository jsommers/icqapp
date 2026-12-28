# Adds the questions in an uploaded question bank (JSON from ruql_to_icq.rb) to a
# course's practice bank. Questions are matched by key, so uploading a file again
# updates its questions. Nothing is ever deleted.
class PracticeImport
  FORMAT = "icq-practice"
  VERSION = 1
  MAX_BYTES = 2.megabytes
  TYPES = { "choice" => MultiChoiceQuestion, "numeric" => NumericQuestion }.freeze

  class InvalidFile < StandardError; end

  attr_reader :added, :updated, :unchanged, :rejected

  def initialize(course, json)
    @course = course
    @items = parse(json)
    @added = @updated = @unchanged = 0
    @rejected = [] # [[question text, reason], ...]
  end

  def run
    Question.transaction { @items.each { |item| import(item) } }
    self
  end

  private

  def parse(json)
    raise InvalidFile, "The file is too large" if json.bytesize > MAX_BYTES

    data = JSON.parse(json.dup.force_encoding(Encoding::UTF_8))
    unless data.is_a?(Hash) && data["format"] == FORMAT && data["version"] == VERSION && data["questions"].is_a?(Array)
      raise InvalidFile, "This is not a practice question file made by ruql_to_icq.rb"
    end

    data["questions"]
  rescue JSON::ParserError, EncodingError
    raise InvalidFile, "The file is not valid JSON"
  end

  def import(item)
    reason = problem(item)
    return reject(item, reason) if reason

    question = @course.questions.find_or_initialize_by(bank_key: item["key"])
    question = question.becomes!(TYPES[item["type"]])
    question.assign_attributes(
      qname: item["text"], answer: item["answer"], explanation: item["explanation"].presence,
      tags: item["tags"], practice: true
    )
    options = item["options"] || []
    question.content = options_html(options) if stored_options(question) != options
    return reject(item, "its options could not be stored") if stored_options(question) != options

    save(question)
  end

  def save(question)
    if question.new_record?
      @added += 1
    elsif question.changed? || question.content.changed?
      @updated += 1
    else
      @unchanged += 1
    end
    question.save!
  end

  def reject(item, reason)
    text = item["text"] if item.is_a?(Hash)
    @rejected << [text.to_s.truncate(100).presence || "(no text)", reason]
  end

  # Why a question can't be used, or nil if it's fine.
  def problem(item)
    return "it is not a question" unless item.is_a?(Hash)
    return "it needs a key, text and answer" unless %w[key text answer].all? { |k| text?(item[k]) }
    return "its type is not choice or numeric" unless TYPES.key?(item["type"])
    return "its tags are not a list of words" unless item["tags"].is_a?(Array) && item["tags"].all? { |t| text?(t) }

    item["type"] == "choice" ? choice_problem(item) : numeric_problem(item)
  end

  def choice_problem(item)
    options = item["options"]
    return "it needs at least two options" unless options.is_a?(Array) && options.length > 1 && options.all? { |o| text?(o) }
    return "two of its options are the same" if options.map(&:downcase).uniq.length < options.length

    "its answer is not one of its options" unless options.include?(item["answer"])
  end

  def numeric_problem(item)
    return "a numeric question can't have options" if item["options"]

    "its answer is not a number" unless Float(item["answer"], exception: false)
  end

  def text?(value)
    value.is_a?(String) && value.present?
  end

  def stored_options(question)
    question.content.to_plain_text.each_line.map(&:strip)
  end

  # One option per line, the way the rest of the app reads them.
  def options_html(options)
    options.map { |o| ERB::Util.html_escape(o) }.join("<br>")
  end
end
