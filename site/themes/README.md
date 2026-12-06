# Themes

`hugo-book/` is a copy of [hugo-book](https://github.com/alex-shpak/hugo-book) (MIT, see its
`LICENSE`), without its `exampleSite/`, `images/`, `.github/` and `.gitignore`:

- commit `fb4c9f48c5a3b37005b9cca573347ff8dcef95de` (2026-11-25, v0.16.0 and seven commits)

Don't edit the copy. To change one of its templates, put a file at the same path under
`site/layouts/`, which Hugo uses before the theme's; styles go in `site/assets/_custom.scss`.

To update it, replace the folder with a newer commit and change the commit above:

```bash
git clone https://github.com/alex-shpak/hugo-book /tmp/hugo-book
git -C /tmp/hugo-book archive --format=tar <commit> -- . \
  ':!exampleSite' ':!images' ':!.github' ':!.gitignore' > /tmp/hugo-book.tar
rm -r site/themes/hugo-book && mkdir site/themes/hugo-book
tar -xf /tmp/hugo-book.tar -C site/themes/hugo-book
hugo server --source site   # check the documentation still looks right
```

Check the theme's `min_version` in `theme.toml` against the Hugo version pinned in
`.github/workflows/pages.yml`.
