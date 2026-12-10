# Read queries for the admin dashboard and the production and packing lists.
module Admin::Board
  def self.current_batch
    PreorderBatch.current_open ||
      PreorderBatch.live.where(status: %w[closed in_production fulfilling]).order(opens_at: :desc).first
  end

  def self.next_pickup_date
    FulfillmentDate.joins(:batch).merge(PreorderBatch.live).where(fulfill_date: Date.current..)
                   .minimum(:fulfill_date) || Date.current
  end

  def self.production_rows(batch, date = nil)
    conn = ActiveRecord::Base.connection
    rows = if date
      conn.select_all("SELECT * FROM v_production_list WHERE batch_id = $1 AND fulfill_date = $2 ORDER BY fulfill_date, product_name",
                      "Production list", [ batch.id, date ])
    else
      conn.select_all("SELECT * FROM v_production_list WHERE batch_id = $1 ORDER BY fulfill_date, product_name",
                      "Production list", [ batch.id ])
    end
    rows.to_a
  end

  def self.packing_rows(date)
    ActiveRecord::Base.connection.select_all(
      "SELECT * FROM v_packing_list WHERE fulfill_date = $1 ORDER BY order_number", "Packing list", [ date ]
    ).to_a
  end
end
