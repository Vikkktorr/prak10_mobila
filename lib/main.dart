import 'package:flutter/material.dart';

import 'screens/map_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const Prak10App());
}

class Prak10App extends StatelessWidget {
  const Prak10App({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Маршруты OSM',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        useMaterial3: true,
      ),
      home: const MapScreen(),
    );
  }
}
