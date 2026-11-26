class AddQuestionTypeAndRatingScaleToJobQuestions < ActiveRecord::Migration[8.0]
  def change
    unless column_exists?(:job_questions, :question_type)
      add_column :job_questions, :question_type, :string, default: "text", null: false
    end
    unless column_exists?(:job_questions, :rating_scale)
      add_column :job_questions, :rating_scale, :integer
    end
  end
end
