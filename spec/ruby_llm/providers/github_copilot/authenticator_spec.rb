# frozen_string_literal: true

require 'spec_helper'
require 'tmpdir'

RSpec.describe RubyLLM::Providers::GithubCopilot::Authenticator do
  let(:token_dir) { Dir.mktmpdir('ruby_llm_copilot_test') }
  let(:authenticator) { described_class.new(token_dir: token_dir) }

  after { FileUtils.rm_rf(token_dir) }

  describe '#api_key' do
    context 'when a valid cached API key exists' do
      before do
        api_key_data = {
          'token' => 'ghu_test_copilot_key',
          'expires_at' => (Time.now.to_i + 3600),
          'endpoints' => { 'api' => 'https://api.individual.githubcopilot.com' }
        }
        File.write(File.join(token_dir, 'api-key.json'), JSON.generate(api_key_data))
      end

      it 'returns the cached token without making HTTP requests' do
        expect(authenticator.api_key).to eq('ghu_test_copilot_key')
      end
    end

    context 'when the cached API key is expired' do
      let(:stubs) { Faraday::Adapter::Test::Stubs.new }

      before do
        # Write expired API key
        api_key_data = {
          'token' => 'expired_key',
          'expires_at' => (Time.now.to_i - 100),
          'endpoints' => { 'api' => 'https://api.individual.githubcopilot.com' }
        }
        File.write(File.join(token_dir, 'api-key.json'), JSON.generate(api_key_data))

        # Write a valid access token
        File.write(File.join(token_dir, 'access-token'), 'gho_test_access_token')

        # Stub the API key refresh endpoint
        stubs.get('/copilot_internal/v2/token') do
          [
            200,
            { 'Content-Type' => 'application/json' },
            JSON.generate(
              'token' => 'ghu_new_copilot_key',
              'expires_at' => (Time.now.to_i + 3600),
              'endpoints' => { 'api' => 'https://api.individual.githubcopilot.com' }
            )
          ]
        end

        # Inject stubbed Faraday connection
        stubbed_conn = Faraday.new do |f|
          f.request :json
          f.response :json
          f.adapter :test, stubs
        end
        authenticator.instance_variable_set(:@github_http, stubbed_conn)
      end

      it 'refreshes the API key' do
        expect(authenticator.api_key).to eq('ghu_new_copilot_key')
        stubs.verify_stubbed_calls
      end

      it 'persists the new API key to disk' do
        authenticator.api_key
        data = JSON.parse(File.read(File.join(token_dir, 'api-key.json')))
        expect(data['token']).to eq('ghu_new_copilot_key')
      end
    end

    context 'when no cached tokens exist' do
      let(:stubs) { Faraday::Adapter::Test::Stubs.new }

      before do
        # Stub device code endpoint
        stubs.post('/login/device/code') do
          [
            200,
            { 'Content-Type' => 'application/json' },
            JSON.generate(
              'device_code' => 'test_device_code',
              'user_code' => 'ABCD-1234',
              'verification_uri' => 'https://github.com/login/device'
            )
          ]
        end

        # Stub access token endpoint (immediate success)
        stubs.post('/login/oauth/access_token') do
          [
            200,
            { 'Content-Type' => 'application/json' },
            JSON.generate('access_token' => 'gho_new_access_token')
          ]
        end

        # Stub API key exchange
        stubs.get('/copilot_internal/v2/token') do
          [
            200,
            { 'Content-Type' => 'application/json' },
            JSON.generate(
              'token' => 'ghu_fresh_key',
              'expires_at' => (Time.now.to_i + 3600),
              'endpoints' => { 'api' => 'https://api.githubcopilot.com' }
            )
          ]
        end

        stubbed_conn = Faraday.new do |f|
          f.request :json
          f.response :json
          f.adapter :test, stubs
        end
        authenticator.instance_variable_set(:@github_http, stubbed_conn)

        # Stub sleep to avoid waiting in tests
        allow(authenticator).to receive(:sleep)
      end

      it 'runs the device code flow and returns a valid API key' do
        expect { authenticator.api_key }.to output(/GitHub Copilot Authentication/).to_stdout
        expect(authenticator.api_key).to eq('ghu_fresh_key')
      end

      it 'saves the access token to disk' do
        allow($stdout).to receive(:puts)
        allow($stdout).to receive(:flush)
        authenticator.api_key
        expect(File.read(File.join(token_dir, 'access-token')).strip).to eq('gho_new_access_token')
      end
    end
  end

  describe '#api_base' do
    context 'when API key data includes an endpoints.api URL' do
      before do
        api_key_data = {
          'token' => 'test_key',
          'expires_at' => (Time.now.to_i + 3600),
          'endpoints' => { 'api' => 'https://api.enterprise.githubcopilot.com' }
        }
        File.write(File.join(token_dir, 'api-key.json'), JSON.generate(api_key_data))
      end

      it 'returns the dynamic API base URL' do
        expect(authenticator.api_base).to eq('https://api.enterprise.githubcopilot.com')
      end
    end

    context 'when API key data has no endpoints' do
      before do
        api_key_data = {
          'token' => 'test_key',
          'expires_at' => (Time.now.to_i + 3600)
        }
        File.write(File.join(token_dir, 'api-key.json'), JSON.generate(api_key_data))
      end

      it 'returns nil' do
        expect(authenticator.api_base).to be_nil
      end
    end
  end
end
