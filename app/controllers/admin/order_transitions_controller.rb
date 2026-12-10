class Admin::OrderTransitionsController < Admin::BaseController
  def create
    order = Order.find(params[:order_id])
    if params[:to] == "cancelled"
      order.cancel!(reason: params[:reason].to_s.strip, actor: "admin", admin: current_admin)
    else
      order.transition_to!(params[:to].to_s, actor: "admin", admin: current_admin)
    end
    redirect_to admin_order_path(order), notice: "Status: #{t("order_status.#{order.status}")}."
  rescue Order::InvalidTransition => e
    redirect_to admin_order_path(order), alert: e.message
  end
end
