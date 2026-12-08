export default function IssueCard({ issue }) {
  const updatedDate = new Date(issue.updated_at).toLocaleDateString(undefined, { dateStyle: 'medium' })

  return (
    <li className="issue-card">
      <div>
        <p className="issue-repository">{issue.repository}</p>
        <h2 className="issue-title"><a href={issue.url}>{issue.title}</a></h2>
        {issue.labels.length > 0 && (
          <ul className="issue-labels list-unstyled" aria-label="Issue labels" role="list">
            {issue.labels.map((label) => (
              <li className="issue-label" key={label}>{label}</li>
            ))}
          </ul>
        )}
      </div>

      <div className="issue-meta">
        <p>{issue.comments} {issue.comments === 1 ? 'comment' : 'comments'}</p>
        <p>Updated <time dateTime={issue.updated_at}>{updatedDate}</time></p>
      </div>
    </li>
  )
}
