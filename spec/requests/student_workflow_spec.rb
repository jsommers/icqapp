require 'rails_helper'

RSpec.describe "Student workflow", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:course) { FactoryBot.create(:course) }
  let(:student) { FactoryBot.create(:student).tap { |s| course.students << s } }
  let(:question) { FactoryBot.create(:free_response_question, course: course) }
  let(:poll) { question.new_poll(isopen: true, round: 1).tap(&:save!) }

  before { sign_in student }

  def respond(text, **options)
    post course_question_poll_poll_responses_path(course, question, poll), params: { response: text }, **options
  end

  it "goes straight to a course that is meeting now, but otherwise lists courses" do
    travel_to Time.new(2026, 9, 1, 9, 0) do # a Tuesday
      get courses_path
      expect(response).to redirect_to(course_path(course))
    end
    travel_to Time.new(2026, 9, 2, 9, 0) do
      get courses_path
      expect(response).to have_http_status(:success)
    end
  end

  it "confirms a response, and replaces it rather than adding another" do
    respond("first")
    expect(flash[:notice]).to eq("Response recorded")
    respond("second")
    expect(poll.poll_responses.sole).to have_attributes(user: student, response: "second")
  end

  it "explains why a response wasn't saved" do
    respond("")
    expect(flash[:alert]).to eq("Saving response failed")
    poll.update!(isopen: false)
    respond("late")
    expect(flash[:alert]).to eq("Poll is not open")
    expect(PollResponse.count).to eq(0)
  end

  it "keeps the question on screen after a Turbo submission, saved or not" do
    respond("", as: :turbo_stream)
    expect(response.body).to include("Saving response failed", "Live Question")
    respond("hi", as: :turbo_stream)
    expect(response.body).to include("Response recorded", "Live Question", "Response Saved")
  end

  it "checks in once, however many times they click" do
    course.open_attendance
    2.times { post attendance_check_in_path(course) }
    expect(response).to redirect_to(course_path(course))
    expect(course.attendance_today.users).to eq([student])
  end

  it "can't check in on a day attendance was never opened" do
    post attendance_check_in_path(course)
    expect(response).to redirect_to(course_path(course))
    expect(Attendance.count).to eq(0)
  end

  it "can't check in after attendance closes, but can if it reopens" do
    course.open_attendance
    course.close_attendance
    post attendance_check_in_path(course)
    expect(response).to redirect_to(course_path(course))
    follow_redirect!
    expect(response.body).to include("Attendance check-in is not open")
    expect(course.attendance_today.users).to be_empty

    course.open_attendance
    post attendance_check_in_path(course)
    expect(flash[:alert]).to be_nil
    expect(course.attendance_today.users).to eq([student])
  end

  it "stays checked in when attendance closes afterwards" do
    course.open_attendance
    post attendance_check_in_path(course)
    course.close_attendance
    post attendance_check_in_path(course)
    expect(course.attendance_today.users).to eq([student])
  end
end
