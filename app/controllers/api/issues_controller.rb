module Api
  class IssuesController < ApplicationController
    def index
      result = GithubClient.new.open_bugs
      render json: result
    rescue GithubClient::RateLimitError
      render json: { error: "rate_limited", message: "GitHub's rate limit was reached. Try again later." },
        status: :too_many_requests
    rescue GithubClient::Error
      render json: { error: "github_unavailable", message: "Could not load issues from GitHub. Try again later." },
        status: :bad_gateway
    end
  end
end
