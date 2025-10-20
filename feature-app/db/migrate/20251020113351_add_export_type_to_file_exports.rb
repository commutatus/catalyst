class AddExportTypeToFileExports < ActiveRecord::Migration[8.0]
  def change
    add_column :file_exports, :export_type, :integer
  end
end
