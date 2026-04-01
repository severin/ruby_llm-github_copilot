#!/usr/bin/env ruby
# frozen_string_literal: true

# Simple interactive chat loop using the GitHub Copilot provider.
#
# No API keys needed — on first run the script will print a URL and a code.
# Open the URL in your browser, enter the code, and authorize the app.
# Tokens are cached to disk so you only need to do this once.
#
# Usage:
#   bundle exec ruby examples/github_copilot_chat.rb
#   bundle exec ruby examples/github_copilot_chat.rb gpt-4o
#   bundle exec ruby examples/github_copilot_chat.rb claude-sonnet-4

require 'bundler/setup'
require 'ruby_llm-github_copilot'

model = ARGV.first || 'gpt-4o'

RubyLLM.configure do |config|
  # Optional: override the default token cache directory
  # config.github_copilot_token_dir = File.expand_path('~/.config/ruby_llm/github_copilot')
end

chat = RubyLLM.chat(model: model, provider: :github_copilot)

puts "GitHub Copilot Chat (model: #{model})"
puts 'Type your message and press Enter. Ctrl-C or "exit" to quit.'
puts '-' * 60

loop do
  print "\nyou> "
  input = $stdin.gets
  break if input.nil? || input.strip.downcase == 'exit'
  next if input.strip.empty?

  first_chunk = true
  chat.ask(input.strip) do |chunk|
    if first_chunk
      first_chunk = false
      print "\n#{model}> "
    end

    print chunk.content
  end
  puts
end

puts "\nBye!"
