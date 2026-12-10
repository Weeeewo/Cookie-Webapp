class Admin::ProductionListsController < Admin::BaseController
  def show
    @batches = PreorderBatch.live.where.not(status: %w[draft cancelled]).order(opens_at: :desc).limit(20)
    @batch = params[:batch_id].present? ? PreorderBatch.find(params[:batch_id]) : Admin::Board.current_batch
    @date = params[:date].presence&.to_date
    @rows = @batch ? Admin::Board.production_rows(@batch, @date) : []
  end
end
