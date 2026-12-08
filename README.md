# Open Source Bug Directory

Open Source Bug Directory helps developers with time to spare find a bug to investigate and fix in a popular Ruby project. It shows up to 30 recently updated, open, unassigned issues with the bug label used by each project. Filter by repository, sort by recent activity or fewest comments, and read the issue discussion on GitHub to judge whether it fits the time you have.

## Featured projects

- **Puma** is the default web server for Rails and also runs this app. Its issues are a starting point for developers interested in how Ruby web apps serve requests. [Puma](https://github.com/puma/puma#rails)
- **RuboCop** is a Ruby linter and formatter. Its issues are a starting point for developers interested in how Ruby code is analyzed, formatted, and autocorrected. [RuboCop](https://github.com/rubocop/rubocop#rubocop)
- **Devise** provides authentication for Rails applications. Its issues are a starting point for developers interested in authentication behavior and Rails integration. [Devise](https://github.com/heartcombo/devise)

## Run locally

Use Ruby 4.0.5 with Bundler, plus Node.js 22.12 or newer with npm. The app uses Rails 8.1, React, Vite, and Bootstrap CSS. It reads public GitHub data, so setup requires neither a database nor a GitHub token.

From the project root, install the dependencies, build the frontend, and start Rails.

```sh
bundle install
npm --prefix frontend ci
npm --prefix frontend run build
bin/rails server
```

Open [http://localhost:3000](http://localhost:3000). Rails redirects to `/bug-directory/` and serves the files Vite wrote into `public/bug-directory`. Rebuild after changing the frontend source to update this version of the page.

For frontend development, keep Rails running and start Vite in a second terminal.

```sh
npm --prefix frontend run dev
```

Open the URL Vite prints, usually [http://localhost:5173](http://localhost:5173). Vite updates the page as you edit and forwards `/api` requests to Rails on port 3000.

## How it works

- Rails routes `GET /api/issues` to the issues controller. The GitHub client uses Ruby's `Net::HTTP` to fetch a page from GitHub's public issue search. `GithubClient::BUG_LABELS` pairs each repository with its label, and GitHub's advanced search combines the pairs into one request. [Issues controller](app/controllers/api/issues_controller.rb) · [GitHub client](app/services/github_client.rb)
- The React page fetches the API when it opens. React state stores the result, any error, and the user's filter and sort choices. The page computes the visible list from the fetched results on each render, so changing either control makes no additional requests. [React page](frontend/src/main.jsx)
- Filtering and sorting apply to the returned page of up to 30 matches. The repository dropdown lists projects represented on that page. If GitHub reports that its search stopped early, the page displays a partial-results notice.

### API responses

```sh
curl -i http://localhost:3000/api/issues
```

| Status | Response |
| --- | --- |
| `200 OK` | `issues` and `incomplete_results`. Each issue has `repository`, `title`, `labels`, `updated_at`, `comments`, and `url`. An empty search returns an empty `issues` array. |
| `429 Too Many Requests` | `error: "rate_limited"` and a display message. The public GitHub search is subject to GitHub's quota. |
| `502 Bad Gateway` | `error: "github_unavailable"` and a display message. This covers other upstream failures, such as a connection timeout. |

`incomplete_results` is GitHub's flag for a search that returned partial matches. Hitting the 30-item page limit by itself leaves that flag unchanged.

## Tests

```sh
bundle exec rspec --format documentation
```

The five RSpec request examples cover a successful response, primary and secondary rate limits, an ordinary `403`, and a connection timeout. WebMock simulates GitHub's responses at the HTTP boundary, so the specs run without network access. [Request specs](spec/requests/issues_api_spec.rb)
