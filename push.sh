#!/bin/bash
# One-shot: create a GitHub repo and push this folder so the cloud build runs.
# Requirements: GitHub CLI (gh). If missing:  brew install gh   then:  gh auth login
set -e
cd "$(dirname "$0")"
git init -b main
git add .
git commit -m "Gravity Flip - Playdate port (faithful) + cloud build"
gh repo create gravity-flip-playdate --public --source=. --push
echo ""
echo "Done. Now open the repo on github.com -> Actions tab."
echo "When the build is green: open it -> Artifacts -> download 'GravityFlip-pdx' -> unzip -> GravityFlip.pdx"
