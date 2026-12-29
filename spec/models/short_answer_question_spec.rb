require 'rails_helper'

RSpec.describe ShortAnswerQuestion do
  def grade(answer, response)
    ShortAnswerQuestion.new(answer: answer).correct?(response)
  end

  it "compares 0x and 0b answers by value" do
    ["0x1F", "0x1f", "1F", " 0X001f "].each { |r| expect(grade("0x1F", r)).to be(true), r }
    ["0x1E", "31g", "", nil].each { |r| expect(grade("0x1F", r)).to be(false), r.inspect }
    ["0b1010", "1010", "0000 1010"].each { |r| expect(grade("0b1010", r)).to be(true), r }
    expect(grade("0b1010", "0xA")).to be(false)
  end

  it "compares other answers exactly, except for case and spaces" do
    expect(grade("0011", "00 11")).to be(true)
    expect(grade("0011", "11")).to be(false)
    expect(grade("LDR", "ldr")).to be(true)
    expect(grade("0xyz", "0XYZ")).to be(true)
  end

  it "can't grade without an answer" do
    expect(grade(nil, "x")).to be_nil
  end
end
