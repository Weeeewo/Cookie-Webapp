class Admin::FulfillmentDatesController < Admin::BaseController
  before_action :require_owner!
  before_action { @batch = PreorderBatch.find(params[:batch_id]) }

  def create
    save_and_redirect(@batch.fulfillment_dates.new(date_params))
  end

  def update
    date = @batch.fulfillment_dates.find(params[:id])
    date.assign_attributes(date_params)
    save_and_redirect(date)
  end

  def destroy
    date = @batch.fulfillment_dates.find(params[:id])
    if date.destroy
      redirect_to admin_batch_path(@batch), notice: "Tanggal dihapus.", status: :see_other
    else
      redirect_to admin_batch_path(@batch), alert: "Tanggal ini sudah punya pesanan. Nonaktifkan saja."
    end
  end

  private
    def date_params = params.expect(fulfillment_date: [ :fulfill_date, :capacity_units, :order_cutoff_at, :pickup_note, :is_active ])

    def save_and_redirect(date)
      if save_checked(date)
        redirect_to admin_batch_path(@batch), notice: "Tanggal disimpan."
      else
        redirect_to admin_batch_path(@batch), alert: date.errors.full_messages.to_sentence
      end
    end

    # The model check reads counters loaded a moment ago; the DB CHECK catches an order placed since.
    def save_checked(date)
      date.save
    rescue ActiveRecord::CheckViolation
      date.errors.add(:capacity_units, "kurang dari yang sudah terjual/ditahan. Muat ulang halaman.")
      false
    end
end
