class Admin::DashboardController < Admin::BaseController
  def show
    @batch = Admin::Board.current_batch
    @dates = @batch ? @batch.fulfillment_dates.to_a : []
    @to_verify = Payment.awaiting_verification.count
    @owed = Order.where.not(status: %w[cancelled refunded]).sum("total_amount - amount_paid")
    @refunds_owed = Order.where(status: "cancelled").where("amount_paid > amount_refunded").count
    @todays_pickups = Order.joins(:fulfillment_date).where(fulfillment_dates: { fulfill_date: Date.current })
                           .where(status: %w[paid confirmed in_production ready]).order(:order_number)
  end
end
