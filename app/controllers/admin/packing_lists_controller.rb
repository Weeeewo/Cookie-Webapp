class Admin::PackingListsController < Admin::BaseController
  TARGETS = { "ready" => "Siap diambil", "completed" => "Sudah diambil" }.freeze

  def show
    @date = params[:date].presence&.to_date || Admin::Board.next_pickup_date
    @orders = Admin::Board.packing_orders(@date)
  end

  def update
    to = params[:to].to_s
    return redirect_back(fallback_location: admin_packing_list_path, alert: "Aksi tidak dikenal.") unless TARGETS.key?(to)

    moved, skipped = 0, []
    Order.where(id: Array(params[:order_ids])).order(:order_number).each do |order|
      order.transition_to!(to, actor: "admin", admin: current_admin)
      moved += 1
    rescue Order::InvalidTransition
      skipped << order.order_number
    end
    notice = "#{moved} pesanan dipindah ke #{TARGETS[to]}."
    notice += " #{skipped.size} dilewati: #{skipped.join(", ")}." if skipped.any?
    redirect_to admin_packing_list_path(date: params[:date]), notice: notice
  end
end
