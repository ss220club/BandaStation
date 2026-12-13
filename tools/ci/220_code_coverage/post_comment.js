const fs = require('fs');

const MARKER = '<!-- bandastation-coverage-report -->';
const REPORT_PATH = 'coverage-out/coverage_report.md';

module.exports = async function postCoverageComment({ github, context }) {
  const report = fs.readFileSync(REPORT_PATH, 'utf8').trim();
  if (!report) {
    return;
  }

  const { owner, repo } = context.repo;
  const run = context.payload.workflow_run;
  const headOwner = run?.head_repository?.owner?.login;
  if (!headOwner || !run?.head_branch || !run?.head_sha) {
    return;
  }

  const { data: prs } = await github.rest.pulls.list({
    owner,
    repo,
    state: 'open',
    head: `${headOwner}:${run.head_branch}`,
  });
  const pr = prs.find((p) => p.head.sha === run.head_sha);
  if (!pr) {
    return;
  }

  const comments = await github.paginate(github.rest.issues.listComments, {
    owner,
    repo,
    issue_number: pr.number,
    per_page: 100,
  });
  const existing = comments.find(
    (c) => c.user?.login === 'github-actions[bot]' && c.body?.startsWith(MARKER),
  );

  const body = `${MARKER}\n${report}\n`;
  if (existing) {
    await github.rest.issues.updateComment({ owner, repo, comment_id: existing.id, body });
  } else {
    await github.rest.issues.createComment({ owner, repo, issue_number: pr.number, body });
  }
};
