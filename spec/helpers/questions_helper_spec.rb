require 'rails_helper'

RSpec.describe QuestionsHelper, type: :helper do
  describe "question_type" do
    it "should give text before Question" do
      expect(question_type("XQuestion")).to eq("X")
    end
  end

  describe "question_types" do
    it "should give the right list" do
      expect(question_types).to eq(%w{MultiChoiceQuestion NumericQuestion FreeResponseQuestion})
    end
  end

  describe "question_input" do
    it "ties each multiple choice label to its radio button" do
      q = FactoryBot.create(:multi_choice_question, course: FactoryBot.create(:course), content: "1: one<br>2: two")
      html = Capybara.string(question_input(q, nil))
      expect(html).to have_field("1: one", type: "radio")
      expect(html).to have_field("2: two", type: "radio")
    end
  end
end
