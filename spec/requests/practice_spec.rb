require 'rails_helper'

RSpec.describe "Practice bank", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:course) { FactoryBot.create(:course) }
  let(:student) { FactoryBot.create(:student).tap { |s| course.students << s } }
  let(:admin) { FactoryBot.create(:admin).tap { |a| course.instructors << a } }

  def practice(name, answer: "42", tags: ["c"], **attrs)
    FactoryBot.create(:numeric_question, course: course, qname: name, answer: answer, practice: true,
                                         bank_key: name, tags: tags, content: "", **attrs)
  end

  def poll(question, open: false)
    question.new_poll(isopen: open, round: 1).tap(&:save!)
  end

  def upload(json)
    file = Rack::Test::UploadedFile.new(StringIO.new(json), "application/json", original_filename: "bank.json")
    post course_practice_path(course), params: { file: file }
  end

  def bank(*questions)
    { format: "icq-practice", version: 1, questions: questions }.to_json
  end

  let(:choice) do
    { key: "k", type: "choice", text: "Test bit 5 of `x`", tags: ["masks"], answer: "x & (1 << 5)",
      options: ["x & (1 << 5)", "<i>x</i>"], explanation: "Use `&`." }
  end

  describe "as a student" do
    before { sign_in student }

    it "grades an attempt, explains it, and saves nothing" do
      q = practice("What is `6 * 7`?", explanation: "It is 6 * 7.")
      get course_practice_path(course)
      expect(response.body).to include("What is <code>6 * 7</code>?")
      expect { get course_practice_path(course), params: { question: q.id, response: "42" } }
        .to change(PollResponse, :count).by(0).and change(Poll, :count).by(0)
      expect(response.body).to include("Correct!", "It is 6 * 7.")
      get course_practice_path(course), params: { question: q.id, response: "41" }
      expect(response.body).to include("Not quite.")
    end

    it "goes through every question of a topic once" do
      names = %w[one two three].each { |n| practice(n, tags: %w[c loops]) }
      practice("elsewhere", tags: ["rust"])
      get course_practice_path(course), params: { topic: "loops" }
      seen = []
      loop do
        page = Nokogiri::HTML(response.body)
        seen << page.at_css("#main h1").text
        link = page.css("a").find { |a| a.text == "Next question" }
        break unless link

        get link["href"]
      end
      expect(seen).to match_array(names)
      expect(response.body).to include("Start over in a new order")
    end

    it "shows all topics when the topic is unknown" do
      practice("one")
      get course_practice_path(course), params: { topic: "nope", seed: { a: "b" }.to_s, question: "x" }
      expect(response.body).to include("Question 1 of 1")
    end

    it "says so when the bank is empty" do
      get course_practice_path(course)
      expect(response.body).to include("no practice questions yet")
      get course_path(course)
      expect(response.body).not_to include(course_practice_path(course))
    end

    it "links to practice from the course page when there are questions" do
      practice("one")
      get course_path(course)
      expect(response.body).to include(course_practice_path(course))
    end

    it "never shows questions that aren't in the bank" do
      hidden = FactoryBot.create(:numeric_question, course: course, qname: "for class", answer: "99")
      practice("one")
      get course_practice_path(course), params: { question: hidden.id, response: "99" }
      expect(response.body).not_to include("for class", "Correct!")
    end

    it "hides a practice question while it is being polled" do
      q = practice("live one")
      open_poll = poll(q, open: true)
      get course_practice_path(course), params: { question: q.id }
      expect(response.body).not_to include("live one")
      open_poll.update!(isopen: false)
      get course_practice_path(course)
      expect(response.body).to include("live one")
    end

    it "keeps unpolled practice questions out of past questions" do
      q = practice("only practice")
      get course_questions_path(course)
      expect(response.body).not_to include("only practice")
      get course_question_path(course, q)
      expect(response).to redirect_to(courses_path)
      poll(q)
      get course_questions_path(course)
      expect(response.body).to include("only practice")
    end

    it "cannot upload" do
      get course_practice_bank_path(course)
      expect(response).to redirect_to(courses_path)
      get new_course_practice_path(course)
      expect(response).to redirect_to(courses_path)
      expect { upload(bank(choice)) }.not_to change(Question, :count)
      expect(response).to redirect_to(courses_path)
    end

    it "cannot practice in another course" do
      get course_practice_path(FactoryBot.create(:course, name: "Other"))
      expect(response).to redirect_to(courses_path)
    end
  end

  describe "generated questions" do
    let(:versions) { [10, 20, 30].map { |n| { "text" => "Double #{n}?", "answer" => (2 * n).to_s, "explanation" => "#{n} + #{n}" } } }
    let!(:q) { practice("Double 10?", answer: "20", versions: versions) }
    let(:page) { Nokogiri::HTML(response.body) }
    before { sign_in student }

    def attempt(**params)
      get course_practice_path(course), params: { question: q.id, **params }
      Nokogiri::HTML(response.body)
    end

    it "shows a version and grades against that one, saving nothing" do
      get course_practice_path(course)
      shown = page.at_css("#main h1").text
      index = page.at_css("input[name=version]")["value"].to_i
      expect(shown).to eq(versions[index]["text"])

      expect { attempt(version: 2, response: "60") }
        .to change(PollResponse, :count).by(0).and change(Poll, :count).by(0).and change(Question, :count).by(0)
      expect(response.body).to include("Double 30?", "Correct!", "30 + 30")
      attempt(version: 2, response: "20")
      expect(response.body).to include("Double 30?", "Not quite.")
    end

    it "offers a different version of the same question" do
      link = attempt(version: 1).css("a").find { |a| a.text == "Try another version" }
      get link["href"]
      expect(page.at_css("#main h1").text).to match(/Double [13]0\?/)
      expect(response.body).to include("Question 1 of 1")
    end

    it "doesn't grade without a valid version" do
      [nil, "3", "-1", "x", { a: 1 }].each do |version|
        attempt(version: version, response: "20")
        expect(response.body).to match(/Double \d0\?/)
        expect(response.body).not_to match(/Correct!|Not quite/)
      end
    end

    it "doesn't offer another version when there is only one" do
      q.update!(versions: versions.take(1))
      attempt(version: 0)
      expect(response.body).not_to include("Try another version")
    end
  end

  describe "short answer questions" do
    let(:q) do
      ShortAnswerQuestion.create!(course: course, qname: "31 in hex?", answer: "0x1F", practice: true, bank_key: "h", tags: ["hex"])
    end

    it "are graded for students" do
      sign_in student
      get course_practice_path(course), params: { question: q.id, response: "1f" }
      expect(response.body).to include("Correct!", 'type="text"')
    end

    it "work in a poll and its report" do
      p = poll(q)
      p.new_response(response: "0x1f", user: student).save!
      sign_in admin
      get course_question_poll_path(course, q, p)
      expect(Nokogiri::HTML(response.body).at_css("#responses tr.correct").text).to include("0x1f")
      get question_report_path(course)
      expect(controller.instance_variable_get(:@response_matrix).first.last).to eq("1")
    end
  end

  describe "choosing questions to delete" do
    let!(:masks) { practice("mask one", tags: %w[c masks]) }
    let!(:heap) { practice("heap one", tags: %w[c heap], versions: [{ "text" => "heap one", "answer" => "42" }]) }
    let(:names) { Nokogiri::HTML(response.body).css("tbody td:nth-child(2) a").map(&:text) }

    def remove(*questions, **params)
      delete course_practice_path(course), params: { ids: questions.map(&:id), **params }
    end

    it "filters by tag, and shows everything for an unknown tag" do
      sign_in admin
      get course_practice_bank_path(course), params: { tag: "masks" }
      expect(names).to eq(["mask one"])
      expect(response.body).to include("c (2)", "heap (1)", "2 questions in the bank")
      get course_practice_bank_path(course), params: { tag: "nope" }
      expect(Nokogiri::HTML(response.body).css("tbody tr").length).to eq(2)
      expect(response.body).to include("1 version")
    end

    it "deletes the selected questions with their polls and keeps the filter" do
      poll(masks)
      sign_in admin
      expect { remove(masks, tag: "c") }.to change(Question, :count).by(-1).and change(Poll, :count).by(-1)
      expect(response).to redirect_to(course_practice_bank_path(course, tag: "c"))
      expect(flash[:notice]).to eq("1 question deleted")
      expect(course.questions).to eq([heap])
    end

    it "deletes several at once, or none" do
      sign_in admin
      expect { delete course_practice_path(course) }.not_to change(Question, :count)
      expect(flash[:notice]).to eq("0 questions deleted")
      expect { remove(masks, heap) }.to change(Question, :count).by(-2)
      expect(response).to redirect_to(course_practice_bank_path(course))
    end

    it "ignores in-class questions and other courses" do
      in_class = FactoryBot.create(:numeric_question, course: course)
      other = FactoryBot.create(:course, name: "Other")
      elsewhere = FactoryBot.create(:numeric_question, course: other, practice: true)
      sign_in admin
      expect { remove(in_class, elsewhere) }.not_to change(Question, :count)
    end

    it "is not for students" do
      sign_in student
      expect { remove(masks) }.not_to change(Question, :count)
      expect(response).to redirect_to(courses_path)
    end
  end

  describe "as an instructor" do
    before { sign_in admin }

    it "uploads a file, reports the result, and lists the bank" do
      upload(bank(choice, choice.merge(key: "bad", answer: "nope")))
      expect(response.body).to include("1 added, 0 updated, 0 unchanged, 1 rejected", "its answer is not one of its options")
      expect(response.body).to include("x &amp; (1 &lt;&lt; 5)")
      upload(bank(choice))
      expect(response.body).to include("0 added, 0 updated, 1 unchanged, 0 rejected")
      sign_in student
      get course_practice_path(course)
      expect(response.body).to include("&lt;i&gt;x&lt;/i&gt;")
      expect(response.body).not_to include("<i>x</i>")
    end

    it "shows the upload page and the bank, linked from the question list" do
      practice("in the bank")
      get course_questions_path(course)
      expect(response.body).to include(course_practice_bank_path(course))
      get course_practice_bank_path(course)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("in the bank", "1 question in the bank")
    end

    it "changes nothing when the file is bad or missing" do
      expect { upload("oops") }.not_to change(Question, :count)
      expect(response).to redirect_to(course_practice_bank_path(course))
      expect(flash[:warning]).to include("not valid JSON")
      post course_practice_path(course)
      expect(flash[:warning]).to include("Choose a file")
    end

    it "redirects the old upload URL to the bank with its filter" do
      get new_course_practice_path(course), params: { tag: "masks" }
      expect(response).to redirect_to(course_practice_bank_path(course, tag: "masks"))
    end

    it "cannot upload to a course they don't teach" do
      other = FactoryBot.create(:course, name: "Other")
      expect { post course_practice_path(other) }.not_to change(Question, :count)
      expect(response).to redirect_to(courses_path)
    end

    it "keeps practice questions out of the main list and the report until polled" do
      q = practice("only practice")
      get course_questions_path(course)
      expect(response.body).not_to include("only practice")
      get question_report_path(course)
      expect(controller.instance_variable_get(:@response_matrix)).to be_empty
      poll(q)
      get course_questions_path(course)
      expect(response.body).to include("only practice")
    end
  end
end
