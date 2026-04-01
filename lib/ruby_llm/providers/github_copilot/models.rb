# frozen_string_literal: true

module RubyLLM
  module Providers
    class GithubCopilot
      # Models listing for GitHub Copilot.
      # Returns a hardcoded list of known Copilot models since the
      # undocumented API does not have a reliable models endpoint.
      module Models
        module_function

        def models_url
          'models'
        end

        def parse_list_models_response(_response, slug, capabilities)
          # The Copilot API may not have a reliable models endpoint,
          # so we return our known model list instead.
          known_models(slug, capabilities)
        rescue StandardError
          known_models(slug, capabilities)
        end

        def known_models(slug, capabilities) # rubocop:disable Metrics/AbcSize,Metrics/MethodLength
          GithubCopilot::Capabilities::MODEL_DATA.map do |id, data|
            model_type = id.start_with?('text-embedding') ? 'embedding' : 'chat'

            Model::Info.new(
              id: id,
              name: data[:display_name],
              provider: slug,
              family: capabilities.model_family(id).to_s,
              created_at: nil,
              context_window: data[:context_window],
              max_output_tokens: data[:max_output],
              modalities: capabilities.modalities_for(id),
              capabilities: capabilities.capabilities_for(id),
              pricing: capabilities.pricing_for(id),
              metadata: { type: model_type }
            )
          end
        end
      end
    end
  end
end
