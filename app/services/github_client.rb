require "json"
require "net/http"

class GithubClient
  class Error < StandardError; end
  class RateLimitError < Error; end

  BUG_LABELS = {
    "puma/puma" => "bug",
    "rubocop/rubocop" => "bug",
    "heartcombo/devise" => "Bug"
  }.freeze

  def open_bugs
    uri = URI("https://api.github.com/search/issues")
    uri.query = URI.encode_www_form(
      q: search_query,
      sort: "updated",
      order: "desc",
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
         OpenSSL::SSL::SSLError, Net::HTTPBadResponse, JSON::ParserError, KeyError => error
    raise Error, error.message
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

    if rate_limited?(response)
      raise RateLimitError, "GitHub returned HTTP #{response.code}"
    end

    raise Error, "GitHub returned HTTP #{response.code}"
  end

  def rate_limited?(response)
    return true if response.code == "429"
    return false unless response.code == "403"

    response["x-ratelimit-remaining"] == "0" ||
      response.key?("retry-after") ||
      response.body.to_s.downcase.include?("secondary rate limit")
  end
end
