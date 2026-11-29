// Nếu khách truy cập từ nước ngoài (không phải VN) thì hiện thêm ghi chú
// "MoMo chỉ hỗ trợ VN" bên cạnh block MoMo — không bao giờ ẩn nội dung
// chính, vì định vị IP có thể nhận diện sai quốc gia.
// Dùng ipwho.is (free, không key), cache localStorage 24h.
(function () {
  var KEY = "geo-cc"; // qua SiteStorage → key thật 'yedas-geo-cc'
  var TTL = 24 * 60 * 60 * 1000;

  function mark(cc) {
    if (cc === "VN") return;
    var intlBlocks = document.querySelectorAll(".geo-intl");
    for (var j = 0; j < intlBlocks.length; j++) {
      intlBlocks[j].classList.add("geo-show");
    }
  }

  var cached = SiteStorage.getJSON(KEY);
  if (cached && Date.now() - cached.t < TTL) {
    mark(cached.cc);
    return;
  }

  fetch("https://ipwho.is/")
    .then(function (r) { return r.json(); })
    .then(function (d) {
      var cc = d && d.success ? d.country_code : "VN";
      SiteStorage.setJSON(KEY, { cc: cc, t: Date.now() });
      mark(cc);
    })
    .catch(function () {});
})();
