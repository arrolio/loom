# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Loom::Css::Parser do
  def parse(source)
    described_class.parse(source)
  end

  it 'parses a style rule with declarations' do
    sheet = parse('.body { font-family: Helvetica; font-size: 11pt; }')

    expect(sheet.rules.size).to eq(1)
    rule = sheet.rules.first
    expect(rule.selector).to eq('.body')
    expect(rule.declarations.map { |d| [d.property, d.value] })
      .to eq([['font-family', 'Helvetica'], ['font-size', '11pt']])
    expect(sheet.diagnostics).to be_empty
  end

  it 'expands a comma-separated selector list into one rule per selector' do
    sheet = parse('strong, b { font-family: Helvetica-Bold; }')

    expect(sheet.rules.map(&:selector)).to eq(['strong', 'b'])
    expect(sheet.rules.map { |r| r.declarations.first.property }).to eq(['font-family', 'font-family'])
  end

  it 'keeps : and ; inside strings and parentheses out of the declaration split' do
    sheet = parse('.note::before { content: "a; b: c"; }')

    expect(sheet.rules.first.declarations.map { |d| [d.property, d.value] })
      .to eq([['content', '"a; b: c"']])
  end

  it 'parses an @page rule with nested margin boxes' do
    sheet = parse(<<~CSS)
      @page {
        size: A4;
        margin: 26.5mm 25.5mm;
        @top-right { content: string(docidentifier); height: 18mm; }
        @bottom-center { content: counter(page); }
      }
    CSS

    expect(sheet.page_rules.size).to eq(1)
    page = sheet.page_rules.first
    expect(page.name).to be_nil
    expect(page.pseudo).to be_nil
    expect(page.declarations.map(&:property)).to eq(['size', 'margin'])
    expect(page.margin_boxes.map(&:name)).to eq(['top-right', 'bottom-center'])
    expect(page.margin_boxes.first.declarations.map(&:property)).to eq(['content', 'height'])
    expect(sheet.diagnostics).to be_empty
  end

  it 'parses a named page selector and a pseudo page selector' do
    sheet = parse('@page cover { size: A4; } @page :left { margin-left: 30mm; }')

    expect(sheet.page_rules.map { |r| [r.name, r.pseudo] }).to eq([['cover', nil], [nil, :left]])
  end

  it 'reports an unsupported at-rule and skips its balanced block' do
    sheet = parse('@keyframes fade { from { opacity: 0; } to { opacity: 1; } } .em { font-family: Helvetica-Oblique; }')

    expect(sheet.rules.map(&:selector)).to eq(['.em'])
    expect(sheet.diagnostics.map(&:code)).to eq([:unsupported_at_rule])
    expect(sheet.diagnostics.first.message).to include('@keyframes')
  end

  it 'strips comments between declarations and inside values' do
    sheet = parse('/* header */ .body { /* c */ font-size: /* s */ 11pt; }')

    expect(sheet.rules.first.declarations.map { |d| [d.property, d.value] }).to eq([['font-size', '11pt']])
  end

  it 'strips !important with a diagnostic' do
    sheet = parse('.body { font-size: 11pt !important; }')

    expect(sheet.rules.first.declarations.first.value).to eq('11pt')
    expect(sheet.diagnostics.map(&:code)).to eq([:ignored_important])
  end

  it 'reports a syntax error for a declaration without a colon' do
    sheet = parse('.body { font-size; }')

    expect(sheet.diagnostics.map(&:code)).to eq([:syntax_error])
    expect(sheet.diagnostics.first.severity).to eq(:error)
  end

  it 'reports an unterminated block and keeps the declarations it saw' do
    sheet = parse('.body { font-size: 11pt;')

    expect(sheet.rules.first.declarations.map(&:property)).to eq(['font-size'])
    expect(sheet.diagnostics.map(&:code)).to eq([:syntax_error])
  end
end
