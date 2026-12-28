class QuestionsController < ApplicationController
  before_action :verify_course_enrollment
  before_action :redirect_if_student, only: [:new, :create, :destroy]

  def index
    if current_user.student?
      reviews = QuestionReview.for(@course, current_user)
      @any_reviews = reviews.any?
      @filters = %i[q type status].index_with { |key| params[key].to_s }
      @reviews_by_date = reviews.select { |r| r.matches?(**@filters) }.group_by(&:last_polled_on)
      render 'student_index' and return
    end
    @questions = @course.questions.in_class.order(:type)
  end

  # Practice a past question. Attempts are graded but never saved.
  def show
    if current_user.instructor?
      redirect_to course_question_polls_path(@course, params[:id]) and return
    end

    @question = @course.questions.reviewable.find(params[:id])
    response = params[:response].to_s
    if response.present?
      @attempt = @question.new_poll.new_response(response: response)
      @correct = @question.correct?(response)
    end
  end

  def new
    @question = Question.new
  end

  def create
    @question = @course.questions.create(create_update_params)
    if @question.persisted?
      flash[:notice] = "#{@question.qname} created"
      redirect_to course_questions_path(@course)
    else
      msg = @question.errors.full_messages.join('; ')
      @question = Question.new
      flash[:warning] = "No question created: #{msg}"
      redirect_to new_course_question_path(@course) and return
    end
  end

  def destroy
    q = @course.questions.find(params[:id])
    q.destroy
    flash[:notice] = "#{q.qname} destroyed"
    redirect_to course_questions_path(@course)
  end

private

  def create_update_params
    params.require(:question).permit(:qname, :type, :content, :answer)
  end
end
