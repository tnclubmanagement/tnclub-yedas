require 'json'
require 'open3'
require 'tmpdir'
require 'cgi'

chrome = ENV.fetch('CHROME_BIN', '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome')
css = File.read(File.expand_path('../assets/css/post.css', __dir__)) +
  File.read(File.expand_path('../assets/css/site-map.css', __dir__))
html = <<~HTML
  <!doctype html>
  <html><head><meta charset="utf-8"><style>#{css}</style></head><body>
    <nav class="post-breadcrumb" id="breadcrumb" aria-label="Breadcrumb">
      <ol role="list">
        <li><a href="/">Trang chủ</a></li>
        <li><a href="/posts/">Bài viết</a></li>
        <li><a href="/series/">Ăn ngon miền Bắc</a></li>
        <li aria-current="page">Một tiêu đề bài viết rất dài để kiểm tra breadcrumb xuống dòng trên điện thoại</li>
      </ol>
    </nav>
    <div class="post-meta" id="meta">Metadata</div>
    <article class="blog-post post-body">
      <p id="intro">Introduction</p>
      <h2 id="food-heading">Food heading</h2>
      <div class="coffee-media-row" id="food-row">
        <div class="coffee-media-text" id="food-text"><p>Instructions</p></div>
        <figure><img id="food-image" alt="Food"><figcaption id="food-credit">Credit</figcaption></figure>
      </div>
      <h2 id="left-heading">Left image heading</h2>
      <div class="coffee-media-row coffee-media-row-left" id="left-row">
        <div class="coffee-media-text" id="left-text"><p>Instructions</p></div>
        <figure><img id="left-image" alt="Food"></figure>
      </div>
      <div class="music-feature music-feature-reverse" id="music-feature">
        <p id="music-label"><span class="music-feature-label">Culture × Pop</span></p>
        <h3 id="music-heading">Artist heading</h3>
        <p id="music-text">Artist introduction</p>
        <figure id="music-figure"><img id="music-image" alt="Artist"><figcaption id="music-credit">Credit</figcaption></figure>
      </div>
      <div class="music-video-grid" id="music-videos">
        <figure><div class="video-embed" id="music-video"><iframe title="Video test" src="about:blank"></iframe></div><figcaption>Video credit</figcaption></figure>
        <figure><div class="video-embed"></div><figcaption>Video credit</figcaption></figure>
      </div>
      <h3 id="tip-heading">Tip heading</h3>
      <p id="tip-text">Tip instructions</p>
      <p><img id="tip-image" alt="Tip"></p>
      <figure id="standalone"><img id="standalone-image" alt="Standalone"></figure>
      <figure style="width: 180px"><img id="portrait" src="data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='640' height='874'%3E%3C/svg%3E" width="640" height="874" style="max-width: 100%" alt="Portrait"></figure>
      <figure style="width: 180px"><img id="landscape" src="data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='1170' height='780'%3E%3C/svg%3E" width="1170" height="780" style="max-width: 100%" alt="Landscape"></figure>
      <div class="post-gallery" id="grid"><figure><img id="grid-image" alt="Grid"></figure></div>
      <div class="post-gallery" id="gallery"><figure><img id="gallery-image" alt="Gallery"><figcaption id="gallery-credit">Credit</figcaption></figure></div>
      <div class="gallery-controls" id="controls">Controls</div>
    </article>
    <section class="athlete-detail" id="reader">
      <div class="athlete-detail-toolbar" id="reader-toolbar">
        <a class="athlete-detail-open" href="/posts/example/" target="_blank" rel="noopener">Mở bài viết ở tab mới ↗</a>
        <button class="athlete-detail-close" id="reader-close">×</button>
      </div>
      <div class="athlete-detail-content">
        <header class="athlete-detail-header"><h2>Tiêu đề bài viết trong khung đọc trên bản đồ</h2><p>Phần giới thiệu</p></header>
        <article class="blog-post post-body"><figure><img alt="Reader image" width="640" height="874" src="data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='640' height='874'%3E%3C/svg%3E"></figure></article>
      </div>
    </section>
    <script>
      var failures = [];
      var reader = document.getElementById('reader');
      if (reader.scrollWidth > reader.clientWidth) failures.push('Map reader overflows');
      if (getComputedStyle(document.getElementById('reader-toolbar')).display !== 'flex') failures.push('Reader toolbar layout');
      if (getComputedStyle(document.getElementById('reader-close')).position !== 'static') failures.push('Reader close button overlaps title');
      var readerImage = reader.querySelector('img');
      if (Math.abs(readerImage.width / readerImage.height - 640 / 874) > 0.02) failures.push('Reader image distorted');
      function visible(id) {
        var node = document.getElementById(id);
        while (node) {
          if (getComputedStyle(node).display === 'none') return false;
          node = node.parentElement;
        }
        return true;
      }
      function expect(id, wanted) {
        if (visible(id) !== wanted) failures.push(id + ': expected visible=' + wanted);
      }
      function checkFull() {
        document.body.classList.remove('post-compact-view');
        ['intro', 'food-heading', 'food-image', 'food-text', 'food-credit', 'left-image', 'left-text', 'tip-heading', 'tip-text', 'tip-image', 'standalone-image', 'grid-image', 'gallery-image', 'gallery-credit'].forEach(function(id) { expect(id, true); });
      }
      checkFull();
      ['music-heading', 'music-text', 'music-label', 'music-image', 'music-credit'].forEach(function(id) { expect(id, true); });
      var musicFigure = getComputedStyle(document.getElementById('music-figure'));
      var musicHeading = getComputedStyle(document.getElementById('music-heading'));
      var mobile = window.innerWidth <= 640;
      var videoGrid = document.getElementById('music-videos');
      var videoColumns = getComputedStyle(videoGrid).gridTemplateColumns.trim().split(/ +/).length;
      if (videoColumns !== (mobile ? 1 : 2)) failures.push('Video grid column count');
      var videoRect = document.getElementById('music-video').getBoundingClientRect();
      if (Math.abs(videoRect.width / videoRect.height - 16 / 9) > 0.02) failures.push('Video aspect ratio');
      if (videoGrid.scrollWidth > videoGrid.clientWidth) failures.push('Video grid overflow');
      if (musicFigure.gridColumnStart !== '1') failures.push('Music figure column');
      if (musicHeading.gridColumnStart !== (mobile ? '1' : '2')) failures.push('Music heading column');
      document.body.classList.add('post-compact-view');
      ['music-heading', 'music-image'].forEach(function(id) { expect(id, true); });
      ['music-text', 'music-label', 'music-credit'].forEach(function(id) { expect(id, false); });
      ['food-heading', 'food-image', 'left-heading', 'left-image', 'tip-heading', 'tip-image', 'standalone-image', 'grid-image', 'gallery-image', 'controls'].forEach(function(id) { expect(id, true); });
      ['meta', 'intro', 'food-text', 'food-credit', 'left-text', 'tip-text', 'gallery-credit'].forEach(function(id) { expect(id, false); });
      ['stack', 'masonry', 'film'].forEach(function(mode) {
        document.getElementById('gallery').className = 'post-gallery gallery-mode-' + mode;
        expect('gallery-image', true);
      });
      checkFull();
      ['portrait', 'landscape'].forEach(function(id) {
        var image = document.getElementById(id);
        var style = getComputedStyle(image);
        var ratio = parseFloat(style.width) / parseFloat(style.height);
        var expected = Number(image.getAttribute('width')) / Number(image.getAttribute('height'));
        if (Math.abs(ratio - expected) > 0.01) failures.push(id + ': distorted aspect ratio');
      });
      expect('breadcrumb', true);
      document.body.classList.add('post-compact-view');
      expect('breadcrumb', true);
      var breadcrumb = document.getElementById('breadcrumb');
      if (breadcrumb.scrollWidth > breadcrumb.clientWidth) failures.push('Breadcrumb overflows viewport');
      if (getComputedStyle(breadcrumb.querySelector('ol')).flexWrap !== 'wrap') failures.push('Breadcrumb does not wrap');
      var result = document.createElement('pre');
      result.id = 'result';
      result.textContent = JSON.stringify(failures);
      document.body.appendChild(result);
    </script>
  </body></html>
HTML

Dir.mktmpdir('yedas-compact-test') do |dir|
  path = File.join(dir, 'index.html')
  File.write(path, html)
  [1280, 390].each do |width|
    output, errors, status = Open3.capture3(chrome, '--headless', '--disable-gpu', '--no-first-run', '--no-default-browser-check', '--disable-search-engine-choice-screen', '--disable-background-networking', '--disable-extensions', "--window-size=#{width},900", '--dump-dom', "file://#{path}")
    raise "Chrome failed: #{errors}" unless status.success?
    result = output[/<pre id="result">(.*?)<\/pre>/m, 1]
    raise 'Missing browser test result' unless result
    failures = JSON.parse(CGI.unescapeHTML(result))
    raise "Compact view failed at #{width}px: #{failures.join(', ')}" unless failures.empty?
  end
end

puts 'Compact view tests passed: food rows, headings, figures, grids, galleries and full-view restoration at desktop/mobile widths'
