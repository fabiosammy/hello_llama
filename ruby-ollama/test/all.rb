# Runs every test: bundle exec ruby test/all.rb
Dir[File.join(__dir__, '**', '*_test.rb')].sort.each { |file| require file }
