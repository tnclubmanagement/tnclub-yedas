require 'json'
require 'open3'
require 'tmpdir'
require 'cgi'

chrome = ENV.fetch('CHROME_BIN', '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome')
css = File.read(File.expand_path('../assets/css/custom-styles.css', __dir__)) +
  File.read(File.expand_path('../assets/css/post.css', __dir__))
script = File.read(File.expand_path('../assets/js/comparison-explorer.js', __dir__))
html = <<~HTML
  <!doctype html>
  <html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><style>#{css}</style></head><body>
    <div class="post-columns has-side">
    <main class="post-main" id="original">
      <section class="comparison-explorer" aria-label="Test comparison">
        <div class="comparison-tools" hidden>
          <strong>Comparison</strong>
          <button type="button" data-comparison-fullscreen>Mở rộng bảng</button>
          <button type="button" data-comparison-map-toggle>Ẩn bản đồ</button>
        </div>
        <div class="comparison-map-panel">
          <p data-comparison-map-label></p>
          <div class="comparison-map"></div>
          <button type="button" data-comparison-map-world>World</button>
          <div class="comparison-map-regions"></div>
        </div>
        <div class="comparison-table"><table><thead><tr><th>Name</th><th data-sort-type="none">Data</th><th data-sort-type="price">Giá</th><th data-sort-type="month">Mùa</th><th data-sort-type="size">Cỡ</th></tr></thead><tbody>
          <tr><td>Fuji</td><td><a data-map-region data-lat="47" data-lon="-120">Washington</a></td><td>145.000–180.000 · NZ, 2025</td><td>Cuối tháng 3–giữa tháng 4</td><td>Vừa–lớn</td></tr>
          <tr><td>Gala</td><td><a data-map-region data-lat="47" data-lon="-120">Washington</a></td><td>98.000</td><td>Đầu tháng 2–đầu tháng 3</td><td>Nhỏ–vừa</td></tr>
          <tr><td>Kanzi</td><td><a data-map-region data-lat="46" data-lon="11">South Tyrol</a></td><td>Hỏi giá theo ngày</td><td>Mùa thu</td><td>Theo phân hạng lô</td></tr>
        </tbody></table></div>
      </section>
    </main>
    <aside class="post-side-facts">
      <details class="post-facts-toggle">
        <summary class="post-facts-title" aria-label="Thông tin nhanh"><span class="post-facts-label">Thông tin nhanh</span><svg class="lucide lucide-play post-facts-icon" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true"><path d="M5 5a2 2 0 0 1 3.008-1.728l11.997 6.998a2 2 0 0 1 .003 3.458l-12 7A2 2 0 0 1 5 19z" /></svg></summary>
        <dl class="post-facts-list"><dt>Chuyên mục</dt><dd>Ẩm thực · Trái cây</dd></dl>
      </details>
    </aside>
    </div>
    <script>
      var failures = [];
      window.addEventListener('error', function (event) { failures.push(event.message); });
      window.L = {
        map: function (canvas, options) {
          if (options.zoomSnap !== 0) failures.push('World overview should support fractional zoom');
          return {
            canvas: canvas, loaded: false,
            fitBounds: function () { this.loaded = true; return this; },
            closePopup: function () { return this; },
            invalidateSize: function () { return this; },
            setMinZoom: function () { return this; },
            on: function () { return this; },
            setView: function () { return this.fitBounds(); }
          };
        },
        tileLayer: function () { return { on: function () { return this; }, addTo: function () {} }; },
        divIcon: function (options) { return options; },
        marker: function (point, options) {
          return {
            addTo: function (map) { this.map = map; return this; },
            getElement: function () {
              if (!this.map.loaded) return;
              if (!this.element) {
                this.element = document.createElement('div');
                this.element.className = options.icon.className;
                this.map.canvas.appendChild(this.element);
              }
              return this.element;
            },
            bindPopup: function (content, options) { this.popup = { options: options, isOpen: function () { return false; } }; return this; },
            getPopup: function () { return this.popup; },
            openPopup: function () { return this; },
            on: function () { return this; }
          };
        }
      };
    </script>
    <script>#{script}</script>
    <script>
      if (document.querySelectorAll('.comparison-map-pin').length !== 2) failures.push('Map markers not initialized after the initial view');
      if (document.querySelectorAll('.comparison-map-regions button').length !== 2) failures.push('Regions not grouped');
      var marker = document.querySelector('.comparison-map-pin');
      if (!marker || marker.getAttribute('aria-label') !== 'Washington · 2 loại táo') failures.push('Marker accessibility label missing');
      var facts = document.querySelector('.post-facts-toggle');
      var summary = facts.querySelector('summary');
      var list = facts.querySelector('dl');
      var main = document.querySelector('.post-main');
      var wideWidth = main.getBoundingClientRect().width;
      if (facts.open) failures.push('Article facts should start collapsed');
      if (Math.abs(summary.getBoundingClientRect().width - 36) > 1) failures.push('Collapsed facts should be icon only');
      if (getComputedStyle(facts.querySelector('.post-facts-label')).display !== 'none') failures.push('Collapsed facts label should be hidden');
      summary.focus();
      if (document.activeElement !== summary) failures.push('Article facts summary not focusable');
      summary.click();
      if (!facts.open || list.getBoundingClientRect().height === 0) failures.push('Article facts did not expand');
      if (innerWidth >= 992 && main.getBoundingClientRect().width >= wideWidth - 100) failures.push('Opening facts should restore sidebar column');
      summary.click();
      if (facts.open || Math.abs(main.getBoundingClientRect().width - wideWidth) > 1) failures.push('Closing facts should widen main content again');
      var table = document.querySelector('.comparison-table');
      var headers = table.querySelectorAll('th');
      function checkSort(column, expected, direction) {
        var control = headers[column].querySelector('button');
        if (!control) { failures.push('Missing sort control: ' + column); return; }
        control.click();
        var names = Array.from(table.querySelectorAll('tbody tr'), function (row) { return row.cells[0].textContent; }).join(',');
        if (names !== expected) failures.push('Wrong sort order: ' + column + ': ' + names);
        if (headers[column].getAttribute('aria-sort') !== direction) failures.push('Missing sort direction');
      }
      if (headers[1].querySelector('button')) failures.push('Image column should not be sortable');
      checkSort(0, 'Fuji,Gala,Kanzi', 'ascending');
      checkSort(0, 'Kanzi,Gala,Fuji', 'descending');
      checkSort(2, 'Gala,Fuji,Kanzi', 'ascending');
      checkSort(2, 'Fuji,Gala,Kanzi', 'descending');
      checkSort(3, 'Gala,Fuji,Kanzi', 'ascending');
      checkSort(3, 'Fuji,Gala,Kanzi', 'descending');
      checkSort(4, 'Gala,Fuji,Kanzi', 'ascending');
      checkSort(4, 'Fuji,Gala,Kanzi', 'descending');
      if (table.querySelectorAll('[data-map-region]').length !== 3) failures.push('Sorting removed map links');
      if (table.querySelectorAll('th[aria-sort="descending"]').length !== 1) failures.push('Multiple active sort headers');
      for (var i = 0; i < 30; i++) {
        var row = table.querySelector('tbody').insertRow();
        row.insertCell().textContent = 'Apple ' + i;
        row.insertCell().textContent = 'Comparison data';
      }
      function checkScrolling(mode) {
        if (!['auto', 'scroll'].includes(getComputedStyle(table).overflowY)) failures.push(mode + ': vertical scrolling disabled');
        if (table.scrollHeight <= table.clientHeight) failures.push(mode + ': long table should overflow vertically');
        table.scrollTop = table.scrollHeight;
        if (table.scrollTop === 0) failures.push(mode + ': cannot reach last rows');
        var header = table.querySelector('th').getBoundingClientRect();
        if (Math.abs(header.top - table.getBoundingClientRect().top) > 3) failures.push(mode + ': header not pinned');
        table.scrollTop = 0;
        table.scrollLeft = table.scrollWidth;
        if (table.scrollLeft === 0) failures.push(mode + ': horizontal scrolling disabled');
        table.scrollLeft = 0;
      }
      checkScrolling('Inline');
      var button = document.querySelector('[data-comparison-fullscreen]');
      button.click();
      checkScrolling('Expanded');
      var dialog = document.querySelector('.comparison-fullscreen');
      var rect = dialog.getBoundingClientRect();
      var large = innerWidth >= 1100 && innerHeight >= 700;
      var ratio = large ? 0.8 : 1;
      if (!dialog.open || !dialog.matches(':modal')) failures.push('Dialog is not modal');
      if (Math.abs(rect.width - innerWidth * ratio) > 2) failures.push('Wrong dialog width');
      if (Math.abs(rect.height - innerHeight * ratio) > 2) failures.push('Wrong dialog height');
      if (Math.abs(rect.left - (innerWidth - rect.width) / 2) > 2) failures.push('Dialog not horizontally centered');
      if (Math.abs(rect.top - (innerHeight - rect.height) / 2) > 2) failures.push('Dialog not vertically centered');
      if (document.body.style.overflow !== 'hidden') failures.push('Body scroll not locked');
      if (document.activeElement !== button) failures.push('Close control not focused');
      if (dialog.querySelector('.comparison-table').scrollWidth <= dialog.querySelector('.comparison-table').clientWidth) failures.push('Wide table should scroll');
      dialog.addEventListener('close', function () {
        if (dialog.open) failures.push('Dialog not closed');
        if (!document.querySelector('#original > .comparison-explorer')) failures.push('Content not restored');
        if (document.body.style.overflow !== '') failures.push('Body scroll not restored');
        if (document.activeElement !== button) failures.push('Focus not restored');
        if (button.textContent !== 'Mở rộng bảng') failures.push('Button label not restored');
        var result = document.createElement('pre');
        result.id = 'result';
        result.textContent = JSON.stringify(failures);
        document.body.appendChild(result);
      }, { once: true });
      button.click();
    </script>
  </body></html>
HTML

Dir.mktmpdir('yedas-comparison-test') do |dir|
  path = File.join(dir, 'index.html')
  File.write(path, html)
  [[1600, 1000], [1000, 900], [390, 844], [1600, 600]].each do |width, height|
    output, errors, status = Open3.capture3(chrome, '--headless', '--disable-gpu', '--no-first-run', '--no-default-browser-check', '--disable-search-engine-choice-screen', '--disable-background-networking', '--disable-extensions', "--window-size=#{width},#{height}", '--virtual-time-budget=1000', '--dump-dom', "file://#{path}")
    raise "Chrome failed: #{errors}" unless status.success?
    result = output[/<pre id="result">(.*?)<\/pre>/m, 1]
    raise 'Missing browser test result' unless result
    failures = JSON.parse(CGI.unescapeHTML(result))
    raise "Comparison dialog failed at #{width}x#{height}: #{failures.join(', ')}" unless failures.empty?
  end
end

puts 'Comparison tests passed: marker initialization, quick-info toggling, typed sorting, 80% dialog sizing, scrolling and focus restoration'
