require 'rails_helper'

RSpec.describe "Instructor workflow", type: :request do
  include Devise::Test::IntegrationHelpers
  include ActiveJob::TestHelper

  let(:admin) { FactoryBot.create(:admin) }
  let(:course) { FactoryBot.create(:course).tap { |c| c.instructors << admin } }
  let(:question) { FactoryBot.create(:numeric_question, course: course, qname: "Q1") }

  def poll(isopen: true, round: 1)
    question.new_poll(isopen: isopen, round: round).tap(&:save!)
  end

  before { sign_in admin }

  it "lists every question, including unpolled ones, grouped by type" do
    question
    FactoryBot.create(:free_response_question, course: course, qname: "Q2")
    get course_questions_path(course)
    expect(response.body.index("Q2")).to be < response.body.index("Q1")
  end

  it "counts enrolled students on the course list" do
    course.students << FactoryBot.create_list(:student, 3)
    get courses_path
    expect(response.body).to include("3 students")
  end

  it "explains an invalid identifier" do
    get course_question_polls_path(course, 0)
    expect(flash[:warning]).to eq("Invalid identifier")
  end

  it "confirms creating and deleting a question" do
    post course_questions_path(course), params: { question: { qname: "New", type: "NumericQuestion", answer: "5" } }
    expect(flash[:notice]).to eq("New created")
    created = course.questions.sole
    expect(created).to be_a(NumericQuestion).and have_attributes(answer: "5")

    delete course_question_path(course, created)
    expect(flash[:notice]).to eq("New destroyed")
    expect(course.questions.reload).to be_empty
  end

  it "deletes a question's polls and responses with it" do
    poll.new_response(user: FactoryBot.create(:student), response: "1").save!
    expect { delete course_question_path(course, question) }
      .to change(Poll, :count).to(0).and change(PollResponse, :count).to(0)
  end

  it "confirms starting, stopping, and deleting a poll" do
    post course_question_polls_path(course, question)
    expect(flash[:notice]).to eq("Poll started for Q1")
    started = question.polls.sole
    patch course_question_poll_path(course, question, started)
    expect(flash[:notice]).to eq("Poll stopped for Q1")
    delete course_question_poll_path(course, question, started)
    expect(flash[:notice]).to eq("Poll 1 for Q1 destroyed")
  end

  it "says so when a poll can't be started" do
    allow_any_instance_of(Poll).to receive(:save).and_return(false)
    post course_question_polls_path(course, question)
    expect(flash[:warning]).to eq("Failed to start poll for Q1")
  end

  it "only cold calls when asked to" do
    course.students << FactoryBot.create(:student)
    get course_question_poll_path(course, question, poll)
    expect(flash[:notice]).to be_nil
    expect(course.cold_calls.sole.count).to eq(0)
  end

  it "survives a cold call in a course with no students" do
    get course_question_poll_path(course, question, poll, coldcall: true)
    expect(response).to have_http_status(:success)
  end

  it "confirms a cold call edit, or explains why it failed" do
    course.students << FactoryBot.create(:student)
    cold_call = course.cold_calls.sole
    patch course_cold_call_path(course, cold_call), params: { cold_call: { count: 4 } }
    expect(flash[:notice]).to include("Cold call count updated")
    patch course_cold_call_path(course, cold_call), params: { cold_call: { count: -1 } }
    expect(flash[:alert]).to include("Error saving updated count")
    expect(cold_call.reload.count).to eq(4)
  end

  it "replaces just the edited cold call for a Turbo request" do
    course.students << FactoryBot.create(:student)
    cold_call = course.cold_calls.sole
    patch course_cold_call_path(course, cold_call), params: { cold_call: { count: 4 } }, as: :turbo_stream
    expect(response.media_type).to eq("text/vnd.turbo-stream.html")
    expect(response.body).to include(%(target="cold_call_#{cold_call.id}"))
  end

  it "emails the instructor the results when they click Notify" do
    p = poll
    p.new_response(user: FactoryBot.create(:student), response: "17").save!
    perform_enqueued_jobs { post poll_notify_path(p) }
    mail = ActionMailer::Base.deliveries.last
    expect(mail.to).to eq([admin.email])
    expect(mail.subject).to eq("Poll results: Q1")
    expect(mail.html_part.decoded).to include("17 -&gt; 1")
    expect(mail.text_part.decoded).to include("17: 1")
  end

  describe "attendance" do
    it "confirms opening, closing, and reopening the same day's record" do
      post open_attendance_path(course)
      expect(flash[:notice]).to eq("Opened attendance for today")
      post close_attendance_path(course)
      expect(flash[:notice]).to eq("Attendance closed for today")
      post open_attendance_path(course)
      expect(course.attendance.sole.active).to be true
    end

    it "reports each student's check-ins with row and column totals" do
      present, absent = FactoryBot.create_list(:student, 2)
      course.students << [present, absent]
      course.attendance.create!(active: false, created_at: Time.zone.local(2026, 9, 1, 12), users: [present])
      course.attendance.create!(active: false, created_at: Time.zone.local(2026, 9, 3, 12), users: [present, absent])
      get attendance_report_path(course)
      rows = Nokogiri::HTML(response.body).css("table tr").map { |r| r.css("td").map { |c| c.text.strip } }.reject(&:empty?)
      expect(rows).to eq([
        ["2026-09-01", "1", "0", "1 / 2"],
        ["2026-09-03", "1", "1", "2 / 2"],
        ["", "2 / 2", "1 / 2", ""]
      ])
    end
  end

  it "shows unanswered polls and polls without an answer distinctly in the question report" do
    student = FactoryBot.create(:student)
    course.students << student
    poll(round: 1)
    poll(round: 2).new_response(user: student, response: "1").save!
    get question_report_path(course)
    marks = Nokogiri::HTML(response.body).css("table tr").drop(1).map { |r| r.css("td").last.text.strip }
    expect(marks).to eq(["-", "!"])
  end

  describe "/x" do
    def magic(**params)
      get "/x", params: { c: course.name, q: "Magic", **params }
    end

    it "starts round 1 and closes the course's other open poll" do
      open_poll = poll
      magic(t: "n", a: "2")
      expect(flash[:notice]).to eq("Started new poll")
      expect(open_poll.reload.isopen).to be false
      expect(course.active_poll).to have_attributes(round: 1, question: have_attributes(qname: "Magic", answer: "2"))
    end

    it "explains each kind of failure and creates nothing" do
      course
      expect {
        magic(c: "NOPE")
        expect(flash[:notice]).to eq("Course NOPE doesn't exist")
        magic(t: "z")
        expect(flash[:notice]).to eq("Question type z doesn't exist")
        magic(q: nil)
        expect(flash[:notice]).to eq("No question text given!")
        magic(n: 1)
        expect(flash[:alert]).to eq("Failed to save question Magic")
        FactoryBot.create(:course, name: "Other")
        magic(c: "Other")
        expect(flash[:notice]).to eq("You're not an instructor of Other")
      }.not_to change(Question, :count)
    end

    it "says so when the poll can't be saved" do
      allow_any_instance_of(Poll).to receive(:save).and_return(false)
      magic(t: "n")
      expect(flash[:alert]).to eq("Failed to save poll for question Magic")
    end
  end
end
