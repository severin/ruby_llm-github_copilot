# frozen_string_literal: true

module RubyLLM
  module Providers
    class GithubCopilot
      # Chat methods for the GitHub Copilot API integration.
      # Adds Copilot-specific headers (X-Initiator, Copilot-Vision-Request)
      # based on message content analysis.
      module Chat
        module_function

        def completion_url
          'chat/completions'
        end

        # Determines the X-Initiator header value based on message roles.
        # Returns "agent" if any message has role tool or assistant,
        # "user" otherwise.
        def initiator_for(messages)
          agent_roles = %i[tool assistant]
          messages.any? { |msg| agent_roles.include?(msg.role.to_sym) } ? 'agent' : 'user'
        end

        # Checks if any message contains image content.
        def vision_request?(messages)
          messages.any? do |msg|
            content = msg.content
            next false unless content.is_a?(Array)

            content.any? do |part|
              part.is_a?(Hash) && (part[:type] == 'image_url' || part['type'] == 'image_url')
            end
          rescue StandardError
            false
          end
        end

        # Builds Copilot-specific headers for a chat request.
        def copilot_chat_headers(messages)
          extra = { 'X-Initiator' => initiator_for(messages) }
          extra['Copilot-Vision-Request'] = 'true' if vision_request?(messages)
          extra
        end
      end
    end
  end
end
