# frozen_string_literal: true

module RubyLLM
  module Providers
    class GithubCopilot
      # Determines capabilities and pricing for GitHub Copilot models.
      # All pricing is zero (included in Copilot subscription).
      module Capabilities # rubocop:disable Metrics/ModuleLength
        module_function

        def context_window_for(model_id)
          id = normalize_model_id(model_id)
          MODEL_DATA.dig(id, :context_window) || default_context_window(id)
        end

        def max_tokens_for(model_id)
          id = normalize_model_id(model_id)
          MODEL_DATA.dig(id, :max_output) || default_max_tokens(id)
        end

        def input_price_for(_model_id)
          0.0
        end

        def output_price_for(_model_id)
          0.0
        end

        def cache_hit_price_for(_model_id)
          0.0
        end

        def supports_vision?(model_id)
          id = normalize_model_id(model_id)
          MODEL_DATA.dig(id, :vision) || false
        end

        def supports_functions?(model_id)
          id = normalize_model_id(model_id)
          MODEL_DATA.dig(id, :functions) || false
        end

        def supports_tool_choice?(_model_id)
          true
        end

        def supports_tool_parallel_control?(_model_id)
          false
        end

        def supports_json_mode?(model_id)
          id = normalize_model_id(model_id)
          MODEL_DATA.dig(id, :structured_output) || false
        end

        def format_display_name(model_id)
          id = normalize_model_id(model_id)
          MODEL_DATA.dig(id, :display_name) || id.split('-').map(&:capitalize).join(' ')
        end

        def model_type(model_id)
          id = normalize_model_id(model_id)
          return 'embedding' if id.start_with?('text-embedding')

          'chat'
        end

        def model_family(model_id)
          id = normalize_model_id(model_id)
          case id
          when /^gpt-3\.5/ then :gpt35
          when /^gpt-4o-mini/ then :gpt4o_mini
          when /^gpt-4o/ then :gpt4o
          when /^gpt-4\.1/ then :gpt41
          when /^gpt-4/ then :gpt4
          when /^gpt-5/ then :gpt5
          when /^claude-haiku/ then :claude_haiku
          when /^claude-opus/ then :claude_opus
          when /^claude-sonnet/ then :claude_sonnet
          when /^gemini/ then :gemini
          when /^text-embedding/ then :embedding
          else :other
          end
        end

        def modalities_for(model_id)
          id = normalize_model_id(model_id)
          input = ['text']
          input << 'image' if supports_vision?(model_id)
          output = ['text']

          return { input: ['text'], output: ['embedding'] } if id.start_with?('text-embedding')

          { input: input, output: output }
        end

        def capabilities_for(model_id)
          caps = ['streaming']
          caps << 'function_calling' if supports_functions?(model_id)
          caps << 'vision' if supports_vision?(model_id)
          caps << 'structured_output' if supports_json_mode?(model_id)
          caps
        end

        def pricing_for(_model_id)
          {
            text_tokens: {
              standard: {
                input_per_million: 0.0,
                output_per_million: 0.0
              }
            }
          }
        end

        # Strip the github_copilot/ prefix for internal matching.
        def normalize_model_id(model_id)
          model_id.to_s.sub(%r{^github_copilot/}, '')
        end

        def default_context_window(id)
          case id
          when /^gpt-3\.5/ then 16_384
          when /^gpt-4o/ then 65_536
          when /^gpt-4\.1/ then 131_072
          when /^gpt-4/ then 32_768
          when /^gpt-5/ then 131_072
          when /^claude/ then 131_072
          when /^gemini/ then 131_072
          when /^text-embedding/ then 8_191
          else 65_536
          end
        end

        def default_max_tokens(id)
          case id
          when /^gpt-3\.5/ then 4_096
          when /^gpt-4o-mini/ then 4_096
          when /^gpt-4o/ then 4_096
          when /^gpt-4\.1/ then 16_384
          when /^gpt-4/ then 4_096
          when /^gpt-5/ then 65_536
          when /^claude/ then 16_384
          when /^gemini/ then 65_536
          else 4_096
          end
        end

        # Known model data based on litellm's model registry.
        # rubocop:disable Metrics/CollectionLiteralLength
        MODEL_DATA = {
          'gpt-3.5-turbo' => {
            context_window: 16_384, max_output: 4_096,
            functions: true, vision: false, structured_output: false,
            display_name: 'GPT-3.5 Turbo'
          },
          'gpt-3.5-turbo-0613' => {
            context_window: 16_384, max_output: 4_096,
            functions: true, vision: false, structured_output: false,
            display_name: 'GPT-3.5 Turbo (0613)'
          },
          'gpt-4' => {
            context_window: 32_768, max_output: 4_096,
            functions: true, vision: false, structured_output: false,
            display_name: 'GPT-4'
          },
          'gpt-4-0613' => {
            context_window: 32_768, max_output: 4_096,
            functions: true, vision: false, structured_output: false,
            display_name: 'GPT-4 (0613)'
          },
          'gpt-4o' => {
            context_window: 65_536, max_output: 4_096,
            functions: true, vision: true, structured_output: false,
            display_name: 'GPT-4o'
          },
          'gpt-4o-2024-05-13' => {
            context_window: 65_536, max_output: 4_096,
            functions: true, vision: true, structured_output: false,
            display_name: 'GPT-4o (2024-05-13)'
          },
          'gpt-4o-2024-08-06' => {
            context_window: 65_536, max_output: 16_384,
            functions: true, vision: false, structured_output: false,
            display_name: 'GPT-4o (2024-08-06)'
          },
          'gpt-4o-2024-11-20' => {
            context_window: 65_536, max_output: 16_384,
            functions: true, vision: true, structured_output: false,
            display_name: 'GPT-4o (2024-11-20)'
          },
          'gpt-4o-mini' => {
            context_window: 65_536, max_output: 4_096,
            functions: true, vision: false, structured_output: false,
            display_name: 'GPT-4o Mini'
          },
          'gpt-4o-mini-2024-07-18' => {
            context_window: 65_536, max_output: 4_096,
            functions: true, vision: false, structured_output: false,
            display_name: 'GPT-4o Mini (2024-07-18)'
          },
          'gpt-4-o-preview' => {
            context_window: 65_536, max_output: 4_096,
            functions: true, vision: false, structured_output: false,
            display_name: 'GPT-4o Preview'
          },
          'gpt-4.1' => {
            context_window: 131_072, max_output: 16_384,
            functions: true, vision: true, structured_output: true,
            display_name: 'GPT-4.1'
          },
          'gpt-4.1-2025-04-14' => {
            context_window: 131_072, max_output: 16_384,
            functions: true, vision: true, structured_output: true,
            display_name: 'GPT-4.1 (2025-04-14)'
          },
          'gpt-5' => {
            context_window: 131_072, max_output: 131_072,
            functions: true, vision: true, structured_output: true,
            display_name: 'GPT-5'
          },
          'gpt-5-mini' => {
            context_window: 131_072, max_output: 65_536,
            functions: true, vision: true, structured_output: true,
            display_name: 'GPT-5 Mini'
          },
          'gpt-5.1' => {
            context_window: 131_072, max_output: 65_536,
            functions: true, vision: true, structured_output: true,
            display_name: 'GPT-5.1'
          },
          'gpt-5.2' => {
            context_window: 131_072, max_output: 65_536,
            functions: true, vision: true, structured_output: true,
            display_name: 'GPT-5.2'
          },
          'claude-haiku-4.5' => {
            context_window: 131_072, max_output: 16_384,
            functions: true, vision: true, structured_output: false,
            display_name: 'Claude Haiku 4.5'
          },
          'claude-opus-4.5' => {
            context_window: 131_072, max_output: 16_384,
            functions: true, vision: true, structured_output: false,
            display_name: 'Claude Opus 4.5'
          },
          'claude-opus-4.6-fast' => {
            context_window: 131_072, max_output: 16_384,
            functions: true, vision: true, structured_output: false,
            display_name: 'Claude Opus 4.6 Fast'
          },
          'claude-opus-41' => {
            context_window: 81_920, max_output: 16_384,
            functions: false, vision: true, structured_output: false,
            display_name: 'Claude Opus 4.1'
          },
          'claude-sonnet-4' => {
            context_window: 131_072, max_output: 16_384,
            functions: true, vision: true, structured_output: false,
            display_name: 'Claude Sonnet 4'
          },
          'claude-sonnet-4.5' => {
            context_window: 131_072, max_output: 16_384,
            functions: true, vision: true, structured_output: false,
            display_name: 'Claude Sonnet 4.5'
          },
          'gemini-2.5-pro' => {
            context_window: 131_072, max_output: 65_536,
            functions: true, vision: true, structured_output: false,
            display_name: 'Gemini 2.5 Pro'
          },
          'gemini-3-pro-preview' => {
            context_window: 131_072, max_output: 65_536,
            functions: true, vision: true, structured_output: false,
            display_name: 'Gemini 3 Pro Preview'
          },
          'text-embedding-3-small' => {
            context_window: 8_191, max_output: nil,
            functions: false, vision: false, structured_output: false,
            display_name: 'Text Embedding 3 Small'
          },
          'text-embedding-3-small-inference' => {
            context_window: 8_191, max_output: nil,
            functions: false, vision: false, structured_output: false,
            display_name: 'Text Embedding 3 Small (Inference)'
          },
          'text-embedding-ada-002' => {
            context_window: 8_191, max_output: nil,
            functions: false, vision: false, structured_output: false,
            display_name: 'Text Embedding Ada 002'
          }
        }.freeze
        # rubocop:enable Metrics/CollectionLiteralLength
      end
    end
  end
end
