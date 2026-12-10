namespace :admin do
  desc 'Create an admin: bin/rails "admin:create[email,Full Name,owner]" with ADMIN_PASSWORD set'
  task :create, [ :email, :full_name, :role ] => :environment do |_, args|
    password = ENV["ADMIN_PASSWORD"].to_s
    abort "Set ADMIN_PASSWORD (at least 12 characters)." if password.length < 12
    admin = AdminUser.create!(email: args[:email], full_name: args[:full_name], role: args[:role] || "staff",
                              password: password)
    puts "Created #{admin.role} #{admin.email}"
  end
end
