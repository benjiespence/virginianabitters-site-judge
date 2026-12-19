# Site Judge

An LLM-as-judge evaluation tool that scores the pages of a small-business website, built for my cocktail bitters business, [virginiana Bitters](https://www.virginianabitters.com) ([site code](https://github.com/benjiespence/virginiana-bitters-site)).

It runs as a Claude artifact: page code calls Claude through the artifact runtime, so it uses my Claude plan with no API key.

## What it does

- **AI judge:** Claude scores each page from 1 to 5 on five criteria: Marketing, Teaching, Next step, Voice, and Accuracy & trust. It first states the page's purpose and judges against it, and can mark a criterion n/a when it doesn't fit the page.
- **Evidence, verified:** every score comes with an exact quote from the page, which the tool matches against the page text. Suggestions must say which existing text they're about, and that is verified too, which catches made-up details.
- **Code checks (no AI):** brand rules such as the lowercase brand name, first-person singular voice, no health claims, full product names, the Oxford comma, and a next-step link on every page.
- **AI plus code for the hard cases:** the judge also lists missing Oxford commas; the tool drops candidates that can't be real (no comma, or the serial comma is already there).
- **Test a rewrite:** edit a page's text in the tool and judge just that page before changing the real site.
- **Run history and an issues report:** each full run is logged, and a plain-text report of every possible issue can be copied into Claude Code to work through the fixes.

## Files

| File | What it is |
|---|---|
| `index.html` | The tool: rubric, prompt, checks, and UI |
| `snapshot.json` | The site's visible page text and links, captured for judging (artifacts can't fetch other sites) |
| `build-snapshot.ps1` | Rebuilds `snapshot.json` from the website's source files and the live inventory sheet |

## What I learned

- Score movement from 68 to 76 came from two sources: real site fixes (a health claim, missing Oxford commas, unclear wording) and fixing the judge itself.
- The judge needs to see what visitors see. Stripping links and dynamic content made it ask for things that already existed.
- Judges make things up. Verifying quotes against the source text catches it; trusting the suggestions blindly doesn't.
- Regex checks and LLM checks fail in different ways. A strict regex missed lists with "#" in product names, while the LLM flagged lists that were already correct. Combining them, with code filtering the LLM's output, worked best.

## Built with

Built with [Claude Code](https://claude.com/claude-code).

## License

MIT
