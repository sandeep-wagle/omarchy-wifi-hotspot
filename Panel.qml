import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Ui
import qs.Commons
import qs.Commons as Commons
import "Model.js" as Model

Panel {
  id: root
  moduleName: "com.sandy.wifi-hotspot"
  ipcTarget: "com.sandy.wifi-hotspot"

  function close() { root.controller.hide() }

  // ------------------------------------------------------------------
  // Status model — refreshed by polling `omarchy-network-hotspot status`
  // ------------------------------------------------------------------
  property var status: ({})
  property bool active: Model.isActive(status)
  property string apIface: status["ap-iface"] || ""
  property string upstream: status.upstream || ""
  property string ssid: status.ssid || "Omarchy-Hotspot"
  property string password: status.password || ""
  property string band: status.band || "auto"
  property string channel: status.channel || ""
  property int clients: Number(status.clients || 0)
  property string takeover: status.takeover || "no"
  property string conn: status.conn || "none"
  property int bandIndex: 0
  property bool cursorActive: false
  property string focusSection: "header"
  property string editSsid: ""
  property string editPassword: ""
  property string homeDir: "/home/sandy"

  property string errorMessage: ""
  property string infoMessage: ""
  property bool busy: false

  function applyStatus(raw) {
    status = Model.parseStatus(raw)
    errorMessage = ""
    root.busy = false
  }

  // ------------------------------------------------------------------
  // Actions
  // ------------------------------------------------------------------
  function startHotspot() {
    if (root.busy || root.active) return
    root.busy = true
    root.errorMessage = ""
    var args = ["sudo", "omarchy-network-hotspot", "start"]
    if (root.startBand && root.startBand !== "auto") {
      args.push("--band")
      args.push(root.startBand)
    }
    if (root.ssid) {
      args.push("--ssid")
      args.push(root.ssid)
    }
    if (root.password) {
      args.push("--password")
      args.push(root.password)
    }
    Quickshell.execDetached(["bash", "-c", args.join(" ") + " >/dev/null 2>&1 &"])
    root.busy = false
  }

  function stopHotspot() {
    root.busy = true
    root.errorMessage = ""
    Quickshell.execDetached(["bash", "-c", "sudo omarchy-network-hotspot stop >/dev/null 2>&1 &"])
    root.busy = false
  }

  function toggleHotspot() {
    if (root.active) root.stopHotspot()
    else root.startHotspot()
  }

  function copyPassword() {
    if (!root.password || !root.bar) return
    Quickshell.execDetached(["bash", "-c", "printf %s " + Util.shellQuote(root.password) + " | wl-copy"])
    root.infoMessage = "Password copied"
    if (root.infoClearTimer.running) root.infoClearTimer.restart()
    else root.infoClearTimer.start()
  }

  function copyQrCode() {
    if (!root.ssid || !root.password || !root.bar) return
    root.busy = true
    // Generate QR code PNG to temp file (background)
    var tmpFile = "/tmp/omary_qr_code.png"
    var uri = "WIFI:T:WPA;S:" + Util.shellQuote(root.ssid) + ";P:" + Util.shellQuote(root.password) + ";;"
    Quickshell.execDetached(["bash", "-c", "qrencode -o " + Util.shellQuote(tmpFile) + " '" + uri + "' >/dev/null 2>&1 &"])
    // Show overlay after brief delay so QR file can be written
    Qt.callLater(function() {
      root.qrImage = tmpFile
      root.qrOverlayOpen = true
    })
    root.busy = false
  }

  function clearInfo() { root.infoMessage = "" }

  function applySsid() {
    var s = root.editSsid || root.ssid || "Omarchy-Hotspot"
    if (s.length < 1 || s.length > 32) { root.errorMessage = "SSID must be 1-32 characters"; return }
    Quickshell.execDetached(["bash", "-c", "printf %s " + Util.shellQuote(s) + " | sudo tee " + Util.shellQuote(root.homeDir + "/.config/omarchy/hotspot/ssid") + " >/dev/null"])
    root.ssid = s
    root.editSsid = s
    root.infoMessage = "SSID saved"
    if (root.infoClearTimer.running) root.infoClearTimer.restart()
    else root.infoClearTimer.start()
  }

  function applyPassword() {
    var p = root.editPassword || root.password || ""
    if (p.length > 0 && (p.length < 8 || p.length > 63)) { root.errorMessage = "Password must be 8-63 characters"; return }
    Quickshell.execDetached(["bash", "-c", "printf %s " + Util.shellQuote(p) + " | sudo tee " + Util.shellQuote(root.homeDir + "/.config/omarchy/hotspot/passphrase") + " >/dev/null"])
    root.password = p
    root.editPassword = p
    root.infoMessage = "Password saved"
    if (root.infoClearTimer.running) root.infoClearTimer.restart()
    else root.infoClearTimer.start()
  }

  // ------------------------------------------------------------------
  // Band selection helpers
  // ------------------------------------------------------------------
  function selectBandByDelta(delta) {
    var bands = ["auto", "2.4", "5"]
    bandIndex = Math.max(0, Math.min(bands.length - 1, bandIndex + delta))
    root.startBand = bands[bandIndex]
  }

  function setBand(band) {
    root.startBand = band
    root.bandIndex = ["auto", "2.4", "5"].indexOf(band)
    if (bandIndex < 0) bandIndex = 0
    if (root.active) root.restartHotspot()
  }

function restartHotspot() {
    root.stopHotspot()
    root.busy = false
    // Force active to false so startHotspot can proceed
    root.active = false
    root.errorMessage = ""
    Qt.callLater(function() { root.startHotspot() })
  }

  // ------------------------------------------------------------------
  // IPC for external callers (e.g. keybinds)
  // ------------------------------------------------------------------
  ShellIpc {
    target: "com.sandy.wifi-hotspot"
    function start() { root.startHotspot() }
    function stop() { root.stopHotspot() }
    function toggle() { root.toggleHotspot() }
  }

  // ------------------------------------------------------------------
  // Status polling
  // ------------------------------------------------------------------
  Timer {
    id: statusPoll
    interval: 1000
    repeat: true
    running: root.opened
    onTriggered: if (!statusProc.running) statusProc.running = true
  }

  Process {
    id: statusProc
    command: ["omarchy-network-hotspot", "status"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyStatus(text)
    }
  }

  Timer {
    id: infoClearTimer
    interval: 2500
    repeat: false
    onTriggered: root.clearInfo()
  }

  // ------------------------------------------------------------------
  // Bar widget
  // ------------------------------------------------------------------
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.active ? "󰤨" : "󰤮"
    active: root.active || root.busy
    tooltipText: root.active
      ? ("Wi-Fi Hotspot · " + root.ssid)
      : Commons.I18n.t("hotspot.startHotspot", "Start Wi-Fi Hotspot")
    onPressed: function(b) {
      if (root.opened) root.close()
      else root.open()
    }
  }

  // ------------------------------------------------------------------
  // Popup panel
  // ------------------------------------------------------------------
  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: panel.loadedContent
    contentWidth: panel.fittedContentWidth(Style.space(380))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight)

    content: PanelKeyCatcher {
      id: keyCatcher
      implicitHeight: column.implicitHeight
      anchors.fill: parent

      onMoveRequested: function(dx, dy) {
        if (!root.cursorActive) root.cursorActive = true
        if (dy !== 0) {
          if (root.focusSection === "header") {
            if (dy > 0) root.focusSection = "band"
          } else if (root.focusSection === "band") {
            if (dy < 0) root.focusSection = "header"
            else root.focusSection = "info"
          } else {
            if (dy < 0) root.focusSection = "band"
          }
        }
        if (dx !== 0 && root.focusSection === "band") root.selectBandByDelta(dx)
      }
      onActivateRequested: {
        if (!root.cursorActive) return
        if (root.focusSection === "header") root.toggleHotspot()
        else if (root.focusSection === "band") root.activateBand()
      }
      onCloseRequested: root.close()
    }

    Column {
      id: column
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.top: parent.top
      spacing: Style.space(12)

      // ---------- Hero: icon · title · state · toggle ----------
      Item {
        width: parent.width
        implicitHeight: Math.max(heroIcon.implicitHeight, heroLabels.implicitHeight, toggle.implicitHeight)

        Text {
          id: heroIcon
          textFormat: Text.PlainText
          text: root.active ? "󰤨" : "󰤮"
          color: root.active ? "#ffffff" : Qt.darker("#ffffff", 1.4)
          font.family: Style.font.family
          font.pixelSize: Style.font.display
          anchors.left: parent.left
          anchors.verticalCenter: parent.verticalCenter
        }

        RowLayout {
          id: heroActions
          spacing: Style.space(8)
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter

          ToggleSwitch {
            id: toggle
            checked: root.active
            busy: root.busy
            hasCursor: root.cursorActive && root.focusSection === "header"
            foreground: "#ffffff"
            Layout.alignment: Qt.AlignVCenter
            onHovered: function(on) {
              if (!on) return
              root.cursorActive = true
              root.focusSection = "header"
            }
            onToggled: root.toggleHotspot()

            PanelToolTip {
              visible: toggle.containsMouse
              text: root.active ? Commons.I18n.t("hotspot.stopHotspot", "Stop hotspot")
                : Commons.I18n.t("hotspot.startHotspot", "Start hotspot")
              fontFamily: Style.font.family
            }
          }
        }

        Column {
          id: heroLabels
          anchors.left: heroIcon.right
          anchors.leftMargin: Style.space(10)
          anchors.right: parent.right
          anchors.rightMargin: heroActions.width > 0 ? heroActions.width + Style.space(12) : 0
          anchors.verticalCenter: parent.verticalCenter
          spacing: Style.space(2)

          Text {
            textFormat: Text.PlainText
            width: parent.width
            text: root.active ? ("Wi-Fi Hotspot · " + root.ssid) : Commons.I18n.t("hotspot.stopped", "Hotspot stopped")
            color: "#ffffff"
            font.family: Style.font.family
            font.pixelSize: Style.font.title
            font.bold: true
            elide: Text.ElideRight
          }
          Text {
            textFormat: Text.PlainText
            width: parent.width
            text: root.active ? (
              (root.upstream ? Commons.I18n.t("hotspot.sharingFrom", "Sharing %1").arg(root.upstream) : "")
              + (root.band && root.band !== "auto" ? " · " + Model.bandLabel(root.band, Commons.I18n.t, Commons.I18n.formatNumber) : "")
            ) : ""
            visible: text !== ""
            color: Qt.darker("#ffffff", 1.4)
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            font.bold: true
            font.letterSpacing: 1.2
            elide: Text.ElideRight
          }
        }
      }

      // ---------- SSID ----------
      Column {
        width: parent.width
        spacing: Style.space(6)

        PanelSectionHeader {
          text: Commons.I18n.t("hotspot.networkName", "Network name (SSID)")
          foreground: "#ffffff"
          fontFamily: Style.font.family
        }

        Row {
          width: parent.width
          spacing: Style.space(6)

          TextField {
            id: ssidField
            text: root.editSsid || root.ssid || "Omarchy-Hotspot"
            placeholderText: "Omarchy-Hotspot"
            font.family: Style.font.family
            font.pixelSize: Style.font.body
            foreground: "#ffffff"
            horizontalPadding: Style.spacing.controlGap
            verticalPadding: Style.spacing.controlPaddingY
            Layout.fillWidth: true
            enabled: !root.busy
            onEditingFinished: root.applySsid()
            onTextChanged: if (text !== root.editSsid) root.editSsid = text
          }

          PanelActionButton {
            iconText: root.editSsid ? "󰈉" : "󰈈"
            tooltipText: root.editSsid ? Commons.I18n.t("common.apply", "Apply")
              : Commons.I18n.t("common.edit", "Edit SSID")
            foreground: "#ffffff"
            fontFamily: Style.font.family
            enabled: root.editSsid !== "" && !root.busy
            onClicked: root.applySsid()
          }

          PanelActionButton {
            iconText: "󰘔"
            tooltipText: Commons.I18n.t("common.copy", "Copy SSID")
            foreground: "#ffffff"
            fontFamily: Style.font.family
            onClicked: Quickshell.execDetached(["bash", "-c", "printf %s " + Util.shellQuote(root.ssid) + " | wl-copy"])
          }
        }
      }

      // ---------- Password (clear text, copyable) ----------
      Column {
        width: parent.width
        spacing: Style.space(6)

        PanelSectionHeader {
          text: Commons.I18n.t("hotspot.password", "Hotspot password")
          foreground: "#ffffff"
          fontFamily: Style.font.family
        }

        Row {
          width: parent.width
          spacing: Style.space(6)

          TextField {
            id: passField
            text: root.editPassword || root.password || ""
            placeholderText: "—"
            font.family: Style.font.family
            font.pixelSize: Style.font.body
            foreground: "#ffffff"
            horizontalPadding: Style.spacing.controlGap
            verticalPadding: Style.spacing.controlPaddingY
            Layout.fillWidth: true
            enabled: !root.busy
            onEditingFinished: root.applyPassword()
            onTextChanged: if (text !== root.editPassword) root.editPassword = text
          }

          PanelActionButton {
            iconText: root.editPassword ? "󰈉" : "󰈈"
            tooltipText: root.editPassword ? Commons.I18n.t("common.apply", "Apply")
              : Commons.I18n.t("common.edit", "Edit password")
            foreground: "#ffffff"
            fontFamily: Style.font.family
            enabled: root.editPassword !== "" && !root.busy
            onClicked: root.applyPassword()
          }

          PanelActionButton {
            iconText: root.password ? "󰘔" : "󰌾"
            tooltipText: root.password ? Commons.I18n.t("common.copy", "Copy password")
              : Commons.I18n.t("hotspot.noPassword", "No password yet — start the hotspot to generate one")
            foreground: "#ffffff"
            fontFamily: Style.font.family
            enabled: !!root.password && !root.busy
            onClicked: root.copyPassword()
          }

          PanelActionButton {
            iconText: "󰖐"
            tooltipText: Commons.I18n.t("hotspot.shareQr", "Share QR code")
            foreground: "#ffffff"
            fontFamily: Style.font.family
            enabled: root.active && !root.busy
            onClicked: root.copyQrCode()
          }
        }
      }

      // ---------- Band selector ----------
      PanelSeparator {
        foreground: "#ffffff"
      }

      Column {
        width: parent.width
        spacing: Style.space(10)

        PanelSectionHeader {
          text: Commons.I18n.t("hotspot.band", "Band")
          foreground: "#ffffff"
          fontFamily: Style.font.family
        }

        Row {
          id: bandRow
          width: parent.width
          spacing: Style.space(6)

          readonly property int count: 3
          readonly property real cellWidth: (width - spacing * (count - 1)) / count

          Repeater {
            model: ["auto", "2.4", "5"]

            delegate: Item {
              required property var modelData
              required property int index
              width: bandRow.cellWidth
              height: bandPill.implicitHeight

              BandPill {
                id: bandPill
                band: modelData
                slot: index
                width: parent.width
                active: root.band === modelData
                selected: root.startBand === modelData
                hasCursor: root.cursorActive && root.focusSection === "band" && root.bandIndex === slot
                onClicked: root.setBand(modelData)

                onHovered: function(isHovered) {
                  if (!isHovered) return
                  root.cursorActive = true
                  root.focusSection = "band"
                  root.bandIndex = pill.slot
                }
              }
            }
          }
        }
      }

      // ---------- Info grid ----------
      Column {
        width: parent.width
        spacing: Style.spacing.labelGap
        visible: root.active

        GridLayout {
          width: parent.width
          columns: 4
          columnSpacing: Style.space(20)
          rowSpacing: Style.spacing.labelGap

          InfoLabel { text: Commons.I18n.t("hotspot.channel", "Channel") }
          DetailValue { text: root.channel || "—" }

          InfoLabel { text: Commons.I18n.t("hotspot.clients", "Clients") }
          DetailValue { text: root.clients }

          InfoLabel { text: Commons.I18n.t("hotspot.apInterface", "AP interface") }
          DetailValue { text: root.apIface || "—" }

          InfoLabel { text: Commons.I18n.t("hotspot.upstream", "Internet from") }
          DetailValue { text: root.upstream || "—" }
        }
      }

      // ---------- Status / error ----------
        BorderSurface {
        visible: root.errorMessage !== "" || root.infoMessage !== ""
        anchors.left: parent.left
        anchors.right: parent.right
        height: Style.spacing.controlHeight
        color: root.errorMessage !== "" ? "#ef5350" : "#ffffff"
        borderSpec: root.errorMessage !== "" ? Border.controlSpec("urgent", "#ef5350", "#ef5350")
          : Border.controlSpec("normal", "#ffffff", Commons.Color.accent)
        radius: Style.cornerRadius

        Text {
          anchors.fill: parent
          horizontalAlignment: Text.AlignHCenter
          verticalAlignment: Text.AlignVCenter
          text: root.errorMessage !== "" ? root.errorMessage : root.infoMessage
          color: root.errorMessage !== "" ? "#ef5350" : "#ffffff"
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }
      }
    }   // Column
  }   // KeyboardPanel

  // ------------------------------------------------------------------
  // Components
  // ------------------------------------------------------------------
  component BandPill: Button {
    id: pill
    required property string band
    required property int slot

    text: band === "auto" ? Commons.I18n.t("hotspot.bandAuto", "Auto") : Model.bandLabel(band, Commons.I18n.t, Commons.I18n.formatNumber)
    tooltipText: Model.bandTooltip(band, Commons.I18n.t, Commons.I18n.formatNumber)
    fontSize: Style.font.bodySmall
    foreground: "#ffffff"
    fontFamily: Style.font.family
    horizontalPadding: Style.spacing.controlPaddingX
    verticalPadding: Style.spacing.controlPaddingY + Style.space(2)
    bordered: true

    active: root.band === band
    selected: root.startBand === band
    hasCursor: root.cursorActive && root.focusSection === "band" && root.bandIndex === slot
  }

  component DetailValue: InfoValue {
    property string text: ""
    Layout.fillWidth: true
    horizontalAlignment: Text.AlignRight
  }

  // ------------------------------------------------------------------
  // QR code overlay component
  // ------------------------------------------------------------------
  Dialog {
    id: qrDialog
    visible: root.qrOverlayOpen
    anchors.fill: parent
    modal: true
    accepted: root.qrOverlayOpen = false
    rejected: root.qrOverlayOpen = false

    // Background dim
    Item {
      anchors.fill: parent
      color: "#00000080"
      MouseArea {
        anchors.fill: parent
        onClicked: root.qrOverlayOpen = false
      }
    }

    // QR code image
    Item {
      anchors.centerIn: parent
      width: Math.min(parent.width, parent.height) * 0.8
      height: width

      Image {
        id: qrImageItem
        anchors.fill: parent
        source: root.qrImage || ""
        fillMode: Image.PreserveAspectFit
        smooth: true
      }

      // Close button
      Button {
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        text: "✕"
        fontSize: Style.font.display
        foreground: "#ffffff"
        onClicked: root.qrOverlayOpen = false
      }
    }
  }

  component InfoLabel: Text {
    textFormat: Text.PlainText
    color: "#ffffff"
    opacity: 0.6
    font.family: Style.font.family
    font.pixelSize: Style.font.bodySmall
  }

  component InfoValue: Text {
    textFormat: Text.PlainText
    color: "#ffffff"
    font.family: Style.font.family
    font.pixelSize: Style.font.bodySmall
  }
}   // Panel
