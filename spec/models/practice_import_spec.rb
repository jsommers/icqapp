require 'rails_helper'

RSpec.describe PracticeImport do
  let(:course) { FactoryBot.create(:course) }
  let(:choice) do
    { key: "c1", type: "choice", text: "Which tests bit 5 of `x`?", tags: %w[bitwise masks],
      options: ["x & (1 << 5)", "x < 5 && x > 3", "<b>x</b>", "x & 5"], answer: "x & (1 << 5)", explanation: "AND keeps the bit." }
  end
  let(:numeric) { { key: "n1", type: "numeric", text: "What is 0x10?", tags: ["number-bases"], answer: "16" } }

  def file(*questions, **overrides)
    { format: "icq-practice", version: 1, title: "Bank", questions: questions }.merge(overrides).to_json
  end

  def import(*questions)
    PracticeImport.new(course, file(*questions)).run
  end

  it "adds choice and numeric questions as practice questions" do
    expect(import(choice, numeric)).to have_attributes(added: 2, updated: 0, unchanged: 0, rejected: [])
    q = course.questions.find_by(bank_key: "c1")
    expect(q).to be_a(MultiChoiceQuestion)
    expect(q).to have_attributes(practice: true, tags: %w[bitwise masks], explanation: "AND keeps the bit.")
    n = course.questions.find_by(bank_key: "n1")
    expect(n).to be_a(NumericQuestion)
    expect(n.correct?("16")).to be(true)
    expect(n.correct?("17")).to be(false)
  end

  it "keeps < and & in options, and grades every option correctly" do
    import(choice)
    q = course.questions.find_by(bank_key: "c1")
    expect(q.options).to eq(choice[:options])
    expect(q.options.map { |o| q.correct?(o) }).to eq([true, false, false, false])
  end

  it "updates by key on a repeat upload and deletes nothing" do
    import(choice, numeric)
    expect(import(choice, numeric)).to have_attributes(added: 0, updated: 0, unchanged: 2)
    changed = choice.merge(options: ["x & (1 << 5)", "x | 5"])
    expect(import(changed)).to have_attributes(added: 0, updated: 1, unchanged: 0)
    expect(import(numeric.merge(answer: "17"))).to have_attributes(updated: 1)
    expect(course.questions.count).to eq(2)
    expect(course.questions.find_by(bank_key: "c1").options).to eq(["x & (1 << 5)", "x | 5"])
  end

  it "can change a question's type" do
    import(choice)
    import(choice.except(:options).merge(type: "numeric", answer: "5"))
    q = course.questions.find_by(bank_key: "c1")
    expect(q).to be_a(NumericQuestion)
    expect(q.content.to_plain_text).to eq("")
  end

  it "keeps the same key separate in different courses" do
    import(choice)
    other = FactoryBot.create(:course, name: "Other")
    expect(PracticeImport.new(other, file(choice)).run.added).to eq(1)
    expect(course.questions.count).to eq(1)
  end

  it "rejects bad questions with a reason and imports the rest" do
    bad = {
      "it is not a question" => "text",
      "it needs a key, text and answer" => choice.merge(answer: nil),
      "its type is not choice or numeric" => choice.merge(type: "essay"),
      "its tags are not a list of words" => choice.merge(tags: "bitwise"),
      "it needs at least two options" => choice.merge(options: ["x"]),
      "two of its options are the same" => choice.merge(options: %w[a A]),
      "its answer is not one of its options" => choice.merge(answer: "x"),
      "a numeric question can't have options" => numeric.merge(options: %w[1 2]),
      "its answer is not a number" => numeric.merge(answer: "ten"),
      "its options could not be stored" => choice.merge(options: ["two\nlines", "one"], answer: "one")
    }
    result = import(*bad.values, numeric)
    expect(result.rejected.map(&:last)).to eq(bad.keys)
    expect(result.rejected.first.first).to eq("(no text)")
    expect(result.added).to eq(1)
    expect(course.questions.count).to eq(1)
  end

  it "refuses a file that isn't a question bank" do
    ["not json", "[]", file(format: "other"), file(version: 2), file(questions: nil), "\xff\xfe"].each do |json|
      expect { PracticeImport.new(course, json) }.to raise_error(PracticeImport::InvalidFile)
    end
    stub_const("PracticeImport::MAX_BYTES", 10)
    expect { PracticeImport.new(course, file(choice)) }.to raise_error(PracticeImport::InvalidFile, /too large/)
  end
end
