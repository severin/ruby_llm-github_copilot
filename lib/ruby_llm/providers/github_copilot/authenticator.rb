# frozen_string_literal: true

require 'json'
require 'fileutils'

module RubyLLM
  module Providers
    class GithubCopilot
      # Handles OAuth Device Code Flow authentication for GitHub Copilot.
      #
      # Two-tier token system:
      # 1. Long-lived GitHub OAuth access token (obtained via device code flow)
      # 2. Short-lived Copilot API key (exchanged from access token, auto-refreshed)
      #
      # Tokens are cached to disk at ~/.config/ruby_llm/github_copilot/
      class Authenticator
        GITHUB_CLIENT_ID = 'Iv1.b507a08c87ecfe98'
        GITHUB_SCOPE = 'read:user'

        GITHUB_DEVICE_CODE_URL = 'https://github.com/login/device/code'
        GITHUB_ACCESS_TOKEN_URL = 'https://github.com/login/oauth/access_token'
        GITHUB_API_KEY_URL = 'https://api.github.com/copilot_internal/v2/token'

        POLL_INTERVAL = 5
        MAX_POLL_ATTEMPTS = 12
        MAX_RETRIES = 3

        DEFAULT_TOKEN_DIR = File.join(Dir.home, '.config', 'ruby_llm', 'github_copilot')
        ACCESS_TOKEN_FILE = 'access-token'
        API_KEY_FILE = 'api-key.json'

        def initialize(token_dir: nil)
          @token_dir = token_dir || DEFAULT_TOKEN_DIR
          @cached_api_key_data = nil
        end

        # Returns the short-lived Copilot API key, refreshing if expired.
        def api_key
          data = api_key_data
          data['token']
        end

        # Returns the dynamic API base URL from the token exchange response.
        def api_base
          data = api_key_data
          data.dig('endpoints', 'api')
        rescue StandardError
          nil
        end

        private

        # Returns the full API key data hash, refreshing if needed.
        def api_key_data
          @cached_api_key_data = load_api_key_data if @cached_api_key_data.nil?

          if @cached_api_key_data && !expired?(@cached_api_key_data)
            return @cached_api_key_data
          end

          @cached_api_key_data = refresh_api_key
          save_api_key_data(@cached_api_key_data)
          @cached_api_key_data
        end

        def expired?(data)
          expires_at = data['expires_at']
          return true unless expires_at

          Time.now.to_i >= expires_at.to_i
        end

        # Loads the cached API key data from disk, or nil if not available.
        def load_api_key_data
          path = File.join(@token_dir, API_KEY_FILE)
          return nil unless File.exist?(path)

          JSON.parse(File.read(path))
        rescue JSON::ParserError
          nil
        end

        def save_api_key_data(data)
          FileUtils.mkdir_p(@token_dir)
          path = File.join(@token_dir, API_KEY_FILE)
          File.write(path, JSON.pretty_generate(data))
        end

        # Exchanges the GitHub access token for a short-lived Copilot API key.
        def refresh_api_key
          token = access_token
          retries = 0

          begin
            response = github_http.get(GITHUB_API_KEY_URL) do |req|
              req.headers.merge!(github_headers(token))
            end

            unless response.success?
              raise Error, "Failed to refresh Copilot API key: HTTP #{response.status}"
            end

            response.body
          rescue StandardError => e
            retries += 1
            retry if retries < MAX_RETRIES
            raise Error, "Failed to refresh Copilot API key after #{MAX_RETRIES} attempts: #{e.message}"
          end
        end

        # Returns the cached GitHub OAuth access token, or initiates device code flow.
        def access_token
          token = load_access_token
          return token if token

          retries = 0
          begin
            token = login
            save_access_token(token)
            token
          rescue StandardError => e
            retries += 1
            retry if retries < MAX_RETRIES
            raise Error, "Failed to authenticate with GitHub after #{MAX_RETRIES} attempts: #{e.message}"
          end
        end

        def load_access_token
          path = File.join(@token_dir, ACCESS_TOKEN_FILE)
          return nil unless File.exist?(path)

          token = File.read(path).strip
          token.empty? ? nil : token
        end

        def save_access_token(token)
          FileUtils.mkdir_p(@token_dir)
          path = File.join(@token_dir, ACCESS_TOKEN_FILE)
          File.write(path, token)
        end

        # Initiates the OAuth Device Code Flow.
        # Prints instructions to stdout and waits for user authorization.
        def login
          device_code_data = request_device_code

          $stdout.puts
          $stdout.puts 'GitHub Copilot Authentication'
          $stdout.puts '=============================='
          $stdout.puts "Visit: #{device_code_data['verification_uri']}"
          $stdout.puts "Enter code: #{device_code_data['user_code']}"
          $stdout.puts
          $stdout.flush

          poll_for_access_token(device_code_data['device_code'])
        end

        def request_device_code
          response = github_http.post(GITHUB_DEVICE_CODE_URL) do |req|
            req.headers['accept'] = 'application/json'
            req.headers['content-type'] = 'application/json'
            req.body = {
              client_id: GITHUB_CLIENT_ID,
              scope: GITHUB_SCOPE
            }
          end

          unless response.success?
            raise Error, "Failed to request device code: HTTP #{response.status}"
          end

          data = response.body
          unless data['device_code'] && data['user_code'] && data['verification_uri']
            raise Error, "Invalid device code response: #{data}"
          end

          data
        end

        def poll_for_access_token(device_code)
          MAX_POLL_ATTEMPTS.times do
            sleep POLL_INTERVAL

            response = github_http.post(GITHUB_ACCESS_TOKEN_URL) do |req|
              req.headers['accept'] = 'application/json'
              req.headers['content-type'] = 'application/json'
              req.body = {
                client_id: GITHUB_CLIENT_ID,
                device_code: device_code,
                grant_type: 'urn:ietf:params:oauth:grant-type:device_code'
              }
            end

            data = response.body

            if data['access_token']
              return data['access_token']
            elsif data['error'] == 'authorization_pending'
              next
            elsif data['error']
              raise Error, "OAuth error: #{data['error']} - #{data['error_description']}"
            end
          end

          raise Error, 'Timed out waiting for user authorization (60 seconds)'
        end

        # Headers for GitHub OAuth and API endpoints (not the Copilot API itself).
        def github_headers(token = nil)
          headers = {
            'accept' => 'application/json',
            'editor-version' => 'vscode/1.85.1',
            'editor-plugin-version' => 'copilot/1.155.0',
            'user-agent' => 'GithubCopilot/1.155.0',
            'content-type' => 'application/json'
          }
          headers['authorization'] = "token #{token}" if token
          headers
        end

        # Faraday connection for GitHub OAuth/API calls (separate from the provider connection).
        def github_http
          @github_http ||= Faraday.new do |f|
            f.request :json
            f.response :json
            f.adapter :net_http
          end
        end
      end
    end
  end
end
