class ImproveFileImport < ActiveRecord::Migration[8.1]
  def change
    add_column :ct_file_imports, :associated_model_id, :bigint unless column_exists?(:ct_file_imports, :associated_model_id)
    add_column :ct_file_imports, :action_name, :string unless column_exists?(:ct_file_imports, :action_name)
    add_column :ct_file_imports, :importer_class_name, :string unless column_exists?(:ct_file_imports, :importer_class_name)
    add_column :ct_file_imports, :import_type, :integer unless column_exists?(:ct_file_imports, :import_type)
  end
end
