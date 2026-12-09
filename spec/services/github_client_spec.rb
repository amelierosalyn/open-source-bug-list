require 'webmock/rspec'
require_relative '../../app/services/github_client'

RSpec.describe GithubClient do
  let(:search_request) do
    stub_request(:get, %r{\Ahttps://api\.github\.com/search/issues\?})
  end
  let(:empty_results) { JSON.generate(items: [], incomplete_results: false) }

  describe '#initialize' do
    it 'accepts omitted options' do
      expect(described_class.new.options).to eq({})
    end

    it 'rejects an unsupported option name' do
      expect { described_class.new(unknown: 'value') }
        .to raise_error(described_class::ValidationError, /Invalid parameter 'unknown'/) { |error|
          expect(error.error_code).to eq('invalid_parameter')
        }
    end

    [ 'oldest', '', [ 'comments' ] ].each do |sort|
      it "rejects #{sort.inspect} as a sort value" do
        expect { described_class.new(sort: sort) }
          .to raise_error(described_class::ValidationError, /Invalid value for parameter 'sort'/) { |error|
            expect(error.error_code).to eq('invalid_sort')
          }
      end
    end
  end

  describe '#open_bugs' do
    subject(:open_bugs) { described_class.new.open_bugs }

    it 'pairs each repository with its label and quotes labels containing spaces' do
      stub_const('GithubClient::BUG_LABELS', {
                   'example/server' => 'bug',
                   'example/tool' => 'confirmed bug'
                 })
      search_request.with(
        query: {
          'q' => 'is:issue is:open no:assignee ((repo:example/server label:bug) OR (repo:example/tool label:"confirmed bug"))',
          'sort' => 'updated',
          'order' => 'desc',
          'per_page' => '30',
          'advanced_search' => 'true'
        },
        headers: {
          'Accept' => 'application/vnd.github+json',
          'X-GitHub-Api-Version' => '2026-03-10'
        }
      ).to_return(body: empty_results)

      expect(open_bugs).to eq(issues: [], incomplete_results: false)
      expect(search_request).to have_been_requested.once
    end

    {
      'recent' => { 'sort' => 'updated', 'order' => 'desc' },
      'comments' => { 'sort' => 'comments', 'order' => 'asc' }
    }.each do |sort, github_query|
      it "sends the expected GitHub sort and order for sort=#{sort}" do
        search_request.with(query: hash_including(github_query)).to_return(body: empty_results)

        described_class.new(sort: sort).open_bugs

        expect(search_request).to have_been_requested.once
      end
    end

    it 'returns the issue fields used by the app and preserves the partial-results flag' do
      github_issue = {
        repository_url: 'https://api.github.com/repos/puma/puma',
        title: 'Example bug',
        labels: [ { name: 'bug' }, { name: 'help wanted' } ],
        updated_at: '2026-11-01T12:00:00Z',
        comments: 3,
        html_url: 'https://github.com/puma/puma/issues/1',
        body: 'Extra GitHub content'
      }
      search_request.to_return(body: JSON.generate(items: [ github_issue ], incomplete_results: true))

      expect(open_bugs).to eq(
        issues: [ {
          repository: 'puma/puma',
          title: 'Example bug',
          labels: [ 'bug', 'help wanted' ],
          updated_at: '2026-11-01T12:00:00Z',
          comments: 3,
          url: 'https://github.com/puma/puma/issues/1'
        } ],
        incomplete_results: true
      )
    end

    {
      'a 429' => { status: 429 },
      'a 403 with an exhausted quota' => { status: 403, headers: { 'X-RateLimit-Remaining' => '0' } },
      'a 403 with Retry-After' => { status: 403, headers: { 'Retry-After' => '60' } },
      'a 403 with a secondary rate-limit message' => { status: 403,
                                                       body: '{"message":"You exceeded a secondary rate limit."}' }
    }.each do |description, response|
      it "recognizes #{description} as a rate limit" do
        search_request.to_return(response)

        expect { open_bugs }.to raise_error(described_class::RateLimitError)
      end
    end

    {
      'a 403 without a rate-limit signal' => { status: 403, headers: { 'X-RateLimit-Remaining' => '5' } },
      'a 503 with Retry-After' => { status: 503, headers: { 'Retry-After' => '60' } }
    }.each do |description, response|
      it "treats #{description} as a general error" do
        search_request.to_return(response)

        expect do
          open_bugs
        end.to raise_error(described_class::Error, "GitHub returned HTTP #{response.fetch(:status)}") { |error|
                 expect(error).to be_an_instance_of(described_class::Error)
               }
      end
    end

    it 'wraps a connection timeout in a client error' do
      search_request.to_timeout

      expect { open_bugs }.to raise_error(described_class::Error) { |error|
        expect(error.cause).to be_a(Net::OpenTimeout)
      }
    end

    {
      'invalid JSON' => [ 'not JSON', JSON::ParserError ],
      'a missing issue field' => [ '{"items":[{}],"incomplete_results":false}', KeyError ]
    }.each do |description, (body, cause)|
      it "wraps #{description} in a client error" do
        search_request.to_return(body: body)

        expect { open_bugs }.to raise_error(described_class::Error) { |error|
          expect(error.cause).to be_a(cause)
        }
      end
    end

    it 'rejects a response without an issue list' do
      search_request.to_return(body: JSON.generate(incomplete_results: false))

      expect { open_bugs }
        .to raise_error(described_class::Error, 'GitHub response did not contain an issue list')
    end
  end
end
