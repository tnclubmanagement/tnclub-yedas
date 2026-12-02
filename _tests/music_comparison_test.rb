require 'json'
require 'open3'
require 'tmpdir'
require 'cgi'

root = File.expand_path('..', __dir__)
css = File.read(File.join(root, 'assets/css/custom-styles.css'))
source = File.read(File.join(root, 'posts/2026/12/01/nhac-truyen-thong-viet-nam/index.md'))
table = source[/<div class="music-comparison">.*?<\/div>/m]
raise 'Missing comparison table' unless table
chrome = ENV.fetch('CHROME_BIN', '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome')

Dir.mktmpdir('yedas-music-test') do |dir|
  [1280, 768, 700, 390, 320].each do |width|
    %w[light dark].each do |theme|
      html = <<~HTML
        <!doctype html><html data-theme="#{theme}"><head><meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <style>#{css} body { margin: 0; padding: 16px; } main { max-width: 750px; margin: auto; }</style>
        </head><body><main>#{table}</main><script>
          const errors = [];
          const table = document.querySelector('.music-table');
          const rows = Array.from(table.tBodies[0].rows);
          if (rows.length !== 13) errors.push('Expected 13 rows');
          if (document.documentElement.scrollWidth > innerWidth) errors.push('Page overflows');
          const mobile = matchMedia('(max-width: 700px)').matches;
          if (getComputedStyle(rows[0]).display !== (mobile ? 'block' : 'table-row')) errors.push('Wrong responsive layout');
          rows.forEach(row => {
            if (row.cells.length !== 4) errors.push('Expected four cells');
            Array.from(row.cells).forEach(cell => {
              if (cell.scrollWidth > cell.clientWidth + 1) errors.push('Cell overflows');
            });
          });
          if (mobile && getComputedStyle(rows[0].cells[1], '::before').content !== '"Bản chất"') errors.push('Missing mobile label');
          const result = document.createElement('pre');
          result.id = 'result';
          result.textContent = JSON.stringify(errors);
          document.body.appendChild(result);
        </script></body></html>
      HTML
      path = File.join(dir, 'index.html')
      File.write(path, html)
      output, errors, status = Open3.capture3(chrome, '--headless', '--disable-gpu', '--no-first-run', '--no-default-browser-check', '--disable-search-engine-choice-screen', '--disable-background-networking', '--disable-extensions', "--window-size=#{width},900", '--dump-dom', "file://#{path}")
      raise "Chrome failed: #{errors}" unless status.success?
      result = output[/<pre id="result">(.*?)<\/pre>/m, 1]
      raise 'Missing browser test result' unless result
      failures = JSON.parse(CGI.unescapeHTML(result))
      raise "Comparison failed at #{width}px (#{theme}): #{failures.join(', ')}" unless failures.empty?
      puts "PASS #{width}px #{theme}"
    end
  end
end
