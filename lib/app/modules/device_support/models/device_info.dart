import 'package:flutter/material.dart';

class DeviceInfo {
  final String name;
  final String description;
  final IconData icon;
  final Color iconColor;
  final List<String> features;
  final String minVersion;
  final bool isPopular;

  const DeviceInfo({
    required this.name,
    required this.description,
    required this.icon,
    required this.iconColor,
    required this.features,
    required this.minVersion,
    this.isPopular = false,
  });
}

class DeviceCategory {
  final String title;
  final String subtitle;
  final List<DeviceInfo> devices;

  const DeviceCategory({
    required this.title,
    required this.subtitle,
    required this.devices,
  });
}
