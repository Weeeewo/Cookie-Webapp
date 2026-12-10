# Outbox for customer and owner emails (WhatsApp is P1). One row per event; the unique
# dedupe_key means a retried action never sends the same email twice.
class Notification < ApplicationRecord
  TEMPLATES = %w[order_placed payment_received proof_rejected order_cancelled order_ready order_refunded proof_uploaded_owner].freeze

  enum :status, %w[queued sent delivered failed skipped].index_with(&:itself)
  belongs_to :order, optional: true
  belongs_to :customer, optional: true

  after_create_commit -> { NotificationJob.perform_later(self) }, if: :queued?

  # `ref` separates events that can repeat for one order, such as a second rejected receipt.
  def self.enqueue(order, template, ref: nil)
    template = template.to_s
    raise ArgumentError, "unknown template #{template}" unless TEMPLATES.include?(template)

    recipient = owner_template?(template) ? AdminUser.where(role: "owner", is_active: true).order(:created_at).first&.email : order.customer_email
    transaction(requires_new: true) do
      create!(order: order, customer: order.customer, channel: "email", template_key: template, locale: order.locale,
              recipient: recipient.to_s, status: recipient.present? ? "queued" : "skipped",
              dedupe_key: [ order.id, template, ref, "email" ].compact.join(":"))
    end
  rescue ActiveRecord::RecordNotUnique
    nil
  end

  def self.owner_template?(template) = template.end_with?("_owner")

  def mailer = self.class.owner_template?(template_key) ? OwnerMailer : OrderMailer
end
