# payments and refunds have a column named `method`. Active Record's reader for it
# would shadow Object#method, so with an argument we fall back to Ruby's version.
module MethodColumn
  def method(name = nil)
    name ? Kernel.instance_method(:method).bind_call(self, name) : self[:method]
  end
end
