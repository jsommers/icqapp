class PracticesController < ApplicationController
  before_action :verify_course_enrollment
  before_action :redirect_if_student, only: [:index, :new, :create, :destroy]

  # One practice question at a time, in an order fixed by a seed so that "Next
  # question" goes through the whole topic. Attempts are graded but never saved.
  def show
    all_tags = @course.questions.practicable.pluck(:id, :tags)
    @tag_counts = count_tags(all_tags.map(&:last))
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
    asked = params[:question].to_i == @question.id
    asked = choose_version(asked) if @question.versions.any?
    @shown = @question.version(@version)
    grade(params[:response].to_s) if asked
  end

  # Instructors' page for uploading questions and seeing what's in the bank.
  def index
    questions = @course.questions.practice.order(:id).includes(:polls).to_a
    @total = questions.length
    @tag_counts = count_tags(questions.map(&:tags))
    @tag = params[:tag].to_s
    @tag = "" unless @tag_counts.key?(@tag)
    @questions = questions.select { |q| @tag.empty? || q.tags.include?(@tag) }
  end

  def new
    redirect_to course_practice_bank_path(@course, tag: params[:tag].presence)
  end

  def create
    file = params[:file]
    raise PracticeImport::InvalidFile, "Choose a file to upload" unless file.respond_to?(:read)

    @import = PracticeImport.new(@course, file.read).run
    index
    render :index
  rescue PracticeImport::InvalidFile => e
    flash[:warning] = "Nothing was uploaded: #{e.message}"
    redirect_to course_practice_bank_path(@course)
  end

  # Deletes the selected questions of the bank.
  def destroy
    ids = params.permit(ids: [])[:ids] || []
    deleted = Question.transaction { @course.questions.practice.where(id: ids).destroy_all }
    flash[:notice] = "#{helpers.pluralize(deleted.length, 'question')} deleted"
    redirect_to course_practice_bank_path(@course, tag: params[:tag].presence), status: :see_other
  end

  private

  def count_tags(tag_lists)
    tag_lists.flatten.tally.sort.to_h
  end

  # Sets @version to the one asked for, or else a random one, and @other_version
  # to a different one (nil if there's only one). Returns whether the version
  # asked for is the one shown: otherwise a response is to different numbers.
  def choose_version(asked)
    all = @question.versions.each_index.to_a
    requested = Integer(params[:version], exception: false) if asked
    @version = all.include?(requested) ? requested : all.sample
    @other_version = (all - [@version]).sample
    @version == requested
  end

  def grade(response)
    return if response.blank?

    @attempt = @shown.new_poll.new_response(response: response)
    @correct = @shown.correct?(response)
  end
end
