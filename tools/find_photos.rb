# encoding: utf-8
# Finds a Creative Commons photo (from Wikimedia Commons) for every recipe that has
# no photo yet, and stores it in data/photos.json (with credit and licence).
#
# usage: ruby tools/find_photos.rb [path/to/Recipes]
# Photos already in data/photos.json are kept; delete an entry to search again,
# or edit its "url" by hand to use another picture. To stop a bad picture from
# being chosen again, add its "id" to data/photo_rejects.json.
require 'json'
require 'net/http'
require 'uri'

ROOT    = File.expand_path('..', __dir__)
RECIPES = File.expand_path(ARGV[0] || File.join(ROOT, '..', 'Recipes'))
PHOTOS  = File.join(ROOT, 'data', 'photos.json')
REJECTS = File.join(ROOT, 'data', 'photo_rejects.json')

# Search terms per recipe, best first. Recipes not listed fall back to their name.
QUERIES = {
  'Aletria' => ['aletria', 'vermicelli pudding cinnamon'],
  'Arroz doce' => ['arroz doce', 'rice pudding cinnamon'],
  'Biscoitos de amêndoa' => ['almond cookies'],
  'Biscoitos de amêndoa e mel' => ['honey almond cookies', 'christmas cookies'],
  'Biscoitos familiares' => ['butter cookies'],
  'Bola de carne (Lurdes)' => ['bola de carne', 'stuffed bread loaf', 'bread loaf ham'],
  'Bolachas de laranja (Bimby)' => ['spritz cookies', 'butter cookies flower'],
  'Bolachinhas de amêndoa e limão' => ['almond lemon cookies', 'almond cookies'],
  'Bolinhos de amêndoa' => ['almond cookies', 'almond biscuits'],
  'Bolinhos de amêndoa com sultanas' => ['almond raisin cookies', 'oatmeal raisin cookies'],
  'Bolinhos de azeite, raspa de limão e erva-doce' => ['anise cookies', 'olive oil cookies'],
  'Bolinhos de coco com chocolate' => ['coconut macaroons chocolate', 'coconut macaroons'],
  'Bolinhos de laranja' => ['orange muffins', 'orange cupcakes'],
  'Bolinhos secos (Saozita)' => ['lemon biscuits', 'biscuits'],
  'Bolo Nicola' => ['sponge cake', 'pound cake'],
  'Bolo da bolacha' => ['bolo de bolacha', 'icebox cake'],
  'Bolo de agrião' => ['matcha cake', 'pistachio cake', 'green cake'],
  'Bolo de amêndoa (Dr.ª Emília)' => ['almond cake cream', 'almond cake'],
  'Bolo de amêndoa com natas' => ['almond cake', 'almond sponge cake'],
  'Bolo de ananás caramelizado' => ['pineapple upside down cake'],
  'Bolo de ananás com chocolate e cerejas' => ['pineapple upside down cake', 'pineapple cake'],
  'Bolo de bolacha com amêndoa' => ['icebox cake', 'biscuit cake'],
  'Bolo de bolacha com chocolate (Marco Mosta)' => ['chocolate biscuit cake', 'chocolate icebox cake'],
  'Bolo de cenoura (Delmina)' => ['carrot cake slice', 'carrot cake'],
  'Bolo de cenoura (Mira)' => ['carrot cake chocolate', 'carrot cake'],
  'Bolo de chocolate' => ['chocolate cake'],
  'Bolo de frutas (D. Irene)' => ['fruit cake', 'fruitcake'],
  'Bolo de iogurte' => ['yogurt cake', 'lemon yogurt cake'],
  'Bolo de laranja (Céu)' => ['orange cake'],
  'Bolo de laranja XL' => ['orange bundt cake', 'orange cake'],
  'Bolo de laranja fofo e húmido' => ['orange sponge cake', 'orange cake'],
  'Bolo de laranja húmido' => ['orange syrup cake', 'orange cake slice'],
  'Bolo de mármore' => ['marble cake'],
  'Bolo de noz' => ['walnut cake'],
  'Bolo de nozes' => ['walnut loaf', 'walnut cake'],
  'Bolo de nozes (D. Irene)' => ['walnut cake slice', 'nut cake'],
  'Bolo de nozes e maçã (Carla)' => ['apple cake', 'apple walnut cake'],
  'Bolo ou torta de ovos (Céu vizinha)' => ['swiss roll', 'sponge roll'],
  'Bolo sem ovos (D. Ana)' => ['sponge cake slice', 'plain cake', 'pound cake'],
  'Broinhas (Lurdes)' => ['broas de mel', 'broa de mel', 'gingerbread cookies', 'molasses cookies'],
  'Broinhas de batata com casca' => ['sweet potato cookies', 'molasses cookies', 'spice cookies'],
  'Charlote de pêssego' => ['charlotte dessert', 'charlotte cake', 'peach dessert'],
  'Coscorões' => ['coscorões', 'filhoses', 'fried dough', 'angel wings pastry'],
  'Doce da Dr.ª Teresa' => ['tiramisu', 'ladyfinger dessert'],
  'Doce de ovos e pêssego' => ['peach dessert', 'peach mousse'],
  'Empadas de carne (Lurdes)' => ['empadas', 'meat pies'],
  'Ensopado do Zé' => ['ensopado de borrego', 'lamb stew'],
  'Esparguete à carbonara' => ['spaghetti carbonara'],
  'Feijoada' => ['feijoada portuguesa', 'feijoada'],
  'Iscas de fígado do Zé' => ['iscas de fígado', 'liver and onions', 'fried liver'],
  'Leite creme' => ['leite creme', 'creme brulee', 'crème brûlée'],
  'Linguini com lulas picantes' => ['squid pasta', 'calamari pasta'],
  'Merendeiras (D. Irene)' => ['bread rolls', 'buns'],
  'Molotof com doce de ovos' => ['molotof', 'meringue pudding'],
  'Molotof sem forno' => ['meringue dessert', 'floating island dessert'],
  'Natas do céu' => ['natas do céu', 'trifle dessert'],
  'Paelha do Zé' => ['paella'],
  'Panquecas simples' => ['pancakes'],
  'Pudim flan' => ['flan caramel', 'creme caramel'],
  'Pudim ovos' => ['creme caramel', 'egg pudding'],
  'Queques de cenoura' => ['carrot muffins', 'carrot cupcakes'],
  'Quiche (Dani)' => ['vegetable quiche', 'quiche'],
  'Rancho à moda do Zé' => ['rancho à moda de viseu', 'chickpea stew'],
  'Salame de chocolate' => ['chocolate salami'],
  'Sopa de Peixe à Moda da Avó' => ['fish soup', 'sopa de peixe', 'fish stew'],
  'Tacos mexicanos' => ['tacos', 'taco', 'tacos al pastor'],
  'Tarte de amêndoa' => ['almond tart'],
  'Tarte de amêndoa (Marco Costa)' => ['almond caramel tart', 'almond tart'],
  'Tarte de coco (Ana Maria)' => ['coconut tart', 'coconut pie'],
  'Tarte de maçã (Ana Maria)' => ['apple tart'],
  'Tarte de natas' => ['custard tart', 'cream tart', 'cream pie'],
  'Tarte de natas (quente)' => ['custard pie', 'cream pie'],
  'Tarte de requeijão (sem massa)' => ['ricotta cake', 'cheesecake'],
  'Tarte de requeijão com massa quebrada' => ['ricotta tart', 'cheesecake'],
  'Tigelada' => ['tigelada', 'baked custard'],
  'Torta de laranja' => ['orange roll cake', 'swiss roll', 'roll cake'],
  'Torta de laranja (Marco)' => ['orange roll cake', 'swiss roll orange'],
  'Tortilhas mexicanas recheadas com carne' => ['burrito', 'tortilla wrap beef'],
  'Velhoses' => ['filhoses', 'sonhos', 'pumpkin fritters', 'fritters'],
}

# Skip pictures that are not plates of food.
BAD = /miniature|dollhouse|doll|fake|polymer|clay|toy|drawing|illustration|logo|menu|sign|painting|cartoon|diorama|sculpt|lego|plastic|felt|crochet|knit|costume|tattoo|kitkat|package|packaging|wrapper|label|restaurant|interior|store|supermarket|market|poster|advert|candle|soap|ornament|\bdog|\bcat\b|baby|wedding|people|portrait|cookbook|map|coat of arms|stamp|factory|plant\b|tree|flower|field|street|building|church|museum|festival|\.svg|\.gif|\.tif/i
FOODY = /\b(food|dessert|homemade|baking|baked|cake|cookie|biscuit|pudding|tart|pie|dish|cuisine|meal|plate|served)/i
STOP  = %w[de da do com e a o and with the of]
UA    = 'recipes-site/1.0 (personal recipe website)'

# Every meaningful word of the query (or its singular) must appear in the file's name or description.
def matches?(text, q)
  q.downcase.split.reject { |w| STOP.include?(w) }.all? do |w|
    alts = [w.sub(/s\z/, ''), w.sub(/ies\z/, 'y'), w.sub(/es\z/, '')]
    alts.any? { |a| text.include?(a) }
  end
end

def plain(html)
  html.to_s.gsub(/<[^>]+>/, ' ').gsub(/\s+/, ' ').strip
end

def search(q)
  uri = URI('https://commons.wikimedia.org/w/api.php')
  uri.query = URI.encode_www_form(action: 'query', format: 'json', generator: 'search', gsrnamespace: 6,
                                  gsrlimit: 30, gsrsearch: "#{q} filetype:bitmap", prop: 'imageinfo',
                                  iiprop: 'url|extmetadata|size', iiurlwidth: 800)
  res = nil
  6.times do |attempt|
    res = Net::HTTP.start(uri.host, uri.port, use_ssl: true, read_timeout: 30) do |http|
      req = Net::HTTP::Get.new(uri)
      req['User-Agent'] = UA
      http.request(req)
    end
    break unless res.code == '429'
    wait = [res['Retry-After'].to_i, 10 * (attempt + 1)].max
    warn "  rate limited, waiting #{wait}s"
    sleep wait
  end
  unless res.is_a?(Net::HTTPSuccess)
    warn "  HTTP #{res.code} for #{q}"
    return []
  end
  pages = (JSON.parse(res.body).dig('query', 'pages') || {}).values.sort_by { |p| p['index'].to_i }
  pages.map do |p|
    i = (p['imageinfo'] || [])[0] or next
    m = i['extmetadata'] || {}
    {
      'id' => p['pageid'], 'file' => p['title'].to_s.sub(/\AFile:/, ''),
      'url' => i['thumburl'].to_s.sub(/\?.*\z/, ''), 'width' => i['width'].to_i, 'height' => i['height'].to_i,
      'desc' => plain(m.dig('ImageDescription', 'value')) + ' ' + plain(m.dig('Categories', 'value')),
      'creator' => plain(m.dig('Artist', 'value'))[0, 80],
      'license' => m.dig('LicenseShortName', 'value').to_s,
      'license_url' => m.dig('LicenseUrl', 'value').to_s,
      'source' => i['descriptionurl'].to_s,
      'rank' => p['index'].to_i
    }
  end.compact
rescue StandardError => e
  warn "  search failed (#{q}): #{e.message}"
  []
end

photos = File.exist?(PHOTOS) ? JSON.parse(File.read(PHOTOS)) : {}
used = photos.values.map { |p| p['id'] }.compact + (File.exist?(REJECTS) ? JSON.parse(File.read(REJECTS)) : [])
names = Dir[File.join(RECIPES, '*', 'recipe.json')].map { |f| JSON.parse(File.read(f))['name'] }.sort

names.each do |name|
  next if photos[name]
  pick = nil
  (QUERIES[name] || [name]).each do |q|
    sleep 2
    cands = search(q).select do |r|
      text = "#{r['file']} #{r['desc']}".downcase.tr('_', ' ')
      r['url'] =~ /\Ahttps/ && !used.include?(r['id']) && r['width'] >= 600 &&
        r['width'] >= r['height'] * 0.75 && "#{r['file']}" !~ BAD && matches?(text, q)
    end
    # Commons ranks by relevance; nudge towards obvious food photos.
    pick = cands.min_by { |r| r['rank'] - ("#{r['file']} #{r['desc']}" =~ FOODY ? 3 : 0) }
    break if pick
  end
  if pick
    used << pick['id']
    title = pick['file'].sub(/\.\w+\z/, '').tr('_', ' ')
    photos[name] = pick.slice('id', 'url', 'creator', 'license', 'license_url', 'source').merge('title' => title)
    puts "ok   #{name} -> #{title}"
  else
    puts "NONE #{name}"
  end
  File.write(PHOTOS, JSON.pretty_generate(photos.sort.to_h) + "\n")
end
