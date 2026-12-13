class PollsController < ApplicationController
  before_action :verify_course_enrollment, except: :notify
  before_action :redirect_if_student
  before_action :set_question, only: [:index, :show, :create, :update, :destroy]
  before_action :set_poll, only: [:show, :update, :destroy]

  def index
    @polls = @question.polls
  end

  def show
    @poll_response_count = @poll.poll_responses.count
    if params[:coldcall]
      @lucky = ColdCall.random_student(@course)
      flash[:notice] = "Random student: #{@lucky&.email}"
    end
    @responses_json = @poll.responses.to_json
  end

  def notify
    @poll = Poll.joins(:question)
                .where(questions: { course_id: current_user.courses.select(:id) })
                .find(params[:id])
    @question = @poll.question
    @course = @question.course
    PollNotifyMailer.with(user: current_user, poll: @poll).notify_email.deliver_later
    redirect_to course_question_poll_path(@course, @question, @poll)
  end

  def create
    Poll.closeall(@course)
    num = @question.polls.maximum(:round).to_i
    @poll = @question.new_poll
    @poll.isopen = true
    @poll.round = num + 1
    if @poll.save
      flash[:notice] = "Poll started for #{@question.qname}"
      redirect_to course_question_poll_path(@course, @question, @poll)
    else
      flash[:warning] = "Failed to start poll for #{@question.qname}"
      redirect_to course_questions_path(@course)
    end
  end

  def update
    @poll.update(isopen: false)
    flash[:notice] = "Poll stopped for #{@question.qname}"
    redirect_to course_question_poll_path(@course, @question, @poll)
  end

  def destroy
    @poll.destroy
    flash[:notice] = "Poll #{@poll.round} for #{@question.qname} destroyed"
    redirect_to course_question_polls_path(@course, @question)
  end

  private

  def set_question
    @question = @course.questions.find(params[:question_id])
  end

  def set_poll
    @poll = @question.polls.find(params[:id])
  end
end
