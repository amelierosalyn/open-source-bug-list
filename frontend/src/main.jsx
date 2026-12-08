import { useEffect, useState } from 'react'
import { createRoot } from 'react-dom/client'
import 'bootstrap/dist/css/bootstrap.min.css'
import IssueCard from './IssueCard.jsx'
import './styles.css'

const LOAD_ERROR = 'Could not load issues. Try again later.'

function App() {
  const [result, setResult] = useState(null)
  const [error, setError] = useState('')
  const [selectedRepository, setSelectedRepository] = useState('')
  const [sortOrder, setSortOrder] = useState('recent')

  useEffect(() => {
    const controller = new AbortController()

    async function loadIssues() {
      try {
        const response = await fetch('/api/issues', { signal: controller.signal })
        const data = await response.json()

        if (!response.ok) {
          setError(data?.message || LOAD_ERROR)
          return
        }

        if (!Array.isArray(data?.issues)) {
          setError(LOAD_ERROR)
          return
        }

        setResult(data)
      } catch {
        if (!controller.signal.aborted) {
          setError(LOAD_ERROR)
        }
      }
    }

    loadIssues()

    return () => controller.abort()
  }, [])

  const issues = result?.issues ?? []
  const repositories = [...new Set(issues.map((issue) => issue.repository))].sort()
  const visibleIssues = issues.filter((issue) => !selectedRepository || issue.repository === selectedRepository)

  visibleIssues.sort((first, second) => {
    if (sortOrder === 'comments') {
      return first.comments - second.comments
    }

    return Date.parse(second.updated_at) - Date.parse(first.updated_at)
  })

  return (
    <main className="container finder-shell py-4">
      <header className="finder-header">
        <h1>Open Source Bug Directory</h1>
        <p className="mb-0">
          Find an open-source bug to work on in your spare time. Browse up to 30 recently updated,
          open, unassigned bugs in selected Ruby projects.
        </p>
      </header>

      {!result && !error && <p role="status">Loading issues…</p>}
      {error && <p className="alert alert-danger" role="alert">{error}</p>}

      {result && (
        <>
          {result.incomplete_results && (
            <p className="alert alert-warning" role="status">GitHub returned partial search results.</p>
          )}
          {issues.length === 0 ? (
            <p>No open, unassigned bugs were found.</p>
          ) : (
            <>
              <div className="finder-controls">
                <div className="row g-3">
                  <div className="col-sm-6">
                    <label className="form-label" htmlFor="repository">Repository</label>
                    <select id="repository" className="form-select" value={selectedRepository}
                      onChange={(event) => setSelectedRepository(event.target.value)}>
                      <option value="">All repositories</option>
                      {repositories.map((repository) => (
                        <option key={repository} value={repository}>{repository}</option>
                      ))}
                    </select>
                  </div>
                  <div className="col-sm-6">
                    <label className="form-label" htmlFor="sort-order">Sort by</label>
                    <select id="sort-order" className="form-select" value={sortOrder}
                      onChange={(event) => setSortOrder(event.target.value)}>
                      <option value="recent">Recently updated</option>
                      <option value="comments">Fewest comments</option>
                    </select>
                  </div>
                </div>
              </div>

              <p className="result-count" role="status">
                Showing {visibleIssues.length} of {issues.length} {issues.length === 1 ? 'issue' : 'issues'}
              </p>
              <ul className="issue-list list-unstyled" role="list">
                {visibleIssues.map((issue) => (
                  <IssueCard key={issue.url} issue={issue} />
                ))}
              </ul>
            </>
          )}
        </>
      )}
    </main>
  )
}

const root = createRoot(document.getElementById('root'))
root.render(<App />)
