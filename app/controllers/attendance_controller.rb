class AttendanceController < ApplicationController
  before_action :verify_course_enrollment

  def create
    if @course.attendance_active?
      attendance = @course.attendance_today
      attendance.users << current_user unless attendance.checked_in?(current_user)
    else
      flash[:alert] = "Attendance check-in is not open"
    end
    redirect_to course_path(@course)
  end
end
