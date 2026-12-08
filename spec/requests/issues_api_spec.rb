require "rails_helper"

RSpec.describe "Issues API", type: :request do
  let(:github_search) do
    stub_request(:get, "https://api.github.com/search/issues").with(query: {
      "q" => "is:issue is:open no:assignee ((repo:puma/puma label:bug) OR " \
        "(repo:rubocop/rubocop label:bug) OR (repo:heartcombo/devise label:Bug))",
      "sort" => "updated",
      "order" => "desc",
      "per_page" => "30",
      "advanced_search" => "true"
    })
  end

  it "returns issue fields and GitHub's search status" do
    github_issue = {
      repository_url: "https://api.github.com/repos/heartcombo/devise",
      title: "Example bug",
      labels: [{ name: "Bug" }],
      updated_at: "2026-11-01T12:00:00Z",
      comments: 3,
      html_url: "https://github.com/heartcombo/devise/issues/1"
    }
    github_search.to_return(body: JSON.generate(items: [github_issue], incomplete_results: true))

    get "/api/issues"

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to eq({
      "issues" => [{
        "repository" => "heartcombo/devise",
        "title" => "Example bug",
        "labels" => ["Bug"],
        "updated_at" => "2026-11-01T12:00:00Z",
        "comments" => 3,
        "url" => "https://github.com/heartcombo/devise/issues/1"
      }],
      "incomplete_results" => true
    })
  end

  it "maps GitHub's primary rate limit to a JSON 429" do
    github_search.to_return(status: 403, headers: { "X-RateLimit-Remaining" => "0" })

    get "/api/issues"

    expect(response).to have_http_status(:too_many_requests)
    expect(response.parsed_body).to include("error" => "rate_limited")
  end

  it "recognizes a secondary rate limit from GitHub's message" do
    github_search.to_return(status: 403, body: JSON.generate(message: "You have exceeded a secondary rate limit."))

    get "/api/issues"

    expect(response).to have_http_status(:too_many_requests)
    expect(response.parsed_body).to include("error" => "rate_limited")
  end

  it "maps a different GitHub failure to a JSON 502" do
    github_search.to_return(status: 403)

    get "/api/issues"

    expect(response).to have_http_status(:bad_gateway)
    expect(response.parsed_body).to include("error" => "github_unavailable")
  end

  it "maps a connection timeout to a JSON 502" do
    github_search.to_timeout

    get "/api/issues"

    expect(response).to have_http_status(:bad_gateway)
    expect(response.parsed_body).to include("error" => "github_unavailable")
  end
end
