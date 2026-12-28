require 'rails_helper'

RSpec.describe "Question grading", type: :model do
  let(:course) { FactoryBot.create(:course) }

  describe MultiChoiceQuestion do
    def question(answer, content: "1: one<br>2: two<br>3: three")
      FactoryBot.create(:multi_choice_question, course: course, content: content, answer: answer)
    end

    it "lists its options" do
      expect(question(nil).options).to eq(["1: one", "2: two", "3: three"])
    end

    it "grades a matching option as correct and another as incorrect" do
      q = question("2: two")
      expect(q.correct?("2: two")).to be true
      expect(q.correct?("1: one")).to be false
    end

    it "ignores case and surrounding whitespace" do
      expect(question(" 2: TWO ").correct?("2: two")).to be true
    end

    it "is ungraded when the answer is not one of the options" do
      expect(question("B").correct?("2: two")).to be_nil
    end

    it "is ungraded when there is no answer" do
      expect(question(nil).correct?("2: two")).to be_nil
      expect(question("").correct?("2: two")).to be_nil
    end
  end

  describe NumericQuestion do
    def question(answer)
      FactoryBot.create(:numeric_question, course: course, answer: answer)
    end

    it "compares by value, whether given text or a number" do
      q = question("42")
      expect(q.correct?("42")).to be true
      expect(q.correct?("42.0")).to be true
      expect(q.correct?(42.0)).to be true
      expect(q.correct?("41")).to be false
    end

    it "compares to the two decimals the response input accepts" do
      q = question("3.14159")
      expect(q.correct?("3.14")).to be true
      expect(q.correct?("3.15")).to be false
    end

    it "treats a non-numeric response as incorrect" do
      expect(question("0").correct?("stuff")).to be false
    end

    it "is ungraded when the answer is missing or not a number" do
      expect(question(nil).correct?("1")).to be_nil
      expect(question("").correct?("1")).to be_nil
      expect(question("about five").correct?("5")).to be_nil
    end
  end

  describe FreeResponseQuestion do
    it "is never graded automatically" do
      q = FactoryBot.create(:free_response_question, course: course, answer: "yes")
      expect(q.correct?("yes")).to be_nil
    end
  end
end
