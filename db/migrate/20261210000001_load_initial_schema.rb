# Loads the schema designed in docs/database (tables, PG enums, quota functions, views).
class LoadInitialSchema < ActiveRecord::Migration[8.1]
  def up
    execute File.read(Rails.root.join("db/sql/initial_schema.sql"))
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
