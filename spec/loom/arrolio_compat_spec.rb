# frozen_string_literal: true

require 'spec_helper'
require 'fileutils'
require 'stringio'
require 'tmpdir'
require 'yaml'

begin
  require 'arrolio'
rescue LoadError
  nil
end

# These specs load the compiled YAML through the real Arrolio gem (the
# sibling checkout) and compare it with the sample flavor it reproduces.
# They need the arrolio bundle: BUNDLE_GEMFILE=../arrolio/Gemfile.
RSpec.describe 'Loom compiled layout spec and Arrolio', if: defined?(Arrolio) do
  def sample_flavor_dir
    roots = [
      ENV.fetch('ARROLIO_REPO', nil),
      File.expand_path('../../../arrolio', __dir__),
      File.expand_path('../../../arrolio-ruby', __dir__)
    ].compact
    roots.map { |root| File.join(root, 'spec/fixtures/flavors/sample') }
         .find { |dir| File.directory?(dir) } or
      raise 'arrolio-ruby sample flavor not found; set ARROLIO_REPO to an arrolio-ruby checkout'
  end

  let(:compile_result) { Loom.compile(read_fixture('sample.css')) }
  let(:compiled) { Arrolio::LayoutSpec::Loader.load(compile_result.layout_spec_yaml) }
  let(:sample) { Arrolio::LayoutSpec::Loader.load(File.join(sample_flavor_dir, 'layout_spec.yml')) }

  let(:sample_xml) do
    <<~XML
      <?xml version="1.0" encoding="UTF-8"?>
      <metanorma xmlns="https://www.metanorma.org/ns/standoc" type="presentation">
        <bibdata type="standard">
          <title language="en" type="main">Pipeline test</title>
          <docidentifier>TEST 1</docidentifier>
          <edition>1</edition>
        </bibdata>
        <sections>
          <clause id="c1">
            <fmt-title depth="1">
              <span class="fmt-caption-label"><semx element="autonum">1</semx></span>
              <span class="fmt-caption-delim"><tab/></span>
              <semx element="title">Introduction</semx>
            </fmt-title>
            <p>Hello, world.</p>
          </clause>
        </sections>
      </metanorma>
    XML
  end

  it 'compiles the sample stylesheet without errors or warnings' do
    expect(compile_result.diagnostics).to eq([])
  end

  it 'reproduces the sample page templates' do
    expect(compiled.default_page_template).to eq(sample.default_page_template)
    expect(compiled.page_templates.keys).to eq(sample.page_templates.keys)
    sample.page_templates.each do |name, template|
      expect(compiled.page_templates[name]).to eq(template)
    end
  end

  it 'reproduces every style, resolved through Arrolio Style::Registry' do
    expect(compiled.styles.names.sort).to eq(sample.styles.names.sort)
    sample.styles.names.each do |name|
      expect(compiled.styles.resolve(name).to_h).to eq(sample.styles.resolve(name).to_h)
    end
  end

  it 'reproduces the flows and the header_footer config' do
    expect(compiled.flows.keys).to eq(sample.flows.keys)
    sample.flows.each { |name, flow| expect(compiled.flows[name]).to eq(flow) }

    expect(compiled.header_footer_config.keys.sort).to eq(sample.header_footer_config.keys.sort)
    compiled.header_footer_config.each do |key, value|
      if value.is_a?(Numeric)
        expect(value.to_f).to eq(sample.header_footer_config[key].to_f)
      else
        expect(value).to eq(sample.header_footer_config[key])
      end
    end
  end

  it 'compiles the margin boxes to the sample body page sequence' do
    compiled_sequence = compile_result.flow_rules.page_sequences.first
    sample_sequences = YAML.safe_load_file(File.join(sample_flavor_dir, 'flow_rules.yml'))['page_sequences']
    sample_sequence = sample_sequences.find { |sequence| sequence['role'] == 'body' }

    expect(compiled_sequence.role).to eq('body')
    expect(compiled_sequence.header).to eq(sample_sequence['header'])
    expect(compiled_sequence.header_align).to eq(sample_sequence['header_align'])
    expect(compiled_sequence.footer).to eq(sample_sequence['footer'])
  end

  it 'renders the sample document byte-identically with the compiled layout_spec' do
    Dir.mktmpdir do |dir|
      FileUtils.cp_r(File.join(sample_flavor_dir, '.'), dir)
      File.write(File.join(dir, 'layout_spec.yml'), compile_result.layout_spec_yaml)

      compiled_io = StringIO.new
      Arrolio::ConfigDrivenPipeline.render(sample_xml, io: compiled_io, flavor_dir: dir)
      sample_io = StringIO.new
      Arrolio::ConfigDrivenPipeline.render(sample_xml, io: sample_io, flavor_dir: sample_flavor_dir)

      expect(compiled_io.string).to start_with('%PDF-')
      expect(compiled_io.string).to eq(sample_io.string)
    end
  end
end
