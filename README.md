# Open Source Bug Directory

The idea behind this application is to fetch a list of open issues from popular projects on GitHub that are labelled as bugs. This allows a developer looking to contribute to the project to browse current issues and find one that they can work on.

## Stack
- Ruby 4.0.5
- Rails 8.1
- React 18.2

The backend of the application is built with Rails and serves an API endpoint at `GET /api/issues`. This endpoint fetches a list of up to 30 open issues from GitHub's public issue search, filtered by the bug label for each featured project as defined by the application.

The frontend is a simple React application that fetches the issues from the backend API and displays them in a list. Users can filter the issues by repository and sort them by recent activity or fewest comments. The frontend also handles errors returned by the API and displays appropriate messages to the user.

## Featured projects

Currently the application fetches issues from the following Ruby projects, but more can be added in the future (doesn't have to be just Ruby!):

- **[Puma](https://github.com/puma/puma/issues)** - the default web server for Rails 
- **[RuboCop](https://github.com/rubocop/rubocop/issues)** - a popular Ruby linter and formatter 
- **[Devise](https://github.com/plataformatec/devise/issues)** - provides authentication for Rails applications

## How to run

To run the application locally, you will need to have Ruby 4.0.5 and Node.js 22.12 or newer installed on your machine. The application uses Rails 8.1, React, Vite, and Bootstrap CSS.

To get started, clone the repository and install the dependencies:

```sh
bundle install
npm --prefix frontend ci
npm --prefix frontend run build
bin/rails server
``` 

Navigate to [http://localhost:3000](http://localhost:3000) in your browser. Rails will redirect you to `/bug-directory/` and serve the frontend (stored in `public/bug-directory`). If you make changes to the frontend source, you will need to rebuild the frontend to see the changes reflected in the application.

To run the frontend in development mode, keep Rails running and start Vite in a second terminal:

```sh
npm --prefix frontend run dev
```

Navigate to the URL printed by Vite (usually [http://localhost:5173](http://localhost:5173)). Vite will update the page as you edit and forward `/api/issues` requests to Rails on port 3000.

## Running tests

To run the tests, use the following command:

```sh
bundle exec rspec --format documentation
```

## Questions and limitations
### Why only list bugs?

Bugs are usually well-defined and include steps to reproduce the issue - this makes a good starting point for a developer looking to contribute to a project. The issues are also usually small enough to be fixed in a short amount of time, which is ideal for someone looking to make a small contribution.

### Why only list issues from a few projects?
The application currently only fetches issues from a few popular Ruby projects, but more can be added in the future. The goal is to provide a simple list of issues that are likely to be good starting points for developers looking to contribute to open source projects. At the moment Ruby projects are listed but the application can list issues from any project as long as it uses a recognised "bug" label - the label can be added to the `GithubClient::BUG_LABELS` constant in `app/services/github_client.rb`. The application will then fetch issues from that project and display them in the list.

### How does the application handle rate limiting?
The application uses GitHub's public issue search API, which is subject to rate limiting. If the rate limit is exceeded, the application will display an error message to users and stop fetching issues.

### How does the application handle errors?
The application handles errors in the backend and frontend. The backend will return an appropriate error message to the frontend if there is an error fetching issues from GitHub. The frontend will then display the error message to users.

### How does the application handle filtering and sorting?
The application allows users to filter the list of issues by repository and sort them by recent activity or fewest comments. The filtering and sorting is done on the frontend, so no additional requests are made to the backend when the user changes the filter or sort options. The backend does support sorting by recent activity or fewest comments, but the frontend does not currently use this functionality.

### Why only sort by recent activity or fewest comments?
The application currently only supports sorting by recent activity or fewest comments, but more sorting options can be added in the future. The goal is to provide a simple list of issues that are likely to be good starting points for potential contributors - sorting by recent activity allows developers to find issues that are currently being worked on or have been recently updated, while sorting by fewest comments allows developers to find issues that are likely to be less complex and easier to fix.

### Why not use a database or GitHub token?
The application does not use a database or GitHub token because it only fetches public data from GitHub's public issue search API which does not require authentication. The application is designed to be simple and lightweight, and does not require any additional setup or configuration.

### What about pagination?
The application currently only fetches a single page of up to 30 issues from GitHub's public issue search API - 30 was considered a reasonable limit for a simple list of recent issues. At the moment, if there are more than 30 issues that match the search criteria, the application will display a message indicating that there are more issues available on GitHub. The application does not currently support pagination, but this could be added in the future if required.