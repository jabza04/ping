// File: lib/main.dart
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'helpers/database_helper.dart';
import 'screens/home_screen.dart';
import 'screens/add_person_screen.dart';
import 'screens/edit_person_screen.dart';
import 'screens/view_person_screen.dart';
// 1. เพิ่ม Import หน้านี้เข้ามา
//import 'screens/api_workshop_screen.dart'; 

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  await DatabaseHelper().initDatabase();
  runApp(const MainApp());
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Offline-First App',
      theme: ThemeData(primarySwatch: Colors.blue),
      initialRoute: '/',
      routes: {
        '/': (context) => const HomeScreen(),
        '/add_person': (context) => const AddPersonScreen(),
        '/edit_person': (context) => const EditPersonScreen(),
        '/view_person': (context) => const ViewPersonScreen(),
        
        // 2. เพิ่ม Route ใหม่ตรงนี้
        //'/api_workshop': (context) => const ApiWorkshopScreen(),
      },
    );
  }
}