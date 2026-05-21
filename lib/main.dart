import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';

void main() {
  runApp(const SmartAquariumApp());
}

class SmartAquariumApp extends StatelessWidget {
  const SmartAquariumApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Smart Aquarium',
      home: LoginPage(),
    );
  }
}

class AquariumData {
  double waterLevel;
  double temperature;
  double ph;
  double turbidity;
  String mode;
  String pumpStatus;
  String valveStatus;

  AquariumData({
    this.waterLevel = 75,
    this.temperature = 27,
    this.ph = 7.1,
    this.turbidity = 12,
    this.mode = 'MANUAL',
    this.pumpStatus = 'OFF',
    this.valveStatus = 'OFF',
  });
}

class MqttService {
  final String broker = 'broker.hivemq.com';
  final int port = 1883;
  final String clientId =
      'smart_aquarium_mobile_${DateTime.now().millisecondsSinceEpoch}';

  final String topicControl = 'smartaquarium/control';
  final String topicMonitoring = 'smartaquarium/monitoring';
  final String topicNotification = 'smartaquarium/notification';

  MqttServerClient? client;

  Future<bool> connect({
    required Function(Map<String, dynamic>) onMonitoring,
    required Function(String) onNotification,
    required Function(bool) onConnectionChanged,
  }) async {
    client = MqttServerClient(broker, clientId);
    client!.port = port;
    client!.keepAlivePeriod = 20;
    client!.logging(on: false);

    client!.onConnected = () => onConnectionChanged(true);
    client!.onDisconnected = () => onConnectionChanged(false);

    client!.connectionMessage = MqttConnectMessage()
        .withClientIdentifier(clientId)
        .startClean()
        .withWillQos(MqttQos.atLeastOnce);

    try {
      await client!.connect();
    } catch (_) {
      client?.disconnect();
      return false;
    }

    if (client!.connectionStatus?.state == MqttConnectionState.connected) {
      client!.subscribe(topicMonitoring, MqttQos.atLeastOnce);
      client!.subscribe(topicNotification, MqttQos.atLeastOnce);

      client!.updates?.listen((events) {
        final received = events.first;
        final payload = received.payload as MqttPublishMessage;
        final message =
            MqttPublishPayload.bytesToStringAsString(payload.payload.message);

        if (received.topic == topicMonitoring) {
          try {
            final decoded = jsonDecode(message);
            if (decoded is Map<String, dynamic>) {
              onMonitoring(decoded);
            }
          } catch (_) {}
        }

        if (received.topic == topicNotification) {
          onNotification(message);
        }
      });

      return true;
    }

    return false;
  }

  void publish(Map<String, dynamic> payload) {
    if (client == null ||
        client!.connectionStatus?.state != MqttConnectionState.connected) {
      return;
    }

    final builder = MqttClientPayloadBuilder();
    builder.addString(jsonEncode(payload));

    client!.publishMessage(
      topicControl,
      MqttQos.atLeastOnce,
      builder.payload!,
    );
  }

  void disconnect() {
    try {
      client?.disconnect();
    } catch (_) {}
  }
}

class NotificationService {
  final FlutterLocalNotificationsPlugin notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  Future<void> init() async {
    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const settings = InitializationSettings(
      android: androidSettings,
    );

    await notificationsPlugin.initialize(settings);
  }

  Future<bool> requestPermission() async {
    final status = await Permission.notification.request();
    return status.isGranted;
  }

  Future<void> showNotification(String title, String body) async {
    const androidDetails = AndroidNotificationDetails(
      'smart_aquarium_channel',
      'Smart Aquarium Notification',
      channelDescription: 'Notifikasi sistem Smart Aquarium',
      importance: Importance.high,
      priority: Priority.high,
    );

    const details = NotificationDetails(android: androidDetails);

    await notificationsPlugin.show(
      1,
      title,
      body,
      details,
    );
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final usernameController = TextEditingController();
  final passwordController = TextEditingController();
  bool isDarkMode = true;

  void login() {
    if (usernameController.text.isEmpty || passwordController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Username dan password wajib diisi')),
      );
      return;
    }

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => DashboardPage(
          username: usernameController.text,
          initialDarkMode: isDarkMode,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bg = isDarkMode ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9);
    final card = isDarkMode ? const Color(0xFF1E293B) : Colors.white;
    final text = isDarkMode ? Colors.white : const Color(0xFF0F172A);
    final subText =
        isDarkMode ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return Scaffold(
      backgroundColor: bg,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: card,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.15),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                )
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Align(
                  alignment: Alignment.topRight,
                  child: IconButton(
                    onPressed: () {
                      setState(() {
                        isDarkMode = !isDarkMode;
                      });
                    },
                    icon: Icon(
                      isDarkMode ? Icons.light_mode : Icons.dark_mode,
                      color: text,
                    ),
                  ),
                ),
                const Icon(
                  Icons.water_drop_rounded,
                  color: Color(0xFF38BDF8),
                  size: 64,
                ),
                const SizedBox(height: 12),
                Text(
                  'Smart Aquarium',
                  style: TextStyle(
                    color: text,
                    fontSize: 27,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Water Drain Control System',
                  style: TextStyle(color: subText),
                ),
                const SizedBox(height: 26),
                CustomTextField(
                  controller: usernameController,
                  hint: 'Username',
                  icon: Icons.person_outline,
                  obscure: false,
                  isDarkMode: isDarkMode,
                ),
                const SizedBox(height: 14),
                CustomTextField(
                  controller: passwordController,
                  hint: 'Password',
                  icon: Icons.lock_outline,
                  obscure: true,
                  isDarkMode: isDarkMode,
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: login,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2563EB),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Login',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                )
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class DashboardPage extends StatefulWidget {
  final String username;
  final bool initialDarkMode;

  const DashboardPage({
    super.key,
    required this.username,
    required this.initialDarkMode,
  });

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  final AquariumData data = AquariumData();
  final MqttService mqttService = MqttService();
  final NotificationService notificationService = NotificationService();

  bool isConnected = false;
  bool notificationEnabled = false;
  bool isDarkMode = true;

  List<String> logs = [];

  @override
  void initState() {
    super.initState();
    isDarkMode = widget.initialDarkMode;
    notificationService.init();
    connectMqtt();
  }

  Future<void> connectMqtt() async {
    addLog('Menghubungkan ke MQTT broker...');

    final connected = await mqttService.connect(
      onMonitoring: handleMonitoringData,
      onNotification: handleNotification,
      onConnectionChanged: (value) {
        if (!mounted) return;
        setState(() {
          isConnected = value;
        });
      },
    );

    if (!mounted) return;

    setState(() {
      isConnected = connected;
    });

    if (connected) {
      addLog('Berhasil terhubung ke MQTT');
    } else {
      addLog('Gagal terhubung ke MQTT');
    }
  }

  void handleMonitoringData(Map<String, dynamic> payload) {
    if (!mounted) return;

    setState(() {
      data.waterLevel =
          double.tryParse('${payload['waterLevel'] ?? data.waterLevel}') ??
              data.waterLevel;
      data.temperature =
          double.tryParse('${payload['temperature'] ?? data.temperature}') ??
              data.temperature;
      data.ph = double.tryParse('${payload['ph'] ?? data.ph}') ?? data.ph;
      data.turbidity =
          double.tryParse('${payload['turbidity'] ?? data.turbidity}') ??
              data.turbidity;
      data.mode = '${payload['mode'] ?? data.mode}';
      data.pumpStatus = '${payload['pumpStatus'] ?? data.pumpStatus}';
      data.valveStatus = '${payload['valveStatus'] ?? data.valveStatus}';
    });

    if (notificationEnabled && data.waterLevel < 25) {
      showInfo('Peringatan: level air terlalu rendah');
    }

    if (notificationEnabled && data.temperature > 31) {
      showInfo('Peringatan: suhu air terlalu tinggi');
    }
  }

  void handleNotification(String message) {
    addLog(message);

    if (notificationEnabled) {
      showInfo(message);
    }
  }

  void showInfo(String message) async {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );

    if (notificationEnabled) {
      await notificationService.showNotification(
        'Smart Aquarium',
        message,
      );
    }
  }

  void addLog(String text) {
    if (!mounted) return;

    final now = DateTime.now();
    final time =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    setState(() {
      logs.insert(0, '$time - $text');
      if (logs.length > 8) {
        logs = logs.take(8).toList();
      }
    });
  }

  void toggleTheme() {
    setState(() {
      isDarkMode = !isDarkMode;
    });
  }

  void setMode(String mode) {
    setState(() {
      data.mode = mode;
    });

    mqttService.publish({
      'type': 'SET_MODE',
      'mode': mode,
    });

    addLog('Mode diubah ke $mode');
  }

  void setPump(String status) {
    if (data.mode == 'AUTO') {
      showInfo('Tombol ON/OFF hanya aktif pada mode manual');
      return;
    }

    setState(() {
      data.pumpStatus = status;
    });

    mqttService.publish({
      'type': 'SET_DEVICE',
      'device': 'PUMP',
      'state': status,
    });

    addLog('Pompa $status');
  }

  void logout() {
    try {
      mqttService.disconnect();
    } catch (_) {}

    if (!mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginPage()),
      (route) => false,
    );
  }

  @override
  void dispose() {
    try {
      mqttService.disconnect();
    } catch (_) {}
    super.dispose();
  }

  Color get bgColor =>
      isDarkMode ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9);

  Color get cardColor => isDarkMode ? const Color(0xFF1E293B) : Colors.white;

  Color get secondCard =>
      isDarkMode ? const Color(0xFF334155) : const Color(0xFFE2E8F0);

  Color get textColor =>
      isDarkMode ? Colors.white : const Color(0xFF0F172A);

  Color get subTextColor =>
      isDarkMode ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              header(),
              const SizedBox(height: 18),
              connectionCard(),
              const SizedBox(height: 16),
              modeCard(),
              const SizedBox(height: 16),
              controlCard(),
              const SizedBox(height: 16),
              monitoringGrid(),
              const SizedBox(height: 16),
              notificationCard(),
              const SizedBox(height: 16),
              logCard(),
            ],
          ),
        ),
      ),
    );
  }

  Widget header() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Smart Aquarium',
              style: TextStyle(
                color: textColor,
                fontSize: 26,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              'Halo, ${widget.username}',
              style: TextStyle(color: subTextColor),
            ),
          ],
        ),
        Row(
          children: [
            IconButton(
              onPressed: toggleTheme,
              icon: Icon(
                isDarkMode ? Icons.light_mode : Icons.dark_mode,
                color: textColor,
              ),
              style: IconButton.styleFrom(
                backgroundColor: cardColor,
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              onPressed: logout,
              icon: Icon(Icons.logout_rounded, color: textColor),
              style: IconButton.styleFrom(
                backgroundColor: cardColor,
              ),
            ),
          ],
        )
      ],
    );
  }

  Widget connectionCard() {
    return DashboardCard(
      title: null,
      isDarkMode: isDarkMode,
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor:
                isConnected ? const Color(0xFF22C55E) : const Color(0xFFEF4444),
            child: Icon(
              isConnected ? Icons.wifi_rounded : Icons.wifi_off_rounded,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Status Koneksi',
                  style: TextStyle(
                    color: textColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  isConnected
                      ? 'Terhubung ke broker MQTT'
                      : 'Belum terhubung ke MQTT',
                  style: TextStyle(color: subTextColor),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget modeCard() {
    return DashboardCard(
      title: 'Mode Operasi',
      isDarkMode: isDarkMode,
      child: Row(
        children: [
          Expanded(
            child: ModeButton(
              label: 'Otomatis',
              icon: Icons.autorenew_rounded,
              active: data.mode == 'AUTO',
              isDarkMode: isDarkMode,
              onTap: () => setMode('AUTO'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: ModeButton(
              label: 'Manual',
              icon: Icons.tune_rounded,
              active: data.mode == 'MANUAL',
              isDarkMode: isDarkMode,
              onTap: () => setMode('MANUAL'),
            ),
          ),
        ],
      ),
    );
  }

  Widget controlCard() {
    return DashboardCard(
      title: 'Kontrol Pompa',
      isDarkMode: isDarkMode,
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: PowerButton(
                  label: 'ON',
                  icon: Icons.power_settings_new_rounded,
                  color: const Color(0xFF22C55E),
                  onTap: () => setPump('ON'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: PowerButton(
                  label: 'OFF',
                  icon: Icons.power_off_rounded,
                  color: const Color(0xFFEF4444),
                  onTap: () => setPump('OFF'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Status pompa: ${data.pumpStatus}',
            style: TextStyle(color: subTextColor),
          ),
        ],
      ),
    );
  }

  Widget monitoringGrid() {
    return DashboardCard(
      title: 'Monitoring Realtime',
      isDarkMode: isDarkMode,
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          MonitorItem(
            label: 'Level Air',
            value: '${data.waterLevel.toStringAsFixed(0)}%',
            icon: Icons.water_rounded,
            isDarkMode: isDarkMode,
          ),
          MonitorItem(
            label: 'Suhu',
            value: '${data.temperature.toStringAsFixed(1)} °C',
            icon: Icons.thermostat_rounded,
            isDarkMode: isDarkMode,
          ),
          MonitorItem(
            label: 'pH Air',
            value: data.ph.toStringAsFixed(1),
            icon: Icons.science_rounded,
            isDarkMode: isDarkMode,
          ),
          MonitorItem(
            label: 'Kekeruhan',
            value: '${data.turbidity.toStringAsFixed(0)} NTU',
            icon: Icons.opacity_rounded,
            isDarkMode: isDarkMode,
          ),
          MonitorItem(
            label: 'Valve',
            value: data.valveStatus,
            icon: Icons.settings_input_component_rounded,
            isDarkMode: isDarkMode,
          ),
          MonitorItem(
            label: 'Mode',
            value: data.mode,
            icon: Icons.dashboard_customize_rounded,
            isDarkMode: isDarkMode,
          ),
        ],
      ),
    );
  }

  Widget notificationCard() {
    return DashboardCard(
      title: null,
      isDarkMode: isDarkMode,
      child: Row(
        children: [
          const Icon(
            Icons.notifications_active_rounded,
            color: Color(0xFF38BDF8),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Notifikasi Peringatan',
              style: TextStyle(
                color: textColor,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Switch(
            value: notificationEnabled,
            activeColor: const Color(0xFF38BDF8),
            onChanged: (value) async {
              if (value) {
                final allowed = await notificationService.requestPermission();

                if (!allowed) {
                  setState(() {
                    notificationEnabled = false;
                  });

                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Izin notifikasi ditolak. Aktifkan lewat pengaturan HP.',
                      ),
                    ),
                  );
                  return;
                }
              }

              setState(() {
                notificationEnabled = value;
              });

              showInfo(
                value ? 'Notifikasi aktif' : 'Notifikasi dimatikan',
              );
            },
          )
        ],
      ),
    );
  }

  Widget logCard() {
    return DashboardCard(
      title: 'Log Aktivitas',
      isDarkMode: isDarkMode,
      child: logs.isEmpty
          ? Text(
              'Belum ada aktivitas.',
              style: TextStyle(color: subTextColor),
            )
          : Column(
              children: logs
                  .map(
                    (log) => Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: secondCard,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        log,
                        style: TextStyle(
                          color: textColor,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
    );
  }
}

class DashboardCard extends StatelessWidget {
  final String? title;
  final Widget child;
  final bool isDarkMode;

  const DashboardCard({
    super.key,
    this.title,
    required this.child,
    required this.isDarkMode,
  });

  @override
  Widget build(BuildContext context) {
    final cardColor = isDarkMode ? const Color(0xFF1E293B) : Colors.white;
    final borderColor =
        isDarkMode ? const Color(0xFF334155) : const Color(0xFFCBD5E1);
    final textColor = isDarkMode ? Colors.white : const Color(0xFF0F172A);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null) ...[
            Text(
              title!,
              style: TextStyle(
                color: textColor,
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 14),
          ],
          child,
        ],
      ),
    );
  }
}

class MonitorItem extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final bool isDarkMode;

  const MonitorItem({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.isDarkMode,
  });

  @override
  Widget build(BuildContext context) {
    final boxColor =
        isDarkMode ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final textColor = isDarkMode ? Colors.white : const Color(0xFF0F172A);
    final subTextColor =
        isDarkMode ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return Container(
      width: (MediaQuery.of(context).size.width - 72) / 2,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: boxColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: const Color(0xFF38BDF8), size: 24),
          const SizedBox(height: 12),
          Text(
            label,
            style: TextStyle(
              color: subTextColor,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: textColor,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class ModeButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool active;
  final bool isDarkMode;
  final VoidCallback onTap;

  const ModeButton({
    super.key,
    required this.label,
    required this.icon,
    required this.active,
    required this.isDarkMode,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final inactiveColor =
        isDarkMode ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final inactiveText =
        isDarkMode ? Colors.white : const Color(0xFF0F172A);

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: active ? const Color(0xFF2563EB) : inactiveColor,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              color: active ? Colors.white : inactiveText,
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                color: active ? Colors.white : inactiveText,
                fontWeight: FontWeight.bold,
              ),
            )
          ],
        ),
      ),
    );
  }
}

class PowerButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const PowerButton({
    super.key,
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ElevatedButton.icon(
      onPressed: onTap,
      icon: Icon(icon),
      label: Text(label),
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        minimumSize: const Size(double.infinity, 52),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
    );
  }
}

class CustomTextField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final IconData icon;
  final bool obscure;
  final bool isDarkMode;

  const CustomTextField({
    super.key,
    required this.controller,
    required this.hint,
    required this.icon,
    required this.obscure,
    required this.isDarkMode,
  });

  @override
  Widget build(BuildContext context) {
    final fillColor =
        isDarkMode ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final textColor = isDarkMode ? Colors.white : const Color(0xFF0F172A);
    final hintColor =
        isDarkMode ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return TextField(
      controller: controller,
      obscureText: obscure,
      style: TextStyle(color: textColor),
      decoration: InputDecoration(
        prefixIcon: Icon(icon, color: hintColor),
        hintText: hint,
        hintStyle: TextStyle(color: hintColor),
        filled: true,
        fillColor: fillColor,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}