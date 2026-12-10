class CartItem < ApplicationRecord
  belongs_to :cart
  belongs_to :batch_product
end
