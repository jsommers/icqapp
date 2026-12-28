require 'rails_helper'

RSpec.describe "Reviewing questions", type: :model do
  let(:course) { FactoryBot.create(:course) }
  let(:student) { FactoryBot.create(:student).tap { |s| course.students << s } }

  def question(name, answer: "42", **attrs)
    FactoryBot.create(:numeric_question, course: course, qname: name, answer: answer, **attrs)
  end

  def poll(question, round: 1, open: false, at: Time.current)
    question.new_poll(isopen: open, round: round, created_at: at).tap(&:save!)
  end

  def respond(poll, response, user: student)
    poll.new_response(user: user, response: response).save!
  end

  describe "Question.reviewable" do
    it "includes only questions that were polled and have no open poll" do
      question("never polled")
      poll(question("live"), open: true)
      closed = question("closed")
      poll(closed)
      reopened = question("reopened")
      poll(reopened)
      poll(reopened, round: 2, open: true)

      expect(Question.reviewable).to eq([closed])
    end

    it "lists a question polled several times once" do
      q = question("twice")
      poll(q)
      poll(q, round: 2)
      expect(Question.reviewable.to_a).to eq([q])
    end
  end

  describe QuestionReview do
    def review(q, user: student)
      QuestionReview.for(course, user).find { |r| r.question == q }
    end

    it "covers only the course's reviewable questions" do
      q = question("mine")
      poll(q)
      question("unpolled")
      other = FactoryBot.create(:numeric_question, course: FactoryBot.create(:course, name: "Other"))
      poll(other)
      expect(QuestionReview.for(course, student).map(&:question)).to eq([q])
    end

    it "orders by most recent poll, newest first" do
      old, recent, repolled = %w[old recent repolled].map { |n| question(n) }
      poll(old, at: 5.days.ago)
      poll(recent, at: 2.days.ago)
      poll(repolled, at: 9.days.ago)
      poll(repolled, round: 2, at: 1.day.ago)
      expect(QuestionReview.for(course, student).map(&:question)).to eq([repolled, recent, old])
      expect(review(repolled).last_polled_on).to eq(1.day.ago.localtime.to_date)
    end

    it "takes its status from the latest round the student answered" do
      q = question("rounds")
      first, second = poll(q), poll(q, round: 2)
      poll(q, round: 3)
      # saved out of order, so this can't pass by insertion order
      respond(second, "42")
      respond(first, "7")
      expect(review(q).status).to eq(:correct)
      expect(review(q).responses_by_round.map { |round, r| [round, r.response] }).to eq([[1, 7.0], [2, 42.0]])
    end

    it "reports missed, unanswered, and ungraded" do
      missed, unanswered, ungraded = question("m"), question("u"), question("n", answer: nil)
      respond(poll(missed), "7")
      poll(unanswered)
      respond(poll(ungraded), "7")
      expect(review(missed).status).to eq(:missed)
      expect(review(unanswered).status).to eq(:unanswered)
      expect(review(ungraded).status).to eq(:ungraded)
    end

    it "ignores other students' responses" do
      q = question("private")
      respond(poll(q), "42", user: FactoryBot.create(:student))
      expect(review(q).status).to eq(:unanswered)
      expect(review(q).responses_by_round).to be_empty
    end

    it "does not run more queries as questions are added" do
      count = lambda do
        n = 0
        sub = ActiveSupport::Notifications.subscribe("sql.active_record") { |*, p| n += 1 unless p[:name] == "SCHEMA" }
        QuestionReview.for(course, student).each { |r| r.status; r.question.content.to_plain_text }
        ActiveSupport::Notifications.unsubscribe(sub)
        n
      end
      respond(poll(question("q0")), "42")
      count.call
      before = count.call
      4.times { |i| respond(poll(question("q#{i + 1}")), "42") }
      expect(count.call).to eq(before)
    end

    describe "#matches?" do
      let(:q) { question("Packet Delay", content: "Assume ten hops").tap { |x| respond(poll(x), "7") } }

      it "matches everything when filters are blank" do
        expect(review(q).matches?(q: " ", type: "", status: nil)).to be true
      end

      it "searches name and content, ignoring case" do
        expect(review(q).matches?(q: "packet")).to be true
        expect(review(q).matches?(q: "TEN HOPS")).to be true
        expect(review(q).matches?(q: "routing")).to be false
      end

      it "filters by type and status together" do
        expect(review(q).matches?(type: "NumericQuestion", status: "missed")).to be true
        expect(review(q).matches?(type: "NumericQuestion", status: "correct")).to be false
        expect(review(q).matches?(type: "MultiChoiceQuestion", status: "missed")).to be false
      end
    end
  end
end
