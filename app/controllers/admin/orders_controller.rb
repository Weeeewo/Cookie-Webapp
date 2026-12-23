class Admin::OrdersController < Admin::BaseController
  PER_PAGE = 50

  def index
    @page = params[:page].to_i.clamp(1, 10_000)
    @orders = filtered_orders.includes(:fulfillment_date).order(created_at: :desc)
                             .limit(PER_PAGE + 1).offset((@page - 1) * PER_PAGE).to_a
    @more = @orders.size > PER_PAGE
    @orders = @orders.first(PER_PAGE)
    @batches = PreorderBatch.live.order(opens_at: :desc).limit(20)
  end

  def show
    @order = Order.includes(:order_items, :status_history, :refunds, payments: :payment_proofs).find(params[:id])
  end

  def update
    order = Order.find(params[:id])
    order.update!(admin_note: params.dig(:order, :admin_note).to_s.strip.presence)
    redirect_to admin_order_path(order), notice: "Catatan disimpan."
  end

  private
    def filtered_orders
      scope = Order.all
      scope = scope.where(batch_id: params[:batch_id]) if params[:batch_id].present?
      scope = scope.where(fulfillment_date_id: params[:fulfillment_date_id]) if params[:fulfillment_date_id].present?
      scope = scope.where(status: params[:status]) if Order.statuses.key?(params[:status])
      case params[:filter]
      when "to_verify" then scope = scope.where(id: Payment.awaiting_verification.select(:order_id))
      when "unpaid" then scope = scope.where("total_amount > amount_paid").where.not(status: %w[cancelled refunded])
      end
      search(scope, params[:q].to_s.strip)
    end

    def search(scope, q)
      return scope if q.empty?
      like = "%#{Order.sanitize_sql_like(q)}%"
      phone = PhoneNumber.normalize(q)
      scope.where("order_number LIKE :like ESCAPE '\\' OR customer_name LIKE :like ESCAPE '\\' OR customer_phone LIKE :like ESCAPE '\\' OR customer_phone = :phone",
                  like: like, phone: phone)
    end
end
