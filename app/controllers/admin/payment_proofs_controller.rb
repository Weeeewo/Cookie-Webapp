class Admin::PaymentProofsController < Admin::BaseController
  before_action { @proof = PaymentProof.find(params[:id]) }

  def approve
    @proof.approve!(current_admin)
    redirect_to admin_order_path(order), notice: "Pembayaran disetujui."
  rescue PaymentProof::LateAndFull => e
    redirect_to admin_order_path(order), alert: "#{e.message}. Pembayaran sudah dicatat."
  end

  def reject
    @proof.reject!(current_admin, reason: params[:reason])
    redirect_to admin_order_path(order), notice: "Bukti transfer ditolak. Pelanggan diminta mengunggah ulang."
  rescue ActiveRecord::RecordInvalid
    redirect_to admin_order_path(order), alert: "Isi alasan penolakan."
  end

  # Receipts stay behind admin login; no public blob URL is ever handed out.
  def file
    blob = @proof.file.blob
    send_data blob.download, type: blob.content_type, filename: blob.filename.to_s, disposition: "inline"
  end

  private
    def order = @proof.payment.order
end
