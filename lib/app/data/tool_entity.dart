


import 'package:flutter/material.dart';

class ToolEntity {
   late Icon icon;
   late String name;
   late void Function() action;

   ToolEntity({required this.icon, required this.name, required this.action});
}