class Product < ApplicationRecord
  has_one_attached :photo
  enum :status, %w[draft active archived].index_with(&:itself)
  has_many :product_variants, dependent: :restrict_with_error
  has_many :order_items
end
