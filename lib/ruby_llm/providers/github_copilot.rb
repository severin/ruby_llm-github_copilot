# frozen_string_literal: true

module RubyLLM
  module Providers
    # GitHub Copilot API integration.
    # Uses an undocumented OpenAI-compatible API with OAuth Device Code Flow authentication.
    # NOTE: The superclass (< OpenAI) is established in lib/ruby_llm-github_copilot.rb
    # before this file is loaded. Here we reopen the class to add methods.
    class GithubCopilot # rubocop:disable Lint/EmptyClass
      include GithubCopilot::Chat
      include GithubCopilot::Models

      COPILOT_API_BASE = 'https://api.githubcopilot.com'
      COPILOT_VERSION = '0.26.7'

      def api_base
        authenticator.api_base || COPILOT_API_BASE
      end

      def headers
        {
          'Authorization' => "Bearer #{authenticator.api_key}",
          'copilot-integration-id' => 'vscode-chat',
          'editor-version' => 'vscode/1.95.0',
          'editor-plugin-version' => "copilot-chat/#{COPILOT_VERSION}",
          'user-agent' => "GitHubCopilotChat/#{COPILOT_VERSION}",
          'openai-intent' => 'conversation-panel',
          'x-github-api-version' => '2025-04-01',
          'x-request-id' => SecureRandom.uuid,
          'x-vscode-user-agent-library-version' => 'electron-fetch'
        }
      end

      # Override complete to inject Copilot-specific per-request headers
      # (X-Initiator and Copilot-Vision-Request) based on message analysis.
      # rubocop:disable Metrics/ParameterLists
      def complete(messages, tools:, temperature:, model:, params: {}, headers: {}, schema: nil, thinking: nil,
                   tool_prefs: nil, &)
        copilot_headers = copilot_chat_headers(messages)
        merged_headers = copilot_headers.merge(headers)
        super(messages, tools: tools, temperature: temperature, model: model,
              params: params, headers: merged_headers, schema: schema,
              thinking: thinking, tool_prefs: tool_prefs, &)
      end
      # rubocop:enable Metrics/ParameterLists

      def configured?
        true
      end

      def authenticator
        @authenticator ||= GithubCopilot::Authenticator.new(
          token_dir: @config.github_copilot_token_dir
        )
      end

      class << self
        def capabilities
          GithubCopilot::Capabilities
        end

        def configuration_options
          %i[github_copilot_token_dir]
        end

        def configuration_requirements
          []
        end

        # Models are hardcoded, not fetched from a registry, so we tell
        # the resolver to accept any model name without a prior refresh.
        def assume_models_exist?
          true
        end
      end
    end
  end
end
