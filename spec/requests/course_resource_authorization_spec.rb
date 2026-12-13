require 'rails_helper'

RSpec.describe "Course resource authorization", type: :request do
  include Devise::Test::IntegrationHelpers
  include ActiveJob::TestHelper

  let(:instructor) { FactoryBot.create(:admin) }
  let(:course) { FactoryBot.create(:course) }
  let(:other_course) { FactoryBot.create(:course, name: "Other course") }
  let(:question) { FactoryBot.create(:numeric_question, course: course) }
  let(:other_question) { FactoryBot.create(:numeric_question, course: other_course) }
  let(:other_poll) { other_question.new_poll(isopen: true, round: 1).tap(&:save!) }

  before do
    course.instructors << instructor
    sign_in instructor
  end

  it "rejects questions belonging to another course without closing the current poll" do
    own_poll = question.new_poll(isopen: true, round: 1).tap(&:save!)
    get course_question_polls_path(course, other_question)
    expect(response).to redirect_to(courses_path)
    post course_question_polls_path(course, other_question)
    expect(response).to redirect_to(courses_path)
    expect(own_poll.reload.isopen).to be true
    expect(other_question.polls).to be_empty
  end

  it "rejects viewing, closing, or deleting a poll outside the route's question" do
    foreign_poll = other_poll
    get course_question_poll_path(course, question, foreign_poll)
    expect(response).to redirect_to(courses_path)
    patch course_question_poll_path(course, question, foreign_poll)
    expect(response).to redirect_to(courses_path)
    delete course_question_poll_path(course, question, foreign_poll)
    expect(response).to redirect_to(courses_path)
    expect(foreign_poll.reload.isopen).to be true
  end

  it "rejects a poll from a different question in the same course" do
    another_question = FactoryBot.create(:numeric_question, course: course)
    poll = another_question.new_poll(isopen: true, round: 1).tap(&:save!)
    delete course_question_poll_path(course, question, poll)
    expect(response).to redirect_to(courses_path)
    expect(poll.reload.isopen).to be true
  end

  it "sends notifications only for the instructor's courses, regardless of poll and course IDs" do
    foreign_poll = other_poll
    own_poll = question.new_poll(isopen: false, round: 1).tap(&:save!)
    clear_enqueued_jobs
    post poll_notify_path(foreign_poll)
    expect(response).to redirect_to(courses_path)
    expect(enqueued_jobs).to be_empty

    post poll_notify_path(own_poll)
    expect(response).to redirect_to(course_question_poll_path(course, question, own_poll))
    expect(enqueued_jobs.size).to eq(1)
  end

  it "rejects edits and updates to another course's cold calls" do
    other_course.students << FactoryBot.create(:student)
    cold_call = other_course.cold_calls.first
    get edit_course_cold_call_path(course, cold_call)
    expect(response).to redirect_to(courses_path)
    patch course_cold_call_path(course, cold_call), params: { cold_call: { count: 42 } }
    expect(response).to redirect_to(courses_path)
    expect(cold_call.reload.count).to eq(0)
  end

  it "rejects students submitting to foreign polls or mismatched questions" do
    student = FactoryBot.create(:student)
    course.students << student
    sign_in student
    foreign_poll = other_poll
    another_question = FactoryBot.create(:numeric_question, course: course)
    same_course_poll = another_question.new_poll(isopen: true, round: 1).tap(&:save!)
    post course_question_poll_poll_responses_path(course, other_question, foreign_poll), params: { response: "1" }
    expect(response).to redirect_to(courses_path)
    post course_question_poll_poll_responses_path(course, question, foreign_poll), params: { response: "2" }
    expect(response).to redirect_to(courses_path)
    post course_question_poll_poll_responses_path(course, question, same_course_poll), params: { response: "3" }
    expect(response).to redirect_to(courses_path)
    expect(foreign_poll.poll_responses).to be_empty
    expect(same_course_poll.poll_responses).to be_empty
  end

  it "does not allow students to notify even for an enrolled course" do
    student = FactoryBot.create(:student)
    course.students << student
    sign_in student
    poll = question.new_poll(isopen: false, round: 1).tap(&:save!)
    clear_enqueued_jobs
    post poll_notify_path(poll)
    expect(response).to redirect_to(courses_path)
    expect(enqueued_jobs).to be_empty
  end
end
