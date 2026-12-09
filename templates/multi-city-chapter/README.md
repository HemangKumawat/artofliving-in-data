# Art of Living — Multi-City Chapter Template (1 Repo for All Cities)

Instead of spinning up 25+ separate GitHub organizations for individual city chapters, every city lives as one clean entry inside `cities.json` and shares one accessible, mobile-friendly design system (`tokens.css`).

## Add a New City in 2 Minutes (1 Pull Request)

1. Edit `cities.json` and append one city block (`slug`, `city`, `country`, `language`, `headline`, `tagline`, `consultation_url`, `courses_url`, `followup_schedule`, `highlights`).
2. Preview locally: `python3 -m http.server 9999` → open `http://127.0.0.1:9999/templates/multi-city-chapter/?city=<your-slug>`.
3. Open a PR. Any design, accessibility, or safety-link improvement to `tokens.css` or `index.html` immediately upgrades every city worldwide.
