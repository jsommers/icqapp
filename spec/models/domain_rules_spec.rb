require 'rails_helper'

RSpec.describe "Domain rules", type: :model do
  include ActionCable::TestHelper
  include ActiveJob::TestHelper

  let(:course) { FactoryBot.create(:course) }

  describe Course do
    it "requires a name and a well-formed meeting time" do
      expect(FactoryBot.build(:course)).to be_valid
      expect(FactoryBot.build(:course, name: "")).not_to be_valid
      [nil, "", "TR", "8:30-9:55", "Sat 8:30-9:55"].each do |daytime|
        expect(FactoryBot.build(:course, daytime: daytime)).not_to be_valid
      end
    end

    it "is meeting through its last minute, and never with an unreadable time" do
      travel_to(Time.new(2026, 9, 1, 9, 55)) { expect(course.now?).to be true }
      travel_to(Time.new(2026, 9, 1, 9, 56)) { expect(course.now?).to be false }
      expect(Course.new(daytime: "whenever").now?).to be false
    end

    it "keeps students and instructors apart" do
      student, admin = FactoryBot.create(:student), FactoryBot.create(:admin)
      student.courses << course
      admin.courses << course
      expect(course.students).to eq([student])
      expect(course.instructors).to eq([admin])
    end

    it "drops only the removed student's cold call record" do
      a, b = FactoryBot.create_list(:student, 2)
      course.students << [a, b]
      course.students.delete(a)
      expect(course.cold_calls.map(&:user)).to eq([b])
    end

    it "can remove a student whose cold call record is already gone" do
      student = FactoryBot.create(:student)
      course.students << student
      ColdCall.delete_all
      expect { course.students.delete(student) }.not_to raise_error
    end

    it "opens attendance as active, reuses the day's record, and ignores closing when never opened" do
      expect { course.close_attendance }.not_to change(Attendance, :count)
      course.open_attendance
      expect(course.attendance_active?).to be true
      expect { course.open_attendance }.not_to change(Attendance, :count)
    end
  end

  describe User do
    it "separates students from instructors, each ordered by email" do
      b = FactoryBot.create(:student, email: "b@x.edu")
      a = FactoryBot.create(:student, email: "a@x.edu")
      admin = FactoryBot.create(:admin)
      expect(User.students).to eq([a, b])
      expect(User.instructors).to eq([admin])
    end
  end

  describe ColdCall do
    it "picks nobody from an empty course" do
      expect(ColdCall.random_student(course)).to be_nil
    end
  end

  describe "validity of parents" do
    let(:question) { FactoryBot.create(:numeric_question, course: course) }

    it "carries through to questions, polls, and responses" do
      poll = question.new_poll(round: 1)
      response = poll.new_response(user: FactoryBot.create(:student), response: "1")
      expect([question, poll, response]).to all(be_valid)

      response.user.email = ""
      expect(response).not_to be_valid
      question.qname = ""
      expect(poll).not_to be_valid
      question.qname = "ok"
      course.name = ""
      expect(question).not_to be_valid
    end
  end

  describe Poll do
    it "clears the question from students' screens when it closes" do
      poll = FactoryBot.create(:numeric_question, course: course).new_poll(isopen: true, round: 1).tap(&:save!)
      stream = Turbo::StreamsChannel.verified_stream_name(Turbo::StreamsChannel.signed_stream_name([course, :active_question]))
      messages = capture_broadcasts(stream) { perform_enqueued_jobs { poll.update!(isopen: false) } }
      expect(messages.join).to include("No Active Poll")
      expect(messages.join).not_to include("Live Question")
    end
  end
end
