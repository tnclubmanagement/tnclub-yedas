(function () {
  'use strict';

  document.querySelectorAll('.comparison-explorer').forEach(function (explorer) {
    var tools = explorer.querySelector('.comparison-tools');
    var fullButton = explorer.querySelector('[data-comparison-fullscreen]');
    var mapButton = explorer.querySelector('[data-comparison-map-toggle]');
    var panel = explorer.querySelector('.comparison-map-panel');
    var canvas = panel && panel.querySelector('.comparison-map');
    var status = panel && panel.querySelector('[data-comparison-map-label]');
    var map;
    var worldBounds = [[-49, -160], [55, 200]];
    var worldView = true;
    var regions = new Map();
    var dialog = document.createElement('dialog');
    var placeholder = document.createTextNode('');
    var oldOverflow = '';
    dialog.className = 'comparison-fullscreen';
    dialog.setAttribute('aria-label', explorer.getAttribute('aria-label') || 'Bảng so sánh');
    document.body.appendChild(dialog);
    explorer.before(placeholder);
    if (tools) tools.hidden = false;

    explorer.querySelectorAll('.comparison-table table').forEach(function (table) {
      var body = table.tBodies[0];
      if (!body || !table.tHead) return;
      var headers = Array.from(table.tHead.rows[0].cells);
      var originalOrder = new Map(Array.from(body.rows, function (row, index) { return [row, index]; }));
      var collator = new Intl.Collator('vi', { numeric: true, sensitivity: 'base' });

      function sortValue(cell, type) {
        if (!cell) return null;
        var explicit = cell.querySelector('[data-sort-value]');
        var text = (explicit ? explicit.dataset.sortValue : cell.textContent).trim();
        if (!text) return null;
        if (type === 'price') {
          var price = text.match(/^\d[\d.,]*/);
          return price ? Number(price[0].replace(/\./g, '').replace(',', '.')) : null;
        }
        if (type === 'month') {
          var month = text.match(/tháng\s+(\d{1,2})/iu);
          return month && Number(month[1]) <= 12 && Number(month[1]) >= 1 ? Number(month[1]) : null;
        }
        if (type === 'size') {
          var size = text.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase().match(/^(mini|nho|vua|lon)\b/);
          return size ? { mini: 0.5, nho: 1, vua: 2, lon: 3 }[size[1]] : null;
        }
        return text;
      }

      headers.forEach(function (header, column) {
        var config = header.querySelector('[data-sort-type]') || header;
        var type = config.dataset.sortType || 'text';
        if (type === 'none') return;
        var label = header.textContent.trim();
        var button = document.createElement('button');
        button.type = 'button';
        button.className = 'comparison-sort';
        button.setAttribute('aria-label', 'Sắp xếp tăng dần theo ' + label);
        while (header.firstChild) button.appendChild(header.firstChild);
        header.appendChild(button);
        header.setAttribute('aria-sort', 'none');
        button.addEventListener('click', function () {
          var ascending = header.getAttribute('aria-sort') !== 'ascending';
          var rows = Array.from(body.rows);
          rows.forEach(function (row) {
            if (!originalOrder.has(row)) originalOrder.set(row, originalOrder.size);
          });
          rows.sort(function (a, b) {
            var left = sortValue(a.cells[column], type);
            var right = sortValue(b.cells[column], type);
            if (left === null || right === null) {
              if (left !== right) return left === null ? 1 : -1;
            } else {
              var comparison = type === 'text' ? collator.compare(left, right) : left - right;
              if (comparison) return ascending ? comparison : -comparison;
            }
            return originalOrder.get(a) - originalOrder.get(b);
          });
          rows.forEach(function (row) { body.appendChild(row); });
          headers.forEach(function (item) {
            if (!item.hasAttribute('aria-sort')) return;
            item.setAttribute('aria-sort', item === header ? (ascending ? 'ascending' : 'descending') : 'none');
            item.querySelector('button').setAttribute('aria-label', 'Sắp xếp ' + (item === header && ascending ? 'giảm' : 'tăng') + ' dần theo ' + item.textContent.trim());
          });
          table.closest('.comparison-table').scrollTop = 0;
        });
      });
    });

    function popupOptions() {
      var width = Math.max(160, canvas.clientWidth - 76);
      return { maxWidth: Math.min(340, width), minWidth: Math.min(210, width), maxHeight: Math.max(100, Math.min(260, canvas.clientHeight - 90)), autoPanPadding: [12, 12] };
    }

    function resizeMap() {
      if (map) requestAnimationFrame(function () {
        if (!canvas.clientWidth || !canvas.clientHeight) return;
        var overview = worldView;
        map.invalidateSize({ pan: false });
        map.setMinZoom(Math.max(0, Math.log2(Math.max(canvas.clientWidth, canvas.clientHeight) / 256)));
        if (overview) {
          map.fitBounds(worldBounds, { animate: false });
          worldView = true;
        }
        regions.forEach(function (region) {
          var popup = region.marker.getPopup();
          if (!popup) return;
          Object.assign(popup.options, popupOptions());
          if (popup.isOpen()) popup.update();
        });
      });
    }

    function restore() {
      placeholder.after(explorer);
      document.body.style.overflow = oldOverflow;
      fullButton.textContent = 'Mở rộng bảng';
      fullButton.focus({ preventScroll: true });
      resizeMap();
    }

    if (fullButton) {
      if (typeof dialog.showModal !== 'function') {
        fullButton.hidden = true;
      } else {
        fullButton.addEventListener('click', function () {
          if (dialog.open) {
            dialog.close();
          } else {
            oldOverflow = document.body.style.overflow;
            dialog.appendChild(explorer);
            dialog.showModal();
            document.body.style.overflow = 'hidden';
            fullButton.textContent = 'Thu gọn';
            fullButton.focus();
            resizeMap();
          }
        });
        dialog.addEventListener('close', restore);
      }
    }

    function regionKey(link) {
      return Number(link.dataset.lat) + ',' + Number(link.dataset.lon);
    }

    function makePopup(region) {
      var content = document.createElement('div');
      content.className = 'comparison-map-popup';
      var title = document.createElement('strong');
      title.textContent = region.name;
      content.appendChild(title);
      var note = document.createElement('p');
      note.textContent = region.rows.size + ' loại táo được nhắc đến tại vùng này. Điểm đại diện vùng, không phải trang trại cụ thể.';
      content.appendChild(note);
      region.rows.forEach(function (row, name) {
        var cells = row.cells;
        var card = document.createElement('article');
        card.className = 'comparison-map-card';
        var sprite = row.querySelector('.comparison-sprite');
        if (sprite) {
          var thumbnail = sprite.cloneNode(true);
          thumbnail.style.setProperty('--sprite-image', getComputedStyle(sprite).backgroundImage);
          card.appendChild(thumbnail);
        }
        var details = document.createElement('div');
        var heading = document.createElement('strong');
        heading.textContent = name;
        details.appendChild(heading);
        [[5, 'Vị'], [8, 'Mùa (vùng ghi trong bảng)'], [7, 'Giá tham khảo']].forEach(function (field) {
          if (!cells[field[0]]) return;
          var line = document.createElement('p');
          line.textContent = field[1] + ': ' + cells[field[0]].textContent.trim();
          details.appendChild(line);
        });
        card.appendChild(details);
        content.appendChild(card);
      });
      return content;
    }

    function showWorld() {
      if (!map) return;
      map.closePopup();
      map.fitBounds(worldBounds, { animate: false });
      worldView = true;
      status.textContent = regions.size + ' vùng trồng tiêu biểu trên bản đồ thế giới. Số trên marker là số loại táo; bấm để xem thông tin nhanh. Phóng to để tách các vùng gần nhau.';
      explorer.querySelectorAll('[data-map-region], [data-region-key]').forEach(function (item) {
        item.classList.remove('is-selected');
      });
    }

    function selectRegion(key) {
      var region = regions.get(key);
      if (!map || !region) return;
      panel.hidden = false;
      mapButton.setAttribute('aria-expanded', 'true');
      mapButton.textContent = 'Ẩn bản đồ';
      map.invalidateSize();
      map.setView([region.lat, region.lon], 5, { animate: false });
      region.marker.openPopup();
    }

    function initMap() {
      if (map || !canvas) return;
      if (!window.L) {
        status.textContent = 'Không tải được bản đồ. Bạn vẫn có thể mở các liên kết OpenStreetMap trong bảng.';
        return;
      }
      explorer.querySelectorAll('[data-map-region]').forEach(function (link) {
        var lat = Number(link.dataset.lat);
        var lon = Number(link.dataset.lon);
        var row = link.closest('tr');
        if (!row || !Number.isFinite(lat) || !Number.isFinite(lon) || Math.abs(lat) > 85 || Math.abs(lon) > 180) return;
        var key = regionKey(link);
        if (!regions.has(key)) regions.set(key, { name: link.textContent.trim(), lat: lat, lon: lon, rows: new Map() });
        regions.get(key).rows.set(row.cells[0].textContent.trim(), row);
      });
      map = L.map(canvas, { minZoom: 0, maxZoom: 12, zoomSnap: 0, zoomDelta: 0.5, zoomAnimation: false, scrollWheelZoom: false, worldCopyJump: true, maxBounds: [[-85, -540], [85, 540]], maxBoundsViscosity: 1 }).fitBounds(worldBounds, { animate: false });
      map.on('movestart zoomstart', function () { worldView = false; });
      L.tileLayer('https://tile.openstreetmap.org/{z}/{x}/{y}.png', {
        maxZoom: 19,
        attribution: '&copy; <a href="https://www.openstreetmap.org/copyright" target="_blank" rel="noopener">OpenStreetMap contributors</a>'
      }).on('tileerror', function () {
        status.textContent = 'Không tải được nền OpenStreetMap. Các marker vẫn dùng được; hãy kiểm tra kết nối hoặc mở liên kết bản đồ trong bảng.';
      }).addTo(map);
      var list = panel.querySelector('.comparison-map-regions');
      regions.forEach(function (region, key) {
        var marker = L.marker([region.lat, region.lon], {
          title: region.name + ' · ' + region.rows.size + ' loại táo',
          alt: region.name,
          icon: L.divIcon({ className: 'comparison-map-pin', html: '<span>' + region.rows.size + '</span>', iconSize: [32, 32], iconAnchor: [16, 16] })
        }).addTo(map);
        marker.getElement().setAttribute('aria-label', region.name + ' · ' + region.rows.size + ' loại táo');
        marker.on('popupopen', function () {
          status.textContent = region.name + ' · ' + region.rows.size + ' loại táo. Thông tin mùa và giá giữ nguyên phạm vi nguồn trong bảng.';
          explorer.querySelectorAll('[data-map-region]').forEach(function (link) {
            link.classList.toggle('is-selected', regionKey(link) === key);
          });
          list.querySelectorAll('button').forEach(function (button) {
            button.classList.toggle('is-selected', button.dataset.regionKey === key);
          });
        });
        region.marker = marker;
        marker.bindPopup(function () { return makePopup(region); }, popupOptions());
        var button = document.createElement('button');
        button.type = 'button';
        button.dataset.regionKey = key;
        button.textContent = region.name + ' (' + region.rows.size + ')';
        button.addEventListener('click', function () { selectRegion(key); });
        list.appendChild(button);
      });
      panel.querySelector('[data-comparison-map-world]').addEventListener('click', showWorld);
      if (window.ResizeObserver) new ResizeObserver(resizeMap).observe(canvas);
      showWorld();
    }

    if (mapButton && panel) {
      mapButton.addEventListener('click', function () {
        panel.hidden = !panel.hidden;
        mapButton.setAttribute('aria-expanded', String(!panel.hidden));
        mapButton.textContent = panel.hidden ? 'Bản đồ vùng trồng' : 'Ẩn bản đồ';
        if (!panel.hidden) {
          initMap();
          resizeMap();
        }
      });
      explorer.addEventListener('click', function (event) {
        var link = event.target.closest('[data-map-region]');
        if (!link || !explorer.contains(link) || event.ctrlKey || event.metaKey || event.shiftKey || event.altKey || !map) return;
        event.preventDefault();
        selectRegion(regionKey(link));
      });
      if (!panel.hidden) initMap();
    }
  });
}());
