module QuestionsHelper
  REVIEW_STATUSES = {
    correct: ["Correct", "bg-success"],
    missed: ["Missed", "bg-danger"],
    unanswered: ["Not answered", "bg-secondary"],
    ungraded: ["Ungraded", "bg-light text-dark border"]
  }.freeze

  def review_status_badge(status)
    label, css = REVIEW_STATUSES.fetch(status)
    tag.span(label, class: "badge #{css}")
  end

  def review_status_options
    REVIEW_STATUSES.map { |status, (label, _)| [label, status] }
  end

  def recorded_answer(question)
    question.answer.presence || "Answer not provided"
  end

  def question_type(t)
    m = t.match(/^(\w+)Question$/)
    m ? m[1].capitalize : t
  end

  def question_icon(t)
    m = t.match(/^(\w+)Question$/)
    return nil unless m
    icons = { multichoice: 'list-ordered', numeric: 'graph', freeresponse: 'quote', shortanswer: 'pencil' }
    icons[m[1].downcase.to_sym]
  end

  def question_types
    %w{MultiChoiceQuestion NumericQuestion FreeResponseQuestion}
  end

  def question_input(q, currresponse)
    curr = currresponse ? currresponse.response : ""
    case q.type
    when "MultiChoiceQuestion"
      s = ""
      q.content.to_plain_text.each_line do |opt|
        opt.strip!
        next if opt.empty?
        input_id = "response_#{opt}"
        h = { class: "form-check-input", id: input_id }
        t = radio_button_tag('response', opt, opt == curr, **h)
        t += label_tag(nil, opt, for: input_id, class: "form-check-label ms-2")
        s = s + "<div class='form-check d-flex align-items-center mb-2'>" + t + "</div>"
      end
      s.html_safe
    when "NumericQuestion"
      number_field_tag :response, curr, step: 0.01, class: "form-control shadow-sm", placeholder: "Enter a number..."
    when "ShortAnswerQuestion"
      text_field_tag :response, curr, class: "form-control shadow-sm", autocomplete: "off", autocapitalize: "off", spellcheck: false, placeholder: "Type your answer..."
    when "FreeResponseQuestion"
      text_area_tag :response, curr, class: "form-control shadow-sm", rows: 3, placeholder: "Type your response here..."
    end
  end
end
