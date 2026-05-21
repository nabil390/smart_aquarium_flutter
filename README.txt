SMART AQUARIUM FLUTTER

Cara jalanin:
1. Buka folder project di VS Code
2. Jalankan: flutter pub get
3. Jalankan: flutter run

Catatan:
- Broker MQTT default: broker.hivemq.com
- Topic monitoring: smartaquarium/monitoring
- Topic status: smartaquarium/status
- Topic notification: smartaquarium/notification
- Topic control: smartaquarium/control

Contoh payload monitoring:
{
  "waterLevel": 78,
  "ph": 7.2,
  "temperature": 28,
  "turbidity": 12,
  "pumpStatus": "ON",
  "valveStatus": "OFF",
  "mode": "AUTO"
}

Contoh payload status:
{
  "mode": "MANUAL",
  "deviceState": "ON",
  "message": "Pompa berhasil dinyalakan"
}

Contoh payload notification:
{
  "title": "Peringatan Aquarium",
  "message": "Level air terlalu rendah"
}
