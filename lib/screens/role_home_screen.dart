import 'package:flutter/material.dart';

import '../state/auth_controller.dart';
import 'driver/driver_screen.dart';
import 'home/home_screen.dart';

class RoleHomeScreen extends StatelessWidget {
  const RoleHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    if (AuthController.instance.currentUser?.isDriver == true) {
      return const DriverScreen();
    }
    return const HomeScreen();
  }
}
