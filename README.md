# Laurea Templates for Typst

Unofficial Typst templates for Laurea University of Applied Sciences (Finland), following Laurea's official Word templates. They aren't made or endorsed by Laurea.

| Package | Word template it follows | Docs |
|---------|--------------------------|------|
| [`laurea-thesis-unofficial`](https://typst.app/universe/package/laurea-thesis-unofficial) | `Thesis template.docx` | [README](packages/thesis/README.md) |
| [`laurea-report-unofficial`](https://typst.app/universe/package/laurea-report-unofficial) | `Long document template with logo.docx` (SFS 2487) | [README](packages/report/README.md) |

To use them, start from Typst Universe:

```bash
typst init @preview/laurea-thesis-unofficial:0.1.1 my-thesis
typst init @preview/laurea-report-unofficial:0.1.0 my-report
```

## Contributing

### Layout

```text
packages/
├── thesis/   # laurea-thesis-unofficial: the thesis template, plus the appendix
│             # module and citation style that the report package imports
└── report/   # laurea-report-unofficial: the long-report template
scripts/
├── check.sh    # compiles every starter, as from Universe and as a local install
└── install.sh  # installs the packages from this checkout as @local packages
```

Each package directory is exactly what goes to Typst Universe: `typst.toml`, `src/`, `template/`, `README.md`, `LICENSE` and `thumbnail.png`.

The report package imports `@preview/laurea-thesis-unofficial`. When you change what the thesis package exports, release a new thesis version first and then bump the import in `packages/report/src/`.

### Testing changes

```bash
bash scripts/check.sh
```

The check places both packages in a temporary `@preview` cache, scaffolds every starter with `typst init` and compiles it. It then does the same from a local install. CI runs it on every push.

### Local install

To try unreleased changes in your own documents, install the packages from this checkout as `@local` packages (Linux and macOS):

```bash
git clone https://github.com/Snoozyman/laurea-templates.git
cd laurea-templates
less scripts/install.sh   # read a downloaded script before you run it
bash scripts/install.sh   # or: bash scripts/install.sh thesis
```

The script copies the packages to Typst's local package directory (`~/.local/share/typst/packages/local/` on Linux, `~/Library/Application Support/typst/packages/local/` on macOS) and rewrites their `@preview` imports to `@local`. Then use `typst init @local/laurea-thesis-unofficial:0.1.1 my-thesis`, or import `@local/...` in your document. Re-run the script after pulling, and remove the packages with `--uninstall`.

### Releasing

Tag the package's version as `thesis-v0.1.1` or `report-v0.1.0`. The release workflow checks that the tag matches the package's `typst.toml` and attaches a zip of that package directory to a GitHub release.

## License

Each package is licensed under `MIT AND MIT-0`; see its `LICENSE`. The thesis package's citation styles, `laurea-harvard.csl` and `laurea-harvard-fi.csl`, are under CC BY-SA 3.0 instead; the thesis README has the details. The Laurea logos in the packages are Laurea's and are not covered by these licenses.
