# Omarchy WiFi Hotspot Plugin

A QuickShell bar widget for sharing your internet connection as a Wi-Fi hotspot (2.4 GHz / 5 GHz) on Omarchy.

## Features

| Feature | Status |
|---------|--------|
| **Start/Stop Hotspot** | ✅ Works via toggle or CLI |
| **Band Switching** | ✅ Auto / 2.4 GHz / 5 GHz (works while hotspot running) |
| **QR Code Sharing** | ✅ Tap button → centered overlay → phone scans to join |
| **Editable SSID/Password** | ✅ TextFields with Apply buttons |
| **Concurrent AP+STA** | ✅ Single radio: hotspot on `wlo1.ap`, station on `wlo1` |
| **Client Limit** | ✅ Up to 8 concurrent devices |
| **Status Grid** | ✅ Channel, clients, AP interface, upstream info |

## Installation

### Prerequisites
- Omarchy/QuickShell desktop environment
- `hostapd` and `dnsmasq` installed
- Wi-Fi radio `wlo1` (single radio supports concurrent AP+STA)

### Plugin Installation
1. Copy `com.sandy.wifi-hotspot/` to `~/.config/omarchy/plugins/`
2. Ensure the plugin is enabled in `~/.config/omarchy/shell.json` (add to `bar` → `right`)
3. Reload Omarchy shell (log out/in)

### Dependencies
```bash
sudo apt-get install hostapd dnsmasq
# Or your distro's equivalent
```

## Usage

### Via Top Bar
- Click the **Wi-Fi hotspot icon** (`󰤨`/`󰤮`) in the top bar
- Toggle On/Off switch
- Edit SSID/password via TextFields with **Apply** buttons
- Click band pills (Auto / 2.4 / 5) to change frequency
- Tap **Share QR code** (`󰖐`) to show QR code overlay

### Via CLI
```bash
# Start hotspot
omarchy-network-hotspot start

# Start with custom SSID/band
omarchy-network-hotspot start --ssid MyNet --band 5

# Stop hotspot
omarchy-network-hotspot stop

# Check status
omarchy-network-hotspot status
```

### Via IPC (keybinds)
- `omarchy-shell com.sandy.wifi-hotspot start`
- `omarchy-shell com.sandy.wifi-hotspot stop`
- `omarchy-shell com.sandy.wifi-hotspot toggle`

## How It Works

### Single Radio Concurrent AP+STA
Your Wi-Fi radio `wlo1` supports both station mode and AP mode simultaneously:
- **`wlo1`**: Remains as managed station (stays connected to your existing network, e.g., `surya83_wnepal_5`)
- **`wlo1.ap`**: Virtual access-point interface on the **same channel** as the station
- Hotspot runs on `wlo1.ap` while `wlo1` stays connected to the internet
- Client devices connect to `wlo1.ap` and get internet through `wlo1`

### dnsmasq + hostapd + NAT
- **hostapd**: Creates the Wi-Fi AP on `wlo1.ap`
- **dnsmasq**: Provides DHCP (10.42.42.100-200) and DNS
- **iptables**: NAT masquerade shares the upstream internet connection

### QR Code Sharing
- Format: `WIFI:T:WPA;S:SSID;P:password;;`
- Standard format supported by iOS 16+ and Android 10+
- Tap "Share QR code" → centered overlay appears → tap outside to auto-exit → phone scans to join

## Configuration

### Band Selection
- **Auto**: Automatically chooses based on station channel
- **2.4 GHz**: Wider coverage, more interference
- **5 GHz**: Less interference, shorter range

### Client Limit
Default: 8 concurrent stations (configured in hostapd `max_sta` setting)

### State Files
Persistent state stored in `~/.config/omarchy/hotspot/`:
- `ssid` - Hotspot SSID
- `passphrase` - Hotspot password
- `hostapd.conf` - hostapd configuration
- `dnsmasq.leases` - Connected clients lease list

## Troubleshooting

### Hotspot Icon Not Appearing
- Log out/in to reload QML
- Ensure plugin is in `shell.json` → `bar` → `right`
- Check `/tmp/omarchy-shell.log` for QML errors

### Connection Failed
1. Forget the network on your phone and reconnect
2. Verify password: `12345678` (or your custom password)
3. Restart: `omarchy-network-hotspot restart`
4. Check status: `omarchy-network-hotspot status`

### Band Switching Doesn't Work
- Ensure you're running the latest version with the `root.active = false` fix
- Restart hotspot after changing band

### No Internet After Connecting
1. Check hostapd is running: `ps aux | grep hostapd`
2. Check dnsmasq is running: `ps aux | grep dnsmasq`
3. Verify NAT rules: `iptables -L -n -t nat`

## Development

### Project Structure
```
/omarchy-wifi-hotspot/
├── Panel.qml          # QML UI panel
├── Model.js           # Status model and helpers
├── manifest.json      # Plugin metadata
└── README.md          # This file
```

### Adding Features
- **New band options**: Add to `["auto", "2.4", "5"]` in Panel.qml
- **Additional UI**: Add new columns to the KeyboardPanel
- **CLI enhancements**: Modify `~/.local/bin/omarchy-network-hotspot`

### Testing
1. Start hotspot: `omarchy-network-hotspot start`
2. Connect phone with password
3. Test band switching: click 2.4/5 while running
4. Test QR code: tap "Share QR code" button
5. Test stop/start cycle

## License

MIT License - see LICENSE file for details.

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Test thoroughly (start/stop, band change, QR code)
5. Submit a pull request

---

**Built with Omarchy QuickShell**  
**Supports single-radio concurrent AP+STA**  
**Works on 2.4 GHz and 5 GHz bands**
