class Notification < ApplicationRecord
  belongs_to :order, optional: true
  belongs_to :customer, optional: true

  # Stub until Task 8 (email notifications).
  def self.enqueue(order, template) = nil
end
