class Admin::BatchesController < Admin::BaseController
  EVENTS = %w[publish open_now close start_production start_fulfilling archive cancel_batch].freeze

  before_action :require_owner!
  before_action :set_batch, only: [ :show, :update, :lifecycle ]

  def index
    @batches = PreorderBatch.live.order(opens_at: :desc)
  end

  def new
    @batch = PreorderBatch.new(opens_at: 1.day.from_now.beginning_of_hour, closes_at: 4.days.from_now.beginning_of_hour)
  end

  def create
    @batch = PreorderBatch.new(batch_params.merge(status: "draft", created_by: current_admin.id))
    if @batch.save
      redirect_to admin_batch_path(@batch), notice: "Batch dibuat. Tambahkan tanggal dan menu, lalu publikasikan."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def show
    @products = Product.active.where(deleted_at: nil).order(:name)
  end

  def update
    if @batch.update(batch_params)
      redirect_to admin_batch_path(@batch), notice: "Batch disimpan."
    else
      @products = Product.active.order(:name)
      render :show, status: :unprocessable_entity
    end
  end

  def lifecycle
    event = params[:event].to_s
    return redirect_to(admin_batch_path(@batch), alert: "Aksi tidak dikenal.") unless EVENTS.include?(event)

    %w[start_production cancel_batch].include?(event) ? @batch.public_send("#{event}!", current_admin) : @batch.public_send("#{event}!")
    redirect_to admin_batch_path(@batch), notice: "Status batch: #{t("batch_status.#{@batch.status}")}."
  rescue PreorderBatch::NotReady => e
    redirect_to admin_batch_path(@batch), alert: e.message
  end

  private
    def set_batch = @batch = PreorderBatch.find(params[:id])
    def batch_params = params.expect(preorder_batch: [ :name, :description, :opens_at, :closes_at ])
end
