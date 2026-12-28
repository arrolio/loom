# frozen_string_literal: true

require File.expand_path('lib/loom/version', __dir__)

Gem::Specification.new do |spec|
  spec.name = 'loom'
  spec.version = Loom::VERSION
  spec.authors = ['Ribose Inc.']
  spec.email = ['open.source@ribose.com']

  spec.summary = 'CSS Paged Media subset to Arrolio LayoutSpec compiler'
  spec.description = <<~HEREDOC
    Loom is the authoring layer of the arrolio paged-media stack: it
    compiles a CSS Paged Media subset (@page rules, margin boxes, style
    rules) into the layout_spec.yml and flow_rules.yml page sequences
    that the arrolio layout engine consumes. Constructs outside the
    supported subset are reported as diagnostics.
  HEREDOC

  spec.license = 'BSD-2-Clause'
  spec.required_ruby_version = '>= 3.4.0'

  spec.metadata['rubygems_mfa_required'] = 'true'

  spec.files = Dir['lib/**/*.rb', 'exe/*', 'README.adoc', 'LICENSE*']
  spec.bindir = 'exe'
  spec.executables = ['loom']
  spec.require_paths = ['lib']

  spec.add_dependency 'lutaml', '~> 0.12'
end
