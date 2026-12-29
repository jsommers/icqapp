# Adds the questions in an uploaded question bank (JSON from ruql_to_icq.rb) to a
# course's practice bank. Questions are matched by key, so uploading a file again
# updates its questions. Nothing is ever deleted.
class PracticeImport
  FORMAT = "icq-practice"
  VERSIONS = [1, 2].freeze # 2 added text questions and generated questions with versions
  MAX_BYTES = 2.megabytes
  TYPES = { "choice" => MultiChoiceQuestion, "numeric" => NumericQuestion, "text" => ShortAnswerQuestion }.freeze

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
    unless data.is_a?(Hash) && data["format"] == FORMAT && VERSIONS.include?(data["version"]) && data["questions"].is_a?(Array)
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
    first = versions_of(item).first
    question.assign_attributes(
      qname: first["text"], answer: first["answer"], explanation: first["explanation"].presence,
      tags: item["tags"], practice: true,
      versions: (item["versions"] || []).map { |v| v.slice("text", "answer", "options", "explanation") }
    )
    options = first["options"] || []
    question.content = Question.options_html(options) if lines(question.content) != options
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

  # What differs between versions; a question without versions is its own only one.
  def versions_of(item)
    item["versions"] || [item]
  end

  def reject(item, reason)
    text = item["text"] || item.dig("versions", 0, "text") if item.is_a?(Hash) && !malformed_versions?(item)
    @rejected << [text.to_s.truncate(100).presence || "(no text)", reason]
  end

  # Why a question can't be used, or nil if it's fine.
  def problem(item)
    return "it is not a question" unless item.is_a?(Hash)
    return "its versions are not a list of questions" if malformed_versions?(item)
    unless text?(item["key"]) && versions_of(item).all? { |v| text?(v["text"]) && text?(v["answer"]) }
      return "it needs a key, text and answer"
    end
    return "its type is not choice, numeric or text" unless TYPES.key?(item["type"])
    return "its tags are not a list of words" unless item["tags"].is_a?(Array) && item["tags"].all? { |t| text?(t) }

    versions_of(item).each do |version|
      reason = item["type"] == "choice" ? choice_problem(version) : typed_problem(item["type"], version)
      return reason if reason
    end
    nil
  end

  def malformed_versions?(item)
    versions = versions_of(item)
    !(versions.is_a?(Array) && versions.any? && versions.all?(Hash))
  end

  def choice_problem(version)
    options = version["options"]
    return "it needs at least two options" unless options.is_a?(Array) && options.length > 1 && options.all? { |o| text?(o) }
    return "two of its options are the same" if options.map(&:downcase).uniq.length < options.length

    return "its answer is not one of its options" unless options.include?(version["answer"])

    "its options could not be stored" if lines(ActionText::Content.new(Question.options_html(options))) != options
  end

  def typed_problem(type, version)
    return "a #{type} question can't have options" if version["options"]

    "its answer is not a number" if type == "numeric" && !Float(version["answer"], exception: false)
  end

  def text?(value)
    value.is_a?(String) && value.present?
  end

  # Options as the rest of the app reads them.
  def lines(content)
    content.to_plain_text.each_line.map(&:strip)
  end
end
