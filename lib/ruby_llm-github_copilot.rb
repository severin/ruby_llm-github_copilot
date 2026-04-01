# frozen_string_literal: true

require 'ruby_llm'

# Load the GitHub Copilot provider files explicitly.
# External gems cannot hook into ruby_llm's Zeitwerk loader,
# so we require each file directly.
#
# Order matters: sub-modules must be loaded before the main provider class,
# because it includes them. The sub-modules use `class GithubCopilot` to
# namespace, so we must first establish the class with the correct superclass.

# 1. Establish the class with the correct superclass (empty body)
module RubyLLM
  module Providers
    class GithubCopilot < OpenAI; end
  end
end

# 2. Load sub-modules (they reopen the class without specifying a superclass)
require_relative 'ruby_llm/providers/github_copilot/authenticator'
require_relative 'ruby_llm/providers/github_copilot/capabilities'
require_relative 'ruby_llm/providers/github_copilot/chat'
require_relative 'ruby_llm/providers/github_copilot/models'

# 3. Load the main provider class (reopens the class, adds includes and methods)
require_relative 'ruby_llm/providers/github_copilot'

# 4. Register the provider with RubyLLM
RubyLLM::Provider.register :github_copilot, RubyLLM::Providers::GithubCopilot
