# frozen_string_literal: true

Gem::Specification.new do |spec|
  spec.name          = 'ruby_llm-github_copilot'
  spec.version       = '0.1.0'
  spec.authors       = ['Severin']
  spec.email         = []

  spec.summary       = 'GitHub Copilot provider for RubyLLM'
  spec.description   = 'Adds GitHub Copilot as a provider for RubyLLM, using the undocumented ' \
                       'OpenAI-compatible Copilot API with OAuth Device Code Flow authentication. ' \
                       'No API key needed — just authorize with your GitHub account.'

  spec.homepage      = 'https://github.com/severin/ruby_llm-github_copilot'
  spec.license       = 'MIT'
  spec.required_ruby_version = Gem::Requirement.new('>= 3.1.3')

  spec.metadata['homepage_uri'] = spec.homepage
  spec.metadata['source_code_uri'] = spec.homepage
  spec.metadata['rubygems_mfa_required'] = 'true'

  spec.files = Dir.glob('lib/**/*') + ['README.md', 'LICENSE']
  spec.require_paths = ['lib']

  spec.add_dependency 'ruby_llm', '~> 1.14'
end
