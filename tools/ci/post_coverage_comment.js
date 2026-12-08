const fs = require('fs');

const MARKER = '<!-- bandastation-coverage-report -->';
const MAX_COMMENT_CHARS = 60000;

async function postCoverageComment({ github, context, core, dir = 'coverage-out' }) {
  const prNumberPath = `${dir}/pr_number.txt`;
  const reportPath = `${dir}/coverage_report.md`;

  if (!fs.existsSync(prNumberPath) || !fs.existsSync(reportPath)) {
    core.info('Coverage report files not found; skipping comment.');
    return;
  }

  const rawPr = fs.readFileSync(prNumberPath, 'utf8').trim();
  if (!/^\d+$/.test(rawPr)) {
    core.setFailed(`Invalid PR number in artifact: ${rawPr}`);
    return;
  }

  const issue_number = Number(rawPr);
  const rawBody = fs.readFileSync(reportPath, 'utf8');
  if (!rawBody.includes(MARKER)) {
    core.setFailed('Coverage report missing expected marker.');
    return;
  }

  const body =
    rawBody.length > MAX_COMMENT_CHARS
      ? rawBody.slice(0, MAX_COMMENT_CHARS - 200) +
        '\n\n... *(отчёт обрезан из-за лимита комментариев GitHub; полная версия доступна в артефакте `pr-coverage-report`)*\n'
      : rawBody;

  const { owner, repo } = context.repo;
  const runSuiteId = context.payload.workflow_run?.check_suite_node_id;
  const runHeadSha = context.payload.workflow_run?.head_sha;

  const verification = await github.graphql(
    `query($owner:String!, $repo:String!, $prNumber:Int!) {
      repository(owner: $owner, name: $repo) {
        pullRequest(number: $prNumber) {
          headRefOid
          commits(last: 1) {
            nodes {
              commit {
                checkSuites(first: 20) {
                  nodes { id }
                }
              }
            }
          }
        }
      }
    }`,
    { owner, repo, prNumber: issue_number }
  );

  const pr = verification.repository?.pullRequest;
  const suites = pr?.commits?.nodes?.[0]?.commit?.checkSuites?.nodes ?? [];
  const suiteMatches = Boolean(runSuiteId) && suites.some(({ id }) => id === runSuiteId);
  const headMatches = Boolean(runHeadSha) && pr?.headRefOid === runHeadSha;

  if (!suiteMatches || !headMatches) {
    core.info(
      `Skipping comment for PR #${issue_number}: check suite or head SHA mismatch with triggering workflow_run.`
    );
    return;
  }

  const comments = await github.paginate(github.rest.issues.listComments, {
    owner,
    repo,
    issue_number,
    per_page: 100,
  });

  const existing = comments.find(
    (c) => c.user?.type === 'Bot' && typeof c.body === 'string' && c.body.includes(MARKER)
  );

  if (existing) {
    await github.rest.issues.updateComment({ owner, repo, comment_id: existing.id, body });
    core.info(`Updated coverage comment #${existing.id} on PR #${issue_number}.`);
  } else {
    await github.rest.issues.createComment({ owner, repo, issue_number, body });
    core.info(`Created coverage comment on PR #${issue_number}.`);
  }
}

module.exports = { postCoverageComment };
