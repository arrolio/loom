# frozen_string_literal: true

# Loom -- a CSS Paged Media subset to Arrolio LayoutSpec compiler.
# Loom is the authoring layer of the arrolio stack: it reads a CSS
# stylesheet (@page rules, margin boxes, style rules) and compiles it
# into the layout_spec.yml (and flow_rules.yml page sequences) that
# Arrolio consumes. Constructs outside the supported subset are
# reported as Loom::Diagnostic objects instead of failing the compile.
module Loom
  autoload :VERSION, 'loom/version'
  autoload :Diagnostic, 'loom/diagnostic'
  autoload :CompileResult, 'loom/compile_result'
  autoload :Compiler, 'loom/compiler'
  autoload :Css, 'loom/css'
  autoload :Models, 'loom/models'
  autoload :Author, 'loom/author'
  autoload :Frame, 'loom/frame'

  module_function

  # Compiles a CSS stylesheet (source string, or a parsed
  # Loom::Css::Stylesheet) into a Loom::CompileResult.
  def compile(source)
    Compiler.compile(source)
  end
end
