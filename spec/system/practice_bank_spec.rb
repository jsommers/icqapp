require "rails_helper"

RSpec.describe "Practice bank selection", type: :system do
  include Devise::Test::IntegrationHelpers

  before do
    driven_by(:selenium_headless)
    course = FactoryBot.create(:course)
    instructor = FactoryBot.create(:admin)
    course.instructors << instructor
    sign_in instructor
    %w[one two].each do |name|
      FactoryBot.create(:numeric_question, course: course, qname: name, answer: "42",
                                           practice: true, bank_key: name, tags: ["c"], content: "")
    end
    FactoryBot.create(:numeric_question, course: course, qname: "other", answer: "42",
                                         practice: true, bank_key: "other", tags: ["other"], content: "")
    visit course_practice_bank_path(course, tag: "c")
  end

  it "selects and deselects visible questions and deletes the selected ones" do
    expect(page).to have_button("Delete selected (0)", disabled: true)
    find("#select-all").set(true)
    expect(page).to have_css('input[aria-label="Select one"]:checked')
    expect(page).to have_css('input[aria-label="Select two"]:checked')
    expect(page).to have_button("Delete selected (2)")

    find('input[aria-label="Select one"]').set(false)
    expect(page).to have_css("#select-all:not(:checked)")
    expect(page.evaluate_script('document.querySelector("#select-all").indeterminate')).to be true
    expect(page).to have_button("Delete selected (1)")
    find("#select-all").set(true)
    find("#select-all").set(false)
    expect(page).to have_css('input[aria-label="Select one"]:not(:checked)')
    expect(page).to have_css('input[aria-label="Select two"]:not(:checked)')
    expect(page).to have_button("Delete selected (0)", disabled: true)

    find("#select-all").set(true)
    accept_confirm { click_button "Delete selected (2)" }
    expect(page).to have_content("2 questions deleted")
    expect(page).to have_content("1 question in the bank")
    expect(page).to have_content("other")
  end
end
