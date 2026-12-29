class AddVersionsToQuestions < ActiveRecord::Migration[8.1]
  def change
    add_column :questions, :versions, :text
  end
end
