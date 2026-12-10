class Admin::RefundsController < Admin::BaseController
  before_action :require_owner!

  def create
    order = Order.find(params[:order_id])
    attrs = params.expect(refund: [ :amount, :method, :reason, :reference ])
    Refund.record!(order: order, amount: attrs[:amount], method: attrs[:method], reason: attrs[:reason],
                   reference: attrs[:reference], admin: current_admin)
    redirect_to admin_order_path(order), notice: "Refund dicatat."
  rescue Refund::TooLarge, ActiveRecord::RecordInvalid => e
    redirect_to admin_order_path(order), alert: e.message
  end
end
