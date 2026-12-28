require 'rails_helper'

# Every instructor-only route, tried by people who shouldn't be able to use it.
RSpec.describe "Instructor-only routes", type: :request do
  include Devise::Test::IntegrationHelpers
  include ActiveJob::TestHelper

  let(:course) { FactoryBot.create(:course) }
  let(:enrolled) { FactoryBot.create(:student).tap { |s| course.students << s } }
  let(:question) { FactoryBot.create(:numeric_question, course: course) }
  let(:poll) { question.new_poll(isopen: true, round: 1).tap(&:save!) }
  let(:cold_call) { course.cold_calls.first }

  ROUTES = {
    "new question" => -> { get new_course_question_path(course) },
    "create question" => -> { post course_questions_path(course), params: { question: { qname: "x", type: "NumericQuestion" } } },
    "delete question" => -> { delete course_question_path(course, question) },
    "list polls" => -> { get course_question_polls_path(course, question) },
    "show poll" => -> { get course_question_poll_path(course, question, poll) },
    "cold call from a poll" => -> { get course_question_poll_path(course, question, poll, coldcall: true) },
    "start poll" => -> { post course_question_polls_path(course, question) },
    "stop poll" => -> { patch course_question_poll_path(course, question, poll) },
    "delete poll" => -> { delete course_question_poll_path(course, question, poll) },
    "notify" => -> { post poll_notify_path(poll) },
    "list cold calls" => -> { get course_cold_calls_path(course) },
    "edit cold call" => -> { get edit_course_cold_call_path(course, cold_call) },
    "update cold call" => -> { patch course_cold_call_path(course, cold_call), params: { cold_call: { count: 9 } } },
    "open attendance" => -> { post open_attendance_path(course) },
    "close attendance" => -> { post close_attendance_path(course) },
    "attendance report" => -> { get attendance_report_path(course) },
    "question report" => -> { get question_report_path(course) },
    "create and activate" => -> { get "/x", params: { c: course.name, q: "sneaky", t: "n" } }
  }.freeze

  def state
    [Question.pluck(:id, :qname), Poll.pluck(:id, :isopen), ColdCall.pluck(:id, :count),
     Attendance.pluck(:id, :active), enqueued_jobs.count { |j| j["job_class"] =~ /Mail/ }]
  end

  before do
    enrolled
    poll
  end

  ROUTES.each do |name, request|
    it "turns away an enrolled student: #{name}" do
      sign_in enrolled
      expect { instance_exec(&request) }.not_to change { state }
      expect(response).to redirect_to(courses_path)
    end

    it "turns away an instructor of a different course: #{name}" do
      sign_in FactoryBot.create(:admin)
      expect { instance_exec(&request) }.not_to change { state }
      expect(response).to redirect_to(courses_path)
    end

    it "sends a signed-out visitor to sign in: #{name}" do
      expect { instance_exec(&request) }.not_to change { state }
      expect(response).to redirect_to(new_user_session_path)
    end
  end
end
