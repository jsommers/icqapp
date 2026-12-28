require 'rails_helper'

# End to end: a question created and activated through /x, answered by
# students, closed, and then reviewed and practiced.
RSpec.feature "Reviewing questions created with /x", type: :feature, js: true do
  include Devise::Test::IntegrationHelpers

  let(:admin) { FactoryBot.create(:admin) }
  let(:right) { FactoryBot.create(:student) }
  let(:wrong) { FactoryBot.create(:student) }
  let(:course) { FactoryBot.create(:course, name: "COSC415F22") }

  before do
    course.instructors << admin
    course.students << [right, wrong]
  end

  def activate(**params)
    sign_in admin
    visit "/x?#{{ c: course.name, **params }.to_query}"
    expect(page).to have_text("Started new poll")
  end

  def stop_poll
    sign_in admin
    visit course_question_poll_path(course, Question.last, Poll.last)
    click_on "Stop poll"
    expect(page).to have_text("Poll stopped")
  end

  # Yields to fill in the live question, then checks it isn't reviewable yet.
  def respond_as(student, prompt)
    sign_in student
    visit course_path(course)
    yield
    click_on prompt
    expect(page).to have_text("Response Saved")
    visit course_questions_path(course)
    expect(page).to have_text("nothing to review yet")
  end

  def expect_review(student, name, status:, response:, answer:)
    sign_in student
    visit course_questions_path(course)
    within("article", text: name) do
      expect(page).to have_css(".badge", text: status)
      expect(page).to have_no_css("dd")
      find("summary").click
      expect(page).to have_css("dd", exact_text: answer)
      expect(page).to have_css("dd", exact_text: "Round 1: #{response}")
      click_on "Practice"
    end
    expect(page).to have_button("Check answer")
  end

  def expect_report_marks(right_mark, wrong_mark)
    sign_in admin
    visit question_report_path(course)
    expect(page).to have_text("Question report for")
    marks = page.all("table tr").last.all("td").map(&:text).last(2)
    order = course.students.to_a.map { |s| s == right ? right_mark : wrong_mark }
    expect(marks).to eq(order)
  end

  it "works for multiple choice with explicit options" do
    activate(q: "Which is even?", n: 3, o: "1: one\n2: two\n3: three\n", a: "2: two")
    respond_as(right, "Submit response") { choose "2: two" }
    respond_as(wrong, "Submit response") { choose "3: three" }
    stop_poll

    expect_review(right, "Which is even?", status: "Correct", response: "2: two", answer: "2: two")
    expect_review(wrong, "Which is even?", status: "Missed", response: "3: three", answer: "2: two")
    choose "1: one"
    click_on "Check answer"
    expect(page).to have_text("Not quite")
    choose "2: two"
    click_on "Check answer"
    expect(page).to have_text("Correct!")
    expect_report_marks("1", "0")
  end

  it "works for multiple choice with default lettered options" do
    activate(q: "Pick a letter", n: 4, a: "B")
    respond_as(right, "Submit response") { choose "B" }
    respond_as(wrong, "Submit response") { choose "D" }
    stop_poll

    expect_review(right, "Pick a letter", status: "Correct", response: "B", answer: "B")
    expect_review(wrong, "Pick a letter", status: "Missed", response: "D", answer: "B")
    choose "B"
    click_on "Check answer"
    expect(page).to have_text("Correct!")
    expect_report_marks("1", "0")
  end

  it "works for numeric questions" do
    activate(q: "What is 5/2?", t: "n", a: "2.5")
    respond_as(right, "Enter a number") { fill_in "response", with: "2.50" }
    respond_as(wrong, "Enter a number") { fill_in "response", with: "2" }
    stop_poll

    expect_review(right, "What is 5/2?", status: "Correct", response: "2.50", answer: "2.5")
    expect_review(wrong, "What is 5/2?", status: "Missed", response: "2", answer: "2.5")
    fill_in "Enter a number", with: "3"
    click_on "Check answer"
    expect(page).to have_text("Not quite")
    fill_in "Enter a number", with: "2.5"
    click_on "Check answer"
    expect(page).to have_text("Correct!")
    expect_report_marks("1", "0")
  end

  it "releases a question for review when /x activates the next one" do
    activate(q: "First question", n: 2, a: "A")
    activate(q: "Second question", t: "n", a: "1")
    sign_in right
    visit course_questions_path(course)
    expect(page).to have_css("article", count: 1, text: "First question")
    expect(page).to have_no_text("Second question")
  end
end
