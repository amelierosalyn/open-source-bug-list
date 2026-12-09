module Api
  class IssuesController < ApplicationController
    def index
      result = GithubClient.new(permitted_params).open_bugs
      render json: result
    rescue GithubClient::RateLimitError
      render json: { error: "rate_limited", message: "GitHub's rate limit was reached. Try again later." },
             status: :too_many_requests
    rescue GithubClient::ValidationError => e
      render json: { error: e.error_code, message: e.message },
             status: :bad_request
    rescue GithubClient::Error
      render json: { error: "github_unavailable", message: "Could not load issues from GitHub. Try again later." },
             status: :bad_gateway
    end

    private

    def permitted_params
      params.permit(*GithubClient::VALID_PARAMS.keys).to_h.symbolize_keys
    end
  end
end
