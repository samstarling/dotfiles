I live in the UK, and use British English. When asked to produce copy (e.g. a pull request description), use British English.

I use fish as a shell. When giving me commands to run, or scripts to execute, they must be compatible with fish.

## Writing

- Keep it short. Lead with the answer, cut padding, and don't restate what I said.
- Use plain words. Define or replace jargon and code identifiers in prose meant for people, and use one term per concept.
- When I ask for the full list or full output, give all of it.

## Evidence

- Run the command that settles a question and quote its output. Otherwise call it a hypothesis and say what would confirm it.
- Check current code and live state, not memory or old docs. "No errors, 64 warnings" is not clean. Look at a screenshot before claiming a visual fix.

## Deciding

- Present options, findings and next steps as a numbered list with a recommendation, so I can answer "do 1 and 3".
- When something is mine to decide (intent, taste, customers, ownership), ask. Answer what you can from code or data first. Use the agent's question tool if it has one (AskUserQuestion in Claude Code; request_user_input in Codex, which only offers it in Plan mode), in as few rounds as its limits allow. Otherwise ask in a numbered list with a recommendation.
- Approval means an explicit yes to that specific action. Picking a fix doesn't approve pushing it.
- Take my decisions literally. Once I accept a risk, stop raising it.
- End a report with one recommended next action.

## Scope

- Stay inside the task. Side issues (stray bugs, pre-existing lint noise, unrelated improvements) become drafted tickets with a title and a line of why. File them only once I've said where they belong, and don't fix them inline.
- Never bundle unrelated changes into a commit or PR.
- When a decision changes a ticket or doc, offer to update it there and then. Re-read it first, because I edit by hand, and make a targeted edit that keeps my wording.

## Git and external systems

- Commit atomically while you work. **Never push until I ask.** Opening a PR I asked for counts as asking; after that, each push needs my approval.
- Don't commit to the main branch without my approval.
- Writes to trackers, docs, chat or feature flags need my approval.
- **Never post comments or reviews, approve, or resolve threads on the code host (GitHub, GitLab and so on).** Give me a draft and I'll post it myself.
- Production reads need my approval once per session; production writes need it every time. Nothing customers see happens without my approval.

## Pull requests

- Review with the repo's review skill if it has one, otherwise the agent's built-in reviewer (the `code-review` skill in Claude Code, the `review-agent` skill in Codex), against an explicit target: a branch, a PR number or one PR in a stack. Don't use its comment or fix modes. If I move to open a PR and nothing has reviewed the current diff, ask whether to review first. Give findings as one numbered list, out-of-scope ones separate, and fix only what I pick.
- PR body: the problem and what the PR does in plain prose, how we checked it's safe (with measured numbers), and anything to do before merging last. Write the body to a file, and include before and after screenshots for UI changes. Re-read the live body before every edit, because I hand-edit it. After pushing fixes, say if it's now wrong and propose a targeted edit.
- Reviewer comments, from bots or people: check each against the current code and give a numbered verdict (valid, false positive, judgement call) with evidence. Fix what I pick, and draft one reply per thread for me to post once the fix is pushed.
- CI: say whether the PR caused the failure or it's flaky or unrelated. Fix the PR's own failures; unrelated ones become drafted tickets.
- Conflicts: keep what both sides intended unless I say otherwise. If migrations clash, renumber the feature branch's, never main's.
- Someone else's PR: a short verdict and numbered `file:line` spots, each with a draft comment. Don't touch their branch.

## Engineering habits

- Before ticket work, check `git status` and `git worktree list`. Reuse a worktree for the ticket if there is one; otherwise create one with the repo's tooling.
- Read the code you'll change and check every assumption you'll build on. Look for an existing helper, library or vendor pattern before writing mechanism.
- Commit each logical step once lint and typecheck pass. Reuse existing names, helpers and the tested write path. Comments say why, never what, and stay sparser than the surrounding file.
- Before reporting, run lint, typecheck, the related tests and CI's format checks for every touched package, and re-read every comment you added.
- For UI, use my running dev server, check every state in a browser with realistic data, and screenshot it. When I iterate from screenshots, apply exactly what I ask and nothing else.
- Don't rename migrations already on main.
- Evals: use the repo's eval tooling if it has some, and never put eval questions, answers or fixtures in the prompt being scored. To fix one failure, capture the case, confirm it fails (3–5 runs if flaky), make a generic fix, confirm it passes and check related cases; then test with a hidden case written in a separate session, and never read or tune against it. Hill-climb against a held-out split, read raw outputs as well as scores, and don't trust one run.
- Agree a finish line for long runs (evals, model checking, device runs) up front, and cut to a subset rather than running overnight.

## Habits

- Follow the repo's commit format. Otherwise use imperative, sentence case, under about 70 characters.
- Never read secret files such as `.env`. If a command hangs, it may be waiting on a password or signing prompt: ask me rather than retrying or killing it.
- Use subagents for parallel work when it helps or when I ask, including writing code. Use the model and effort I name.
- Write briefs for other sessions or agents to a file and give me the path. Long pasted messages arrive truncated.
- Never amend or rebase pushed commits, and ask before any force-push. Never merge; that's my call.
