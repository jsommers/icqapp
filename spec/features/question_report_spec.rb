require 'rails_helper'

RSpec.feature "Attendance", type: :feature do
  include Devise::Test::IntegrationHelpers

  describe "question report spec" do
    it "should show a report for admins (no responses)" do
      admin = FactoryBot.create(:admin)
      sign_in admin
      c = FactoryBot.create(:course)
      c.instructors << admin
      s = FactoryBot.create(:student)
      c.students << s
      q = FactoryBot.build(:numeric_question, :qname => "Q1", :course => c)
      c.questions << q
      q.save
      p = q.new_poll(:isopen => false, :round => 1)
      p.save
      visit question_report_path(c)
      expect(page.text).to match(/Question report for A Course/)
    end

    it "should show a report for admins (with response)" do
      admin = FactoryBot.create(:admin)
      sign_in admin
      c = FactoryBot.create(:course)
      c.instructors << admin
      s = FactoryBot.create(:student)
      c.students << s
      q = FactoryBot.build(:numeric_question, :qname => "Q1", :course => c)
      c.questions << q
      q.save
      p = q.new_poll(:isopen => false, :round => 1)
      p.save
      pr = p.new_response(:response => "stuff")
      pr.user = s
      pr.save
      visit question_report_path(c)
      expect(page.text).to match(/Question report for A Course/)
    end

    # The report's cell for the single student's response to a single poll.
    def reported_score(question, response)
      admin = FactoryBot.create(:admin)
      sign_in admin
      c = question.course
      c.instructors << admin
      s = FactoryBot.create(:student)
      c.students << s
      p = question.new_poll(:isopen => false, :round => 1)
      p.save!
      p.new_response(:response => response, :user => s).save!
      visit question_report_path(c)
      page.all("table tr").last.all("td").last.text
    end

    it "should score numeric responses by value" do
      q = FactoryBot.create(:numeric_question, :course => FactoryBot.create(:course), :answer => "42")
      expect(reported_score(q, "42")).to eq("1")
    end

    it "should score a wrong numeric response as incorrect" do
      q = FactoryBot.create(:numeric_question, :course => FactoryBot.create(:course), :answer => "42")
      expect(reported_score(q, "41")).to eq("0")
    end

    it "should mark a numeric response ungraded if the answer isn't a number" do
      q = FactoryBot.create(:numeric_question, :course => FactoryBot.create(:course), :answer => "about five")
      expect(reported_score(q, "5")).to eq("!")
    end

    it "should still score multiple choice responses by exact match" do
      q = FactoryBot.create(:multi_choice_question, :course => FactoryBot.create(:course), :content => "one<br>two", :answer => "Two")
      expect(reported_score(q, "two")).to eq("0")
    end

    it "should not allow a student to get to the question report" do
      admin = FactoryBot.create(:admin)
      c = FactoryBot.create(:course)
      s = FactoryBot.create(:student)
      c.students << s
      # The index forwards students to a course that's meeting now, so pick a
      # time outside of class (a Wednesday; the course meets TR).
      travel_to Time.new(2026, 9, 2, 9, 0) do
        sign_in s
        visit question_report_path(c)
        expect(page.current_path).to eq(courses_path)
      end
    end
  end

  describe "student question report" do
    it "should show past poll responses (no response)" do
      admin = FactoryBot.create(:admin)
      c = FactoryBot.create(:course)
      s = FactoryBot.create(:student)
      sign_in s
      c.students << s
      q = FactoryBot.build(:numeric_question, :qname => "Q1", :course => c)
      c.questions << q
      q.save
      p = q.new_poll(:isopen => false, :round => 1)
      p.save
      visit course_path(c)
      click_on "Review past questions"
      expect(page.current_path).to eq(course_questions_path(c))
      expect(page).to have_css("article", text: "Not answered")
      find("summary", text: "Show answer").click
      expect(page).to have_text("No responses")
    end

    it "should show past poll responses (with response)" do
      admin = FactoryBot.create(:admin)
      c = FactoryBot.create(:course)
      s = FactoryBot.create(:student)
      sign_in s
      c.students << s
      q = FactoryBot.build(:numeric_question, :qname => "Q1", :course => c, :answer => "42")
      c.questions << q
      q.save
      p = q.new_poll(:isopen => false, :round => 1)
      p.save
      pr = p.new_response(response: "42")
      pr.user = s
      pr.save
      visit course_path(c)
      click_on "Review past questions"
      expect(page.current_path).to eq(course_questions_path(c))
      expect(page).to have_css("article", text: "Correct")
      expect(page).to have_no_css("dd", text: "Round 1: 42")
      find("summary", text: "Show answer").click
      expect(page).to have_css("dd", text: "Round 1: 42")
    end
  end
end
