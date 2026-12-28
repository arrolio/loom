# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path('../lib', __dir__)

require 'loom'

RSpec.configure do |config|
  config.disable_monkey_patching!
  config.expect_with :rspec do |expectations|
    expectations.syntax = :expect
  end
end

module FixtureHelper
  def fixture_path(name)
    File.expand_path("fixtures/#{name}", __dir__)
  end

  def read_fixture(name)
    File.read(fixture_path(name))
  end
end

RSpec.configure do |config|
  config.include FixtureHelper
end
