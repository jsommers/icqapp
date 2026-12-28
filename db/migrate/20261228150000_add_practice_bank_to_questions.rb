class AddPracticeBankToQuestions < ActiveRecord::Migration[8.1]
  def change
    add_column :questions, :practice, :boolean, default: false, null: false
    add_column :questions, :bank_key, :string
    add_column :questions, :tags, :text
    add_column :questions, :explanation, :text
    add_index :questions, [:course_id, :bank_key], unique: true
  end
end
