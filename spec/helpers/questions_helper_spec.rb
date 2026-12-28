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

  describe "unrecognized types" do
    it "falls back to the raw name and no icon or input" do
      expect(question_type("Mystery")).to eq("Mystery")
      expect(question_icon("Mystery")).to be_nil
      expect(question_input(Question.new(type: nil), nil)).to be_nil
    end
  end

  describe "question_icon" do
    it "has a distinct icon for every type" do
      expect(question_types.map { |t| question_icon(t) }.compact.uniq.size).to eq(3)
    end
  end

  describe "question_input" do
    it "skips blank lines between multiple choice options" do
      q = MultiChoiceQuestion.new(content: "one<br><br>two")
      expect(Capybara.string(question_input(q, nil))).to have_field(type: "radio", count: 2)
    end

    it "ties each multiple choice label to its radio button" do
      q = FactoryBot.create(:multi_choice_question, course: FactoryBot.create(:course), content: "1: one<br>2: two")
      html = Capybara.string(question_input(q, nil))
      expect(html).to have_field("1: one", type: "radio")
      expect(html).to have_field("2: two", type: "radio")
    end
  end
end
