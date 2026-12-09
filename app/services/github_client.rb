require "json"
require "net/http"

class GithubClient
  class Error < StandardError; end
  class RateLimitError < Error; end

  class ValidationError < Error
    attr_reader :error_code

    def initialize(message, error_code)
      @error_code = error_code
      super(message)
    end
  end

  attr_accessor :options

  BUG_LABELS = {
    "puma/puma" => "bug",
    "rubocop/rubocop" => "bug",
    "heartcombo/devise" => "Bug"
  }.freeze

  VALID_PARAMS = { sort: %w[comments recent] }

  def initialize(options = {})
    @options = options.to_hash.slice(*VALID_PARAMS.keys)

    validate_options(options)
  end

  def open_bugs
    uri = URI("https://api.github.com/search/issues")
    uri.query = URI.encode_www_form(
      q: search_query,
      sort: convert_sort_value(options[:sort])["by"],
      order: convert_sort_value(options[:sort])["order"],
      per_page: 30,
      advanced_search: true
    )

    request = Net::HTTP::Get.new(uri.request_uri)
    request["Accept"] = "application/vnd.github+json"
    request["X-GitHub-Api-Version"] = "2026-03-10"
    request["User-Agent"] = "Open-Source-Bug-Directory"

    response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 3, read_timeout: 5) do |http|
      http.request(request)
    end

    check_response(response)
    result = JSON.parse(response.body.to_s)
    unless result.is_a?(Hash) && result["items"].is_a?(Array)
      raise Error, "GitHub response did not contain an issue list"
    end

    issues = result.fetch("items").map do |issue|
      {
        repository: issue.fetch("repository_url").delete_prefix("https://api.github.com/repos/"),
        title: issue.fetch("title"),
        labels: issue.fetch("labels").map { |label| label.fetch("name") },
        updated_at: issue.fetch("updated_at"),
        comments: issue.fetch("comments"),
        url: issue.fetch("html_url")
      }
    end

    { issues: issues, incomplete_results: result.fetch("incomplete_results") }
  rescue Net::OpenTimeout, Net::ReadTimeout, SocketError, SystemCallError, IOError,
         OpenSSL::SSL::SSLError, Net::HTTPBadResponse, JSON::ParserError, KeyError => e
    raise Error, e.message
  end

  private

  def search_query
    repository_filters = BUG_LABELS.map do |repository, label|
      label = %("#{label}") if label.include?(" ")
      "(repo:#{repository} label:#{label})"
    end

    "is:issue is:open no:assignee (#{repository_filters.join(' OR ')})"
  end

  def check_response(response)
    return if response.code == "200"

    raise RateLimitError, "GitHub returned HTTP #{response.code}" if rate_limited?(response)

    raise Error, "GitHub returned HTTP #{response.code}"
  end

  def rate_limited?(response)
    return true if response.code == "429"
    return false unless response.code == "403"

    response["x-ratelimit-remaining"] == "0" ||
      response.key?("retry-after") ||
      response.body.to_s.downcase.include?("secondary rate limit")
  end

  def validate_options(options)
    return unless options.any?

    unless options.keys.all? { |key| VALID_PARAMS.key?(key) }
      raise ValidationError.new(
        "Invalid parameter '#{options.keys.first}'. Must be one of: #{VALID_PARAMS.keys.join(', ')}", "invalid_parameter"
      )
    end

    VALID_PARAMS.each do |key, valid_values|
      unless options.key?(key) && valid_values.include?(options[key])
        raise ValidationError.new("Invalid value for parameter '#{key}'. Must be one of: #{valid_values.join(', ')}",
                                  "invalid_#{key}")
      end
    end
  end

  def convert_sort_value(sort)
    sort_hash = {}

    case sort
    when "comments"
      sort_hash["by"] = "comments"
      sort_hash["order"] = "asc"
    else # default
      sort_hash["by"] = "updated"
      sort_hash["order"] = "desc"
    end
    sort_hash
  end
end
