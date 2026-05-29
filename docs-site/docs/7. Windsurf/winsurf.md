git rm -rf .windsurf/
brew tap commutatus/tools https://github.com/commutatus/homebrew-tools
brew install cm-tools
cd [repo-path]
rm .github/workflows/sync-windsurf-config.yml
cm-tools windsurf-sync -p rails
add changes, commit changes, raise PR