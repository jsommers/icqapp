require 'rails_helper'

RSpec.feature "NewQuestions", type: :feature do
  include Devise::Test::IntegrationHelpers

  describe "destroy a question", js: true do
    before (:each) do
      admin = FactoryBot.create(:admin)
      @c = FactoryBot.create(:course)
      @c.instructors << admin
      sign_in admin
    end

    it "should succeed if qname is included for numeric response" do
      visit course_questions_path(@c)
      click_on "Create a new question"
      fill_in "question_qname", :with => "NEWQ"
      select "NumericQuestion", from: "question_type"
      find("trix-editor").set("question content")
      click_on "Create Question"
      expect(page).to have_text("NEWQ created")
      expect(page).to have_current_path(course_questions_path(@c))
      dismiss_confirm { click_on "Delete" }
      expect(page).to have_text("NEWQ")
      expect(Question.exists?(qname: "NEWQ")).to be true
      accept_confirm { click_on "Delete" }
      expect(page).to have_text("NEWQ destroyed")
      expect(page).to have_current_path(course_questions_path(@c))
    end
  end
end
