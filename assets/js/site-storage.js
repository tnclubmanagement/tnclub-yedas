// Lớp lưu trữ dùng chung cho site: bọc localStorage với prefix
// 'yedas-', try/catch an toàn và fallback in-memory khi storage
// bị chặn (private mode, tắt cookie). Code khác gọi SiteStorage.*
// thay vì đụng localStorage trực tiếp.
// ĐỊNH HƯỚNG: đây là điểm seam cho tính năng tài khoản sau này —
// khi có đăng nhập, đổi ruột module này để sync dữ liệu về server
// (vd thêm push/pull async, key theo user) mà call site không đổi.
// Dùng: SiteStorage.get('map-weather', 'on') · SiteStorage.setJSON('map-filters', {...})
// Lưu ý: key truyền vào KHÔNG kèm prefix — 'map-weather' sẽ ghi vào
// localStorage dưới tên 'yedas-map-weather'.
(function (root) {
  var PREFIX = 'yedas-';
  var mem = {}; // fallback khi localStorage không dùng được

  function get(k, dflt) {
    try {
      var v = localStorage.getItem(PREFIX + k);
      return v == null ? (PREFIX + k in mem ? mem[PREFIX + k] : dflt) : v;
    } catch (e) {
      return PREFIX + k in mem ? mem[PREFIX + k] : dflt;
    }
  }

  function set(k, v) {
    v = String(v);
    mem[PREFIX + k] = v;
    try { localStorage.setItem(PREFIX + k, v); } catch (e) {}
  }

  function getJSON(k, dflt) {
    var v = get(k);
    if (v == null) return dflt;
    try { return JSON.parse(v); } catch (e) { return dflt; }
  }

  function remove(k) {
    delete mem[PREFIX + k];
    try { localStorage.removeItem(PREFIX + k); } catch (e) {}
  }

  root.SiteStorage = {
    get: get,
    set: set,
    getJSON: getJSON,
    setJSON: function (k, o) { set(k, JSON.stringify(o)); },
    remove: remove
  };
})(typeof window !== 'undefined' ? window : globalThis);
