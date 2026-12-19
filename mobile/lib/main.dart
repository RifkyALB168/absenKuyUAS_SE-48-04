import 'package:flutter/material.dart';

import 'app.dart';
import 'data/database/database_helper.dart';
import 'features/notification/reminder_sync.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  DatabaseHelper.instance.onSessionCleared = ReminderSync.instance.clear;
  runApp(const AbsenKuyApp());
}
