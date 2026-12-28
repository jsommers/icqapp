require 'rails_helper'

RSpec.describe "Student question review", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:course) { FactoryBot.create(:course) }
  let(:student) { FactoryBot.create(:student).tap { |s| course.students << s } }

  def question(name, in_course: course, answer: "secret-#{name}")
    FactoryBot.create(:free_response_question, course: in_course, qname: name, answer: answer)
  end

  def poll(question, open: false)
    question.new_poll(isopen: open, round: 1).tap(&:save!)
  end

  before { sign_in student }

  it "leaves live and unpolled questions, and their answers, out of the list" do
    question("unpolled")
    poll(question("live"), open: true)
    poll(question("closed"))
    get course_questions_path(course)
    expect(response.body).to include("closed", "secret-closed")
    expect(response.body).not_to include("secret-unpolled")
    expect(response.body).not_to include("secret-live")
  end

  it "does not allow practicing live, unpolled, or other courses' questions" do
    live = question("live")
    poll(live, open: true)
    foreign = question("foreign", in_course: FactoryBot.create(:course, name: "Other"))
    poll(foreign)
    [live, question("unpolled"), foreign].each do |q|
      get course_question_path(course, q), params: { response: "x" }
      expect(response).to redirect_to(courses_path)
    end
  end

  it "does not allow practice in a course the student isn't enrolled in" do
    other = FactoryBot.create(:course, name: "Other")
    q = question("foreign", in_course: other)
    poll(q)
    get course_question_path(other, q)
    expect(response).to redirect_to(courses_path)
  end

  it "never shows another student's response" do
    q = question("shared")
    poll(q).new_response(user: FactoryBot.create(:student), response: "someone else").save!
    get course_questions_path(course)
    expect(response.body).not_to include("someone else")
  end

  it "does not save practice attempts" do
    q = question("practice")
    poll(q)
    expect { get course_question_path(course, q), params: { response: "my try" } }
      .to change(PollResponse, :count).by(0).and change(Poll, :count).by(0)
    expect(response).to have_http_status(:success)
  end

  it "escapes a practice response" do
    q = question("practice")
    poll(q)
    get course_question_path(course, q), params: { response: "<script>alert(1)</script>" }
    expect(response.body).not_to include("<script>alert(1)")
  end

  it "tolerates malformed filter and response parameters" do
    q = question("practice")
    poll(q)
    get course_questions_path(course), params: { q: { a: "b" }, type: ["x"], status: { c: "d" } }
    expect(response).to have_http_status(:success)
    get course_question_path(course, q), params: { response: { a: "b" } }
    expect(response).to have_http_status(:success)
  end

  it "sends instructors to the question's polls" do
    admin = FactoryBot.create(:admin)
    course.instructors << admin
    sign_in admin
    q = question("mine")
    get course_question_path(course, q)
    expect(response).to redirect_to(course_question_polls_path(course, q))
  end
end
