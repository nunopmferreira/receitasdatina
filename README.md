# Receitas da Tina

**Site:** https://nunopmferreira.github.io/receitas-da-tina/

Static recipe site for GitHub Pages, built from the Nextcloud Cookbook folder
(`../Recipes`, one sub-folder per recipe with a `recipe.json`).

- Left menu: categories (plus search).
- Cards with a photo; click a card to open the recipe.
- Recipe page: ingredient quantities can be multiplied ½, ×1, ×2, ×3.

No build tools are needed to serve it: `index.html`, `style.css`, `app.js` and
`data/recipes.json` are plain files.

## Update the recipes

After adding or editing recipes in the Cookbook folder:

```bash
ruby tools/find_photos.rb ../Recipes   # only searches photos for new recipes
ruby tools/build.rb ../Recipes         # regenerates data/recipes.json
```

Then commit and push.

## Photos

Recipes have no photos of their own, so `tools/find_photos.rb` picks an
illustrative, freely licensed photo from [Wikimedia Commons](https://commons.wikimedia.org)
and stores it with its author and licence in `data/photos.json` (credited on
each recipe page). The photos are linked, not copied into this repository.

To use a specific picture, find it on Commons and copy its page title:

```bash
ruby tools/set_photo.rb "Bolo de laranja (Céu)" "File:Orange cake.jpg"
ruby tools/build.rb ../Recipes
```

The replaced picture goes into `data/photo_rejects.json`, so the automatic
search will not choose it again. If a recipe's `recipe.json` has an `image`
URL, that one is used instead.

## Publish on GitHub Pages

1. Create a repository on GitHub and push this folder to it.
2. In the repository: **Settings → Pages → Build and deployment → Source:
   Deploy from a branch**, branch `main`, folder `/ (root)`.
3. The site appears at `https://<user>.github.io/<repository>/` after a minute.

Note: GitHub Pages sites are public, even when the repository is private.

## Preview locally

```bash
ruby -run -e httpd . -p 8000
```

Then open http://localhost:8000.
