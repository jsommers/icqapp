require 'rails_helper'

RSpec.feature "Student question review", type: :feature do
  include Devise::Test::IntegrationHelpers

  let(:course) { FactoryBot.create(:course) }
  let(:student) { FactoryBot.create(:student) }

  before do
    course.students << student
    sign_in student
  end

  def polled(factory, name, response: nil, at: Time.current, **attrs)
    q = FactoryBot.create(factory, course: course, qname: name, **attrs)
    p = q.new_poll(isopen: false, round: 1, created_at: at).tap(&:save!)
    p.new_response(user: student, response: response).save! if response
    q
  end

  describe "the list" do
    before do
      polled(:numeric_question, "Hop count", answer: "4", response: "4", at: 3.days.ago)
      polled(:numeric_question, "Port number", answer: "80", response: "81", at: 1.day.ago)
      polled(:free_response_question, "Define latency", answer: "delay", at: 2.days.ago)
      visit course_questions_path(course)
    end

    def listed
      page.all("article h3").map(&:text)
    end

    it "is newest first under date headings" do
      expect(listed).to eq(["Port number", "Define latency", "Hop count"])
      expect(page).to have_css("h2", text: 1.day.ago.localtime.strftime("%b %d, %Y"))
    end

    it "keeps answers hidden until asked for" do
      expect(page).to have_no_css("dd", text: "delay")
      within("article", text: "Define latency") { find("summary").click }
      expect(page).to have_css("dd", text: "delay")
    end

    it "filters by status, type, and text, and can be cleared" do
      select "Missed", from: "Status"
      click_on "Filter"
      expect(listed).to eq(["Port number"])
      expect(page).to have_select("Status", selected: "Missed")

      click_on "Clear"
      expect(listed.size).to eq(3)

      select "Freeresponse", from: "Type"
      click_on "Filter"
      expect(listed).to eq(["Define latency"])

      click_on "Clear"
      fill_in "Search", with: "hop"
      click_on "Filter"
      expect(listed).to eq(["Hop count"])
    end

    it "says when nothing matches" do
      fill_in "Search", with: "zebra"
      click_on "Filter"
      expect(page).to have_text("No questions match")
    end
  end

  it "says when there is nothing to review" do
    visit course_questions_path(course)
    expect(page).to have_text("nothing to review yet")
  end

  describe "practice" do
    it "grades a multiple choice attempt" do
      polled(:multi_choice_question, "Pick", content: "one<br>two", answer: "two")
      visit course_questions_path(course)
      click_on "Practice"
      expect(page).to have_no_text("Correct")
      expect(page).to have_no_checked_field("two")

      choose "one"
      click_on "Check answer"
      expect(page).to have_text("Not quite")
      expect(page).to have_checked_field("one")

      choose "two"
      click_on "Check answer"
      expect(page).to have_text("Correct")
    end

    it "grades a numeric attempt" do
      q = polled(:numeric_question, "Count", answer: "4")
      visit course_question_path(course, q)
      fill_in "Enter a number", with: "4.0"
      click_on "Check answer"
      expect(page).to have_text("Correct")
    end

    it "shows the answer for comparison on a free response attempt" do
      q = polled(:free_response_question, "Define latency", answer: "delay")
      visit course_question_path(course, q)
      fill_in "Enter a text response", with: "time taken"
      click_on "Check answer"
      expect(page).to have_text("Compare your response")
      expect(page).to have_text("delay")
    end

    it "can reveal the answer without an attempt" do
      q = polled(:free_response_question, "Define latency", answer: "delay")
      visit course_question_path(course, q)
      expect(page).to have_no_css("details p", text: "delay")
      find("summary", text: "Show answer").click
      expect(page).to have_css("details p", text: "delay")
    end

    it "says so when no answer was recorded" do
      q = polled(:numeric_question, "Count", answer: nil)
      visit course_question_path(course, q)
      fill_in "Enter a number", with: "4"
      click_on "Check answer"
      expect(page).to have_text("Answer not provided")
      expect(page).to have_no_text("Not quite")
    end
  end
end
