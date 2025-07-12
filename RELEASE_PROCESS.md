# CM Admin Gem Release Process

This document explains the automated release workflow for the CM Admin gem, which handles version bumping, changelog generation, GitHub release creation, and gem publishing to CM Gems.

## Overview

The release process is split into two separate workflows:

1. **Raise Release PR** - Creates a PR with version bump changes
2. **Release on Merge** - Triggered when the release PR is merged

This approach respects branch protection rules on the main branch while providing a streamlined release process.

## How It Works

### Step 1: Raise a Release PR

To start the release process, trigger the "Raise Release PR" workflow from the GitHub Actions tab:

1. Select the "Raise Release PR" workflow
2. Click "Run workflow"
3. Select the bump type (patch/minor/major)
4. Click "Run workflow" again

This will:
- Create a new branch with a timestamped name
- Update the gem version according to your selection
- Update Gemfile.lock
- Create a PR for review

### Step 2: Review and Merge the PR

Review the PR through normal GitHub processes:
- Code review
- CI checks
- Approvals based on your branch protection rules

Once approved, merge the PR to main.

### Step 3: Automatic Release

When the PR is merged, the "Release on Merge" workflow automatically:
- Creates and pushes a git tag for the new version
- Generates a changelog from PR descriptions
- Creates a GitHub release with the changelog
- Builds and publishes the gem to CM Gems

## Changelog Generation

The changelog is automatically generated from PR descriptions. To ensure your changes appear in the changelog:

1. Include a `## Changelog` section in your PR description
2. Add meaningful notes under this section
3. Use Markdown formatting for better readability

Example PR description:
```markdown
This PR adds new bulk action features.

## Changelog
- Added support for async bulk actions
- Improved error handling for bulk operations
- Fixed UI issues in the bulk action modal
```

The changelog generator will extract this section and include it in the release notes.

## Requirements

For this workflow to function properly:

1. **Repository Variables**:
   - `CM_GEMS_PASSWORD` - Authentication for CM Gems
   - `CM_GEMS_HOST` - CM Gems host URL

2. **Upload Script**:
   - Ensure `upload.sh` is present and has execute permissions (CM Gems)

3. **GitHub Permissions**:
   - Workflow needs `contents: write` permission for creating tags and releases
   - Workflow needs `id-token: write` permission for gem publishing

## Troubleshooting

**Release Not Happening After Merge**:
- Check that the PR branch name starts with `bump-version-`
- Verify the PR was merged (not just closed)
- Check workflow logs for specific errors

## Manual Intervention

If the automated workflow fails, you can still perform these steps manually:

1. Create a branch and update version in `lib/cm_admin/version.rb`
2. Update dependencies with `bundle install`
3. Commit changes and create a PR
4. After merge, manually create a tag, GitHub release, and publish the gem

## Future Improvements

1. Adding PMs to review and approve release PRs
2. Notification of release PRs via Email or Slack
3. If branch follows Clickup task IDs, we can mark the task as completed
