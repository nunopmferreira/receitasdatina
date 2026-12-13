# encoding: utf-8
# Sets the photo of one recipe to a specific Wikimedia Commons file, with its
# author and licence, in data/photos.json. The previous photo is added to
# data/photo_rejects.json so find_photos.rb will not pick it again.
#
# usage: ruby tools/set_photo.rb "Recipe name" "File:Some picture.jpg"
#        (the file name is the title of the picture's page on commons.wikimedia.org)
# Then run tools/build.rb.
require 'json'
require 'net/http'
require 'uri'

ROOT    = File.expand_path('..', __dir__)
PHOTOS  = File.join(ROOT, 'data', 'photos.json')
REJECTS = File.join(ROOT, 'data', 'photo_rejects.json')

name, file = ARGV
abort 'usage: ruby tools/set_photo.rb "Recipe name" "File:Picture.jpg"' unless name && file
file = "File:#{file}" unless file.start_with?('File:')

def plain(html)
  html.to_s.gsub(/<[^>]+>/, ' ').gsub(/\s+/, ' ').strip
end

uri = URI('https://commons.wikimedia.org/w/api.php')
uri.query = URI.encode_www_form(action: 'query', format: 'json', titles: file, prop: 'imageinfo',
                                iiprop: 'url|extmetadata', iiurlwidth: 800)
req = Net::HTTP::Get.new(uri)
req['User-Agent'] = 'recipes-site/1.0 (personal recipe website)'
res = Net::HTTP.start(uri.host, uri.port, use_ssl: true) { |h| h.request(req) }
abort "HTTP #{res.code}" unless res.is_a?(Net::HTTPSuccess)
page = JSON.parse(res.body).dig('query', 'pages').values.first
info = (page['imageinfo'] || [])[0] or abort "not found on Commons: #{file}"
m = info['extmetadata'] || {}

photos  = File.exist?(PHOTOS) ? JSON.parse(File.read(PHOTOS)) : {}
rejects = File.exist?(REJECTS) ? JSON.parse(File.read(REJECTS)) : []
old = photos[name]
rejects << old['id'] if old && old['id'] && old['id'] != page['pageid']
photos[name] = {
  'id' => page['pageid'],
  'url' => info['thumburl'].to_s.sub(/\?.*\z/, ''),
  'creator' => plain(m.dig('Artist', 'value'))[0, 80],
  'license' => m.dig('LicenseShortName', 'value').to_s,
  'license_url' => m.dig('LicenseUrl', 'value').to_s,
  'source' => info['descriptionurl'].to_s,
  'title' => page['title'].sub(/\AFile:/, '').sub(/\.\w+\z/, '').tr('_', ' ')
}
File.write(PHOTOS, JSON.pretty_generate(photos.sort.to_h) + "\n")
File.write(REJECTS, JSON.pretty_generate(rejects.uniq) + "\n")
puts "#{name} -> #{photos[name]['title']} (#{photos[name]['license']}, #{photos[name]['creator']})"
