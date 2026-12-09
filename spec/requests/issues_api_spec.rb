require 'rails_helper'

RSpec.describe 'Issues API', type: :request do
  let(:issues_api_url) { '/api/issues' }
  let(:github_sort) { 'updated' }
  let(:github_order) { 'desc' }
  let(:empty_search_result) { JSON.generate(items: [], incomplete_results: false) }

  let(:github_search) do
    stub_request(:get, 'https://api.github.com/search/issues').with(query: {
                                                                      'q' => 'is:issue is:open no:assignee ((repo:puma/puma label:bug) OR ' \
                                                                        '(repo:rubocop/rubocop label:bug) OR (repo:heartcombo/devise label:Bug))',
                                                                      'sort' => github_sort,
                                                                      'order' => github_order,
                                                                      'per_page' => '30',
                                                                      'advanced_search' => 'true'
                                                                    })
  end

  it "returns issue fields and GitHub's search status" do
    github_issue = {
      repository_url: 'https://api.github.com/repos/heartcombo/devise',
      title: 'Example bug',
      labels: [ { name: 'Bug' } ],
      updated_at: '2026-11-01T12:00:00Z',
      comments: 3,
      html_url: 'https://github.com/heartcombo/devise/issues/1'
    }
    github_search.to_return(body: JSON.generate(items: [ github_issue ], incomplete_results: true))

    get issues_api_url

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to eq({
                                         'issues' => [ {
                                           'repository' => 'heartcombo/devise',
                                           'title' => 'Example bug',
                                           'labels' => [ 'Bug' ],
                                           'updated_at' => '2026-11-01T12:00:00Z',
                                           'comments' => 3,
                                           'url' => 'https://github.com/heartcombo/devise/issues/1'
                                         } ],
                                         'incomplete_results' => true
                                       })
  end

  it "maps GitHub's primary rate limit to a JSON 429" do
    github_search.to_return(status: 403, headers: { 'X-RateLimit-Remaining' => '0' })

    get issues_api_url

    expect(response).to have_http_status(:too_many_requests)
    expect(response.parsed_body).to include('error' => 'rate_limited')
  end

  it "recognizes a secondary rate limit from GitHub's message" do
    github_search.to_return(status: 403, body: JSON.generate(message: 'You have exceeded a secondary rate limit.'))

    get issues_api_url

    expect(response).to have_http_status(:too_many_requests)
    expect(response.parsed_body).to include('error' => 'rate_limited')
  end

  it 'maps a different GitHub failure to a JSON 502' do
    github_search.to_return(status: 403)

    get issues_api_url

    expect(response).to have_http_status(:bad_gateway)
    expect(response.parsed_body).to include('error' => 'github_unavailable')
  end

  it 'maps a connection timeout to a JSON 502' do
    github_search.to_timeout

    get issues_api_url

    expect(response).to have_http_status(:bad_gateway)
    expect(response.parsed_body).to include('error' => 'github_unavailable')
  end

  it 'ignores an unrelated query parameter' do
    github_search.to_return(body: empty_search_result)

    get issues_api_url, params: { invalid_param: 'value' }

    expect(response).to have_http_status(:ok)
    expect(github_search).to have_been_requested.once
  end

  it 'uses the default sort when sort is omitted' do
    github_search.to_return(body: empty_search_result)

    get issues_api_url

    expect(response).to have_http_status(:ok)
    expect(github_search).to have_been_requested.once
  end

  it 'uses the default GitHub sort for sort=recent' do
    github_search.to_return(body: empty_search_result)

    get issues_api_url, params: { sort: 'recent' }

    expect(response).to have_http_status(:ok)
    expect(github_search).to have_been_requested.once
  end

  context 'when sort=comments' do
    let(:github_sort) { 'comments' }
    let(:github_order) { 'asc' }

    it 'asks GitHub to return the least-commented issues first' do
      github_search.to_return(body: empty_search_result)

      get issues_api_url, params: { sort: 'comments' }

      expect(response).to have_http_status(:ok)
      expect(github_search).to have_been_requested.once
    end
  end

  context 'when sort is invalid' do
    let(:github_request) { a_request(:get, %r{\Ahttps://api\.github\.com/search/issues(?:\?|\z)}) }

    it 'rejects an unsupported sort without contacting GitHub' do
      get issues_api_url, params: { sort: 'invalid_sort' }

      expect(response).to have_http_status(:bad_request)
      expect(response.parsed_body).to include('error' => 'invalid_sort')
      expect(response.parsed_body.fetch('message')).not_to be_empty
      expect(github_request).not_to have_been_made
    end

    it 'rejects an empty sort without contacting GitHub' do
      get issues_api_url, params: { sort: '' }

      expect(response).to have_http_status(:bad_request)
      expect(response.parsed_body).to include('error' => 'invalid_sort')
      expect(response.parsed_body.fetch('message')).not_to be_empty
      expect(github_request).not_to have_been_made
    end
  end
end
