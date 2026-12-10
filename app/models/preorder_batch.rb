class PreorderBatch < ApplicationRecord
  enum :status, %w[draft scheduled open closed in_production fulfilling archived cancelled].index_with(&:itself)
  has_many :fulfillment_dates, -> { order(:fulfill_date) }, foreign_key: :batch_id, dependent: :destroy, inverse_of: :batch
  has_many :batch_products, foreign_key: :batch_id, dependent: :destroy, inverse_of: :batch
  has_many :orders, foreign_key: :batch_id, inverse_of: :batch

  scope :live, -> { where(deleted_at: nil) }

  # shortcut: one open batch; if the owner runs overlapping batches, group the menu by batch.
  def self.current_open = live.open.order(:opens_at).first
  def self.upcoming = live.scheduled.order(:opens_at)
end
