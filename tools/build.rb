# encoding: utf-8
# Builds data/recipes.json (the only file the site reads) from the Nextcloud
# Cookbook folder: one sub-folder per recipe with a recipe.json inside.
#
# usage: ruby tools/build.rb [path/to/Recipes]
require 'json'

ROOT    = File.expand_path('..', __dir__)
RECIPES = File.expand_path(ARGV[0] || File.join(ROOT, '..', 'Recipes'))
PHOTOS  = File.join(ROOT, 'data', 'photos.json')
OUT     = File.join(ROOT, 'data', 'recipes.json')

def slug(s)
  s.unicode_normalize(:nfd).gsub(/\p{Mn}/, '').downcase.gsub(/[^a-z0-9]+/, '-').gsub(/\A-|-\z/, '')
end

# "PT1H30M0S" -> minutes
def minutes(iso)
  m = iso.to_s.match(/PT(?:(\d+)H)?(?:(\d+)M)?/)
  m ? m[1].to_i * 60 + m[2].to_i : 0
end

# Instructions may be plain strings, HowToStep objects, or one long text block.
def steps(list)
  Array(list).flat_map { |s| s.is_a?(Hash) ? s['text'].to_s : s.to_s }
             .flat_map { |s| s.split(/\n\s*\n/) }
             .map { |s| s.gsub(/\s+/, ' ').strip.sub(/\APrepara[çc][ãa]o:?\s*/i, '') }
             .reject(&:empty?)
end

photos = File.exist?(PHOTOS) ? JSON.parse(File.read(PHOTOS)) : {}
recipes = Dir[File.join(RECIPES, '*', 'recipe.json')].map do |f|
  j = JSON.parse(File.read(f))
  ing = Array(j['recipeIngredient']).map { |s| s.to_s.strip }.reject(&:empty?)
  st = steps(j['recipeInstructions'])
  img = j['image'].to_s =~ %r{\Ahttps?://} ? { 'url' => j['image'] } : photos[j['name']]
  {
    'slug' => slug(j['name']),
    'name' => j['name'],
    'category' => j['recipeCategory'].to_s.empty? ? 'Outras' : j['recipeCategory'],
    # the "transcribed from photo X.jpg" note is only useful in Cookbook
    'description' => j['description'].to_s.gsub(/\s*Transcrito d[ae] .*\.(?:jpe?g|png)\.?/i, '').strip,
    'keywords' => j['keywords'].to_s.split(',').map(&:strip).reject(&:empty?),
    'yield' => [j['recipeYield'].to_i, 1].max,
    'prep' => minutes(j['prepTime']), 'cook' => minutes(j['cookTime']), 'total' => minutes(j['totalTime']),
    'tools' => Array(j['tool']),
    'ingredients' => ing,
    'steps' => st,
    'url' => j['url'].to_s,
    'photo' => img,
    'empty' => ing.empty? && st.empty?
  }
end.sort_by { |r| r['slug'] }

dupes = recipes.group_by { |r| r['slug'] }.select { |_, v| v.size > 1 }.keys
abort "duplicate slugs: #{dupes.join(', ')}" unless dupes.empty?
File.write(OUT, JSON.pretty_generate(recipes) + "\n")
puts "#{recipes.size} recipes -> #{OUT} (#{recipes.count { |r| r['photo'] }} with photo)"
