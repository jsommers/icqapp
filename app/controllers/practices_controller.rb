class PracticesController < ApplicationController
  before_action :verify_course_enrollment
  before_action :redirect_if_student, only: [:new, :create]

  # One practice question at a time, in an order fixed by a seed so that "Next
  # question" goes through the whole topic. Attempts are graded but never saved.
  def show
    all_tags = @course.questions.practicable.pluck(:id, :tags)
    @tag_counts = all_tags.flat_map(&:last).tally.sort.to_h
    @total = all_tags.length
    @topic = params[:topic].to_s
    @topic = "" unless @tag_counts.key?(@topic)
    @seed = params[:seed].to_i
    @seed = rand(1..1_000_000) unless @seed.positive?

    ids = all_tags.select { |_, tags| @topic.empty? || tags.include?(@topic) }.map(&:first)
    ids = ids.sort.shuffle(random: Random.new(@seed))
    @count = ids.length
    @position = ids.index(params[:question].to_i) || 0
    return if ids.empty?

    @question = @course.questions.find(ids[@position])
    @next_id = ids[@position + 1]
    grade(params[:response].to_s) if params[:question].to_i == @question.id
  end

  # Instructors' page for uploading questions and seeing what's in the bank.
  def new
    @questions = @course.questions.practice.order(:id).includes(:polls)
  end

  def create
    file = params[:file]
    raise PracticeImport::InvalidFile, "Choose a file to upload" unless file.respond_to?(:read)

    @import = PracticeImport.new(@course, file.read).run
    new
    render :new
  rescue PracticeImport::InvalidFile => e
    flash[:warning] = "Nothing was uploaded: #{e.message}"
    redirect_to new_course_practice_path(@course)
  end

  private

  def grade(response)
    return if response.blank?

    @attempt = @question.new_poll.new_response(response: response)
    @correct = @question.correct?(response)
  end
end
