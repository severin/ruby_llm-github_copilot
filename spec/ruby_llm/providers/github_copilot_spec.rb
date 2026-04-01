# frozen_string_literal: true

require 'spec_helper'
require 'tmpdir'
require 'ostruct'

RSpec.describe RubyLLM::Providers::GithubCopilot do
  include_context 'with configured RubyLLM'

  let(:token_dir) { Dir.mktmpdir('ruby_llm_copilot_test') }

  before do
    # Set up valid cached tokens so the provider can initialize without device flow
    api_key_data = {
      'token' => 'ghu_test_copilot_key',
      'expires_at' => (Time.now.to_i + 3600),
      'endpoints' => { 'api' => 'https://api.individual.githubcopilot.com' }
    }
    FileUtils.mkdir_p(token_dir)
    File.write(File.join(token_dir, 'api-key.json'), JSON.generate(api_key_data))
    RubyLLM.configure { |config| config.github_copilot_token_dir = token_dir }
  end

  after { FileUtils.rm_rf(token_dir) }

  describe '.configuration_requirements' do
    it 'has no required configuration options' do
      expect(described_class.configuration_requirements).to eq([])
    end
  end

  describe '.configuration_options' do
    it 'includes github_copilot_token_dir' do
      expect(described_class.configuration_options).to include(:github_copilot_token_dir)
    end
  end

  describe '.capabilities' do
    it 'returns the GithubCopilot::Capabilities module' do
      expect(described_class.capabilities).to eq(RubyLLM::Providers::GithubCopilot::Capabilities)
    end
  end

  describe '#configured?' do
    it 'always returns true' do
      provider = described_class.new(RubyLLM.config)
      expect(provider.configured?).to be true
    end
  end

  describe '#api_base' do
    it 'returns the dynamic API base from the authenticator' do
      provider = described_class.new(RubyLLM.config)
      expect(provider.api_base).to eq('https://api.individual.githubcopilot.com')
    end

    context 'when authenticator has no endpoint' do
      before do
        api_key_data = {
          'token' => 'ghu_test_key',
          'expires_at' => (Time.now.to_i + 3600)
        }
        File.write(File.join(token_dir, 'api-key.json'), JSON.generate(api_key_data))
      end

      it 'falls back to the default Copilot API base' do
        provider = described_class.new(RubyLLM.config)
        expect(provider.api_base).to eq('https://api.githubcopilot.com')
      end
    end
  end

  describe '#headers' do
    it 'includes all required Copilot headers' do
      provider = described_class.new(RubyLLM.config)
      headers = provider.headers

      expect(headers['Authorization']).to eq('Bearer ghu_test_copilot_key')
      expect(headers['copilot-integration-id']).to eq('vscode-chat')
      expect(headers['editor-version']).to eq('vscode/1.95.0')
      expect(headers['editor-plugin-version']).to start_with('copilot-chat/')
      expect(headers['user-agent']).to start_with('GitHubCopilotChat/')
      expect(headers['openai-intent']).to eq('conversation-panel')
      expect(headers['x-github-api-version']).to eq('2025-04-01')
      expect(headers['x-request-id']).to match(/^[0-9a-f-]{36}$/)
      expect(headers['x-vscode-user-agent-library-version']).to eq('electron-fetch')
    end

    it 'generates a unique x-request-id per call' do
      provider = described_class.new(RubyLLM.config)
      id1 = provider.headers['x-request-id']
      id2 = provider.headers['x-request-id']
      expect(id1).not_to eq(id2)
    end
  end

  describe '.assume_models_exist?' do
    it 'returns true' do
      expect(described_class.assume_models_exist?).to be true
    end
  end
end

RSpec.describe RubyLLM::Providers::GithubCopilot::Capabilities do
  describe '.context_window_for' do
    it 'returns correct window for known models' do
      expect(described_class.context_window_for('gpt-4o')).to eq(65_536)
      expect(described_class.context_window_for('gpt-4.1')).to eq(131_072)
      expect(described_class.context_window_for('claude-sonnet-4')).to eq(131_072)
      expect(described_class.context_window_for('text-embedding-3-small')).to eq(8_191)
    end

    it 'strips the github_copilot/ prefix' do
      expect(described_class.context_window_for('github_copilot/gpt-4o')).to eq(65_536)
    end
  end

  describe '.max_tokens_for' do
    it 'returns correct max tokens for known models' do
      expect(described_class.max_tokens_for('gpt-4o')).to eq(4_096)
      expect(described_class.max_tokens_for('gpt-4.1')).to eq(16_384)
      expect(described_class.max_tokens_for('claude-sonnet-4')).to eq(16_384)
      expect(described_class.max_tokens_for('gemini-2.5-pro')).to eq(65_536)
    end
  end

  describe '.supports_vision?' do
    it 'returns true for vision-capable models' do
      expect(described_class.supports_vision?('gpt-4o')).to be true
      expect(described_class.supports_vision?('claude-sonnet-4')).to be true
      expect(described_class.supports_vision?('gemini-2.5-pro')).to be true
    end

    it 'returns false for non-vision models' do
      expect(described_class.supports_vision?('gpt-3.5-turbo')).to be false
      expect(described_class.supports_vision?('text-embedding-3-small')).to be false
    end
  end

  describe '.supports_functions?' do
    it 'returns true for function-capable models' do
      expect(described_class.supports_functions?('gpt-4o')).to be true
      expect(described_class.supports_functions?('gpt-4.1')).to be true
      expect(described_class.supports_functions?('claude-sonnet-4')).to be true
    end

    it 'returns false for non-function models' do
      expect(described_class.supports_functions?('text-embedding-3-small')).to be false
    end
  end

  describe '.pricing_for' do
    it 'returns zero pricing for all models' do
      pricing = described_class.pricing_for('gpt-4o')
      expect(pricing[:text_tokens][:standard][:input_per_million]).to eq(0.0)
      expect(pricing[:text_tokens][:standard][:output_per_million]).to eq(0.0)
    end
  end

  describe '.model_family' do
    it 'categorizes models correctly' do
      expect(described_class.model_family('gpt-4o')).to eq(:gpt4o)
      expect(described_class.model_family('gpt-4.1')).to eq(:gpt41)
      expect(described_class.model_family('claude-sonnet-4')).to eq(:claude_sonnet)
      expect(described_class.model_family('gemini-2.5-pro')).to eq(:gemini)
    end
  end

  describe '.model_type' do
    it 'returns chat for chat models' do
      expect(described_class.model_type('gpt-4o')).to eq('chat')
    end

    it 'returns embedding for embedding models' do
      expect(described_class.model_type('text-embedding-3-small')).to eq('embedding')
    end
  end
end

RSpec.describe RubyLLM::Providers::GithubCopilot::Chat do
  describe '.initiator_for' do
    it 'returns "user" when messages only have user role' do
      messages = [
        OpenStruct.new(role: :user, content: 'Hello')
      ]
      expect(described_class.initiator_for(messages)).to eq('user')
    end

    it 'returns "agent" when messages include assistant role' do
      messages = [
        OpenStruct.new(role: :user, content: 'Hello'),
        OpenStruct.new(role: :assistant, content: 'Hi there')
      ]
      expect(described_class.initiator_for(messages)).to eq('agent')
    end

    it 'returns "agent" when messages include tool role' do
      messages = [
        OpenStruct.new(role: :user, content: 'Hello'),
        OpenStruct.new(role: :tool, content: 'result')
      ]
      expect(described_class.initiator_for(messages)).to eq('agent')
    end
  end

  describe '.vision_request?' do
    it 'returns false for text-only messages' do
      messages = [
        OpenStruct.new(role: :user, content: 'Hello')
      ]
      expect(described_class.vision_request?(messages)).to be false
    end

    it 'returns true when messages contain image_url content' do
      messages = [
        OpenStruct.new(role: :user, content: [
                         { type: 'text', text: 'Describe this' },
                         { type: 'image_url', image_url: { url: 'https://example.com/img.jpg' } }
                       ])
      ]
      expect(described_class.vision_request?(messages)).to be true
    end
  end
end
