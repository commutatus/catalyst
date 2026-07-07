const fs = require("fs");

module.exports = async (github, context) => {
  const railsVersion = process.env.RAILS_VERSION;
  const marker = `<!-- coverage-comment-rails-${railsVersion} -->`;
  const coveragePath = "./coverage/.last_run.json";

  let coverageText = "Coverage data not available.";
  if (fs.existsSync(coveragePath)) {
    const raw = fs.readFileSync(coveragePath, "utf8");
    const data = JSON.parse(raw);
    const percent = data?.result?.line;
    if (typeof percent === "number") {
      coverageText = `Line coverage: **${percent.toFixed(2)}%**`;
    } else {
      coverageText = "Coverage data could not be parsed.";
    }
  }

  const runUrl = `https://github.com/${context.repo.owner}/${context.repo.repo}/actions/runs/${context.runId}`;
  const artifactLink = `Download the full HTML report from the [workflow artifacts](${runUrl}).`;

  const body = `## Code Coverage Report (Rails ${railsVersion})\n\n<details>\n<summary>Coverage</summary>\n\n${coverageText}\n\n${artifactLink}\n\n</details>\n\n${marker}`;

  const { data: comments } = await github.rest.issues.listComments({
    owner: context.repo.owner,
    repo: context.repo.repo,
    issue_number: context.issue.number,
  });

  const existingComment = comments.find((comment) =>
    comment.body.includes(marker),
  );

  if (existingComment) {
    await github.rest.issues.updateComment({
      owner: context.repo.owner,
      repo: context.repo.repo,
      comment_id: existingComment.id,
      body,
    });
  } else {
    await github.rest.issues.createComment({
      owner: context.repo.owner,
      repo: context.repo.repo,
      issue_number: context.issue.number,
      body,
    });
  }
};
