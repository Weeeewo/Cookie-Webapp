class PreorderBatch < ApplicationRecord
  class NotReady < StandardError; end

  include Sluggable

  enum :status, %w[draft scheduled open closed in_production fulfilling archived cancelled].index_with(&:itself)
  has_many :fulfillment_dates, -> { order(:fulfill_date) }, foreign_key: :batch_id, dependent: :destroy, inverse_of: :batch
  has_many :batch_products, foreign_key: :batch_id, dependent: :destroy, inverse_of: :batch
  has_many :orders, foreign_key: :batch_id, inverse_of: :batch

  validates :name, presence: true, length: { maximum: 120 }
  validates :opens_at, :closes_at, presence: true
  validate { errors.add(:closes_at, "harus setelah waktu buka.") if opens_at && closes_at && closes_at <= opens_at }

  scope :live, -> { where(deleted_at: nil) }

  # shortcut: one open batch; if the owner runs overlapping batches, group the menu by batch.
  def self.current_open = live.open.order(:opens_at).first
  def self.upcoming = live.scheduled.order(:opens_at)

  def publish!
    require_status!(:draft)
    problems = []
    problems << "Tambahkan minimal satu tanggal pengambilan aktif." unless fulfillment_dates.where(is_active: true).exists?
    problems << "Tambahkan minimal satu item yang tersedia." unless batch_products.where(is_available: true).exists?
    problems << "Isi lokasi pengambilan di Pengaturan." if Setting.get("pickup_location").blank?
    raise NotReady, problems.join(" ") if problems.any?
    update!(status: "scheduled")
  end

  def open_now!(now: Time.current)
    require_status!(:scheduled, :closed)
    raise NotReady, "Batch lain masih dibuka. Tutup dulu batch itu." if PreorderBatch.live.open.where.not(id: id).exists?
    raise NotReady, "Waktu tutup sudah lewat. Ubah waktu tutup dulu." if closes_at <= now
    update!(status: "open", opens_at: [ opens_at, now ].min)
  end

  def close!(now: Time.current)
    require_status!(:open)
    update!(status: "closed", closes_at: [ closes_at, now ].min)
  end

  def start_production!(admin)
    require_status!(:closed)
    transaction do
      update!(status: "in_production")
      orders.confirmed.each { _1.transition_to!(:in_production, actor: "admin", admin: admin) }
    end
  end

  def start_fulfilling!
    require_status!(:in_production)
    update!(status: "fulfilling")
  end

  def archive!
    require_status!(:closed, :in_production, :fulfilling)
    raise NotReady, "Masih ada pesanan yang belum selesai, dibatalkan atau direfund." if orders.where.not(status: %w[completed cancelled refunded]).exists?
    update!(status: "archived")
  end

  # Cancels every open order; paid ones then show "Refund owed" on their order page.
  def cancel_batch!(admin)
    require_status!(:draft, :scheduled, :open, :closed, :in_production, :fulfilling)
    transaction do
      orders.where.not(status: %w[completed cancelled refunded]).each do |order|
        order.cancel!(reason: "Batch dibatalkan", actor: "admin", admin: admin)
      end
      update!(status: "cancelled")
    end
  end

  private
    def require_status!(*allowed)
      return if allowed.map(&:to_s).include?(status)
      raise NotReady, "Tidak bisa dilakukan saat batch berstatus #{I18n.t("batch_status.#{status}")}."
    end
end
