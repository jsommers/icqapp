require 'rails_helper'

RSpec.describe "Live stream isolation", type: :request do
  include Devise::Test::IntegrationHelpers
  include ActionCable::TestHelper
  include ActiveJob::TestHelper

  def stream_name(*streamables)
    Turbo::StreamsChannel.verified_stream_name(Turbo::StreamsChannel.signed_stream_name(streamables))
  end

  def subscribed_streams
    Nokogiri::HTML(response.body).css("turbo-cable-stream-source").map do |element|
      Turbo::StreamsChannel.verified_stream_name(element["signed-stream-name"])
    end
  end

  it "subscribes students and broadcasts questions and attendance only to their course" do
    course = FactoryBot.create(:course)
    other_course = FactoryBot.create(:course)
    student = FactoryBot.create(:student)
    course.students << student
    sign_in student
    get course_path(course)
    expect(subscribed_streams).to contain_exactly(stream_name(course, :attendance), stream_name(course, :active_question))

    question = FactoryBot.create(:numeric_question, course: course, qname: "Private question")
    messages = capture_broadcasts(stream_name(course, :active_question)) do
      other_messages = capture_broadcasts(stream_name(other_course, :active_question)) do
        question.new_poll(isopen: true, round: 1).save!
      end
      expect(other_messages).to be_empty
    end
    expect(messages.join).to include("Private question")

    messages = capture_broadcasts(stream_name(course, :attendance)) do
      other_messages = capture_broadcasts(stream_name(other_course, :attendance)) do
        perform_enqueued_jobs { course.open_attendance }
      end
      expect(other_messages).to be_empty
    end
    expect(messages.join).to include("attendance_reload_trigger")
  end

  it "subscribes instructors and broadcasts response counts only to the relevant poll" do
    course = FactoryBot.create(:course)
    instructor = FactoryBot.create(:admin)
    student = FactoryBot.create(:student)
    course.instructors << instructor
    course.students << student
    question = FactoryBot.create(:numeric_question, course: course)
    poll = question.new_poll(isopen: true, round: 1).tap(&:save!)
    other_poll = question.new_poll(isopen: false, round: 2).tap(&:save!)
    sign_in instructor
    get course_question_poll_path(course, question, poll)
    expect(subscribed_streams).to contain_exactly(stream_name(poll, :responses))

    messages = capture_broadcasts(stream_name(poll, :responses)) do
      other_messages = capture_broadcasts(stream_name(other_poll, :responses)) do
        perform_enqueued_jobs { poll.new_response(user: student, response: "1").save! }
      end
      expect(other_messages).to be_empty
    end
    expect(messages.join).to include("poll_response_count")
  end
end
