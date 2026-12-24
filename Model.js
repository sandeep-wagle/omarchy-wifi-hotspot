// Parses `omarchy-network-hotspot status` output: tab-separated `key\tvalue` lines.
function parseStatus(raw) {
  var next = {}
  var lines = String(raw || "").split("\n")
  for (var i = 0; i < lines.length; i++) {
    var line = lines[i]
    if (!line) continue
    var idx = line.indexOf("\t")
    if (idx === -1) continue
    var key = line.substring(0, idx)
    var value = line.substring(idx + 1)
    next[key] = value
  }
  return next
}

function isActive(status) {
  return !!(status && status.active === "yes")
}

function bandLabel(band, tr, fmt) {
  var t = typeof tr === "function" ? tr : function(key, english) { return english }
  if (!band || band === "auto") return t("hotspot.bandAuto", "Auto")
  if (!band) return ""
  var number = Number(band)
  return (isFinite(number) ? formatter(fmt)(number) : band) + "ghz"
}

function bandTooltip(band, tr, fmt) {
  var t = typeof tr === "function" ? tr : function(key, english) { return english }
  if (!band || band === "auto") return t("hotspot.bandAutoTooltip", "Let the hotspot pick the band")
  return t("hotspot.stayOnBand", "Broadcast on %1").replace("%1", bandLabel(band, tr, fmt))
}

function formatter(fmt) {
  return typeof fmt === "function" ? fmt : function(v) { return String(v) }
}

if (typeof module !== "undefined") {
  module.exports = {
    parseStatus: parseStatus,
    isActive: isActive,
    bandLabel: bandLabel,
    bandTooltip: bandTooltip
  }
}
